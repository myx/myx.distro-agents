#!/usr/bin/env bash
## Behavioural check on the board's state groups: every group of board states names a subset of
## sh-lib/board/AgentsTools.BoardStates.decl.include, so a state added to the one list is handled
## everywhere it belongs and no reader outside the board holds a state's name of its own.
##   1. the one list names the nine states, and every named subset is made of those states alone.
##   2. every state has one home: it is open or concluded, and in neither twice. A state added to the
##      one list and given no home fails here.
##   3. the scan finds no group of two or more states named as its own set in sh-lib or sh-scripts.
##      Every remaining row is listed with the reason it stands, and the list must equal the scan, so
##      a new row is red and a vanished one is red too.
##   4. the scan's controls, both directions: it finds a planted `|`-group and a planted spaced run,
##      and passes a single state, a comment, and a foreign vocabulary.
##   5. a grown list: a state added to the one list and given no home is left homeless.
## Offline: reads the package source and a temp rig of this check's own; nothing is requested.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/board/AgentsTools.BoardStates.decl.include"
rigScan="$rigPackage/sh-test/board/AgentsBoardStateGroupScan.awk"
[ -f "$rigInclude" ] || { echo "⛔ ERROR: the states include is not there: $rigInclude" >&2 ; exit 1 ; }
[ -f "$rigScan" ] || { echo "⛔ ERROR: the group scan is not there: $rigScan" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBoardStateGroupsCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
## One named list of an include, as its words in one line.
rigSubset(){ ## include path, variable name
	LC_ALL=C sed -n "s/^$2=\"\{0,1\}\([^\"]*\)\"\{0,1\}\$/\\1/p" "$1" | head -1
}
## The names of every named list an include carries.
rigSubsetNames(){ ## include path
	LC_ALL=C sed -n 's/^\(agentsBoard[A-Za-z]*\)=.*$/\1/p' "$1"
}
## Whether a word stands in a space-separated list.
rigIn(){ ## word, list
	case " $2 " in *" $1 "*) return 0 ;; esac
	return 1
}
rigScanRun(){ ## root, its states include, the file the scan skips (the include): one row a group found
	LC_ALL=C awk -v stateList="$( rigSubset "$2" agentsBoardStates )" -v skipPath="$3" -f "$rigScan" \
		$( cd "$1" && find sh-lib sh-scripts -type f \( -name '*.include' -o -name '*.sh' -o -name '*.awk' \) | LC_ALL=C sort | LC_ALL=C sed "s|^|$1/|" ) \
		| LC_ALL=C sed "s|^$1/||"
}
## The rows that stand, one a line as `<file> <count> <the run>`, each with the reason it is no set
## to convert. A row is a move's from-state and to-state, passed as that one call's own two
## arguments: it names no group, and a subset would change which move the call makes. The line
## number is left out so an unrelated edit above a row does not turn this red, and the count is kept
## so a second such pair in one file is still a new row.
rigStanding(){
	cat <<'STANDING' | LC_ALL=C sort
sh-lib/board/AgentsTools.BoardHousekeeping.decl.include 1 running review
sh-lib/board/AgentsTools.BoardPendingRepliesEntries.decl.include 1 running blocked
sh-lib/board/AgentsTools.BoardRoundScan.decl.include 1 running|review|blocked|parked
sh-lib/board/AgentsTools.BoardWaitingRepliesIndex.decl.include 1 running blocked
sh-lib/board/AgentsTools.InternOpBoardUpsertMoveEdit.exec.include 1 processed|archived|retained
sh-lib/board/AgentsTools.OpBoardQueue.exec.include 1 pending blocked parked review running
sh-lib/board/AgentsTools.ReviewFlow.decl.include 1 running review pending blocked backlog
sh-lib/board/AgentsTools.ReviewFlow.decl.include 3 review running
sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include 1 backlog running pending review blocked parked
sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include 1 backlog|running|pending|review|blocked|parked|processed|archived|retained
sh-lib/manager/AgentsTools.OpManagerSessionRestart.exec.include 1 review running
sh-lib/session/AgentsInputScanReportView.awk 1 pending|running|review|blocked|parked
sh-lib/session/AgentsTools.InternOpSessionContextScan.exec.include 1 archived|retained
sh-lib/session/AgentsTools.InternOpSessionContextScan.exec.include 1 blocked|parked
sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxyRun.exec.include 1 running review
sh-lib/spawn/AgentsTools.SpawnProxyWaitClose.exec.include 1 running review
sh-lib/team-data/AgentsTools.DocValidateRuleSets.decl.include 1 backlog|pending|running|review|blocked|parked|processed|archived|retained
sh-lib/wait/AgentsTools.MemberWaitChecks.exec.include 1 backlog|pending|running|review|blocked|parked|processed|archived|retained
STANDING
}

echo "-- 1. the one list, and every subset of it --"
rigStates="$( rigSubset "$rigInclude" agentsBoardStates )"
rigAssert "the one list names the nine states" "$rigStates" "backlog pending running review blocked parked processed archived retained"
rigSubNames="$( rigSubsetNames "$rigInclude" | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )"
case " $rigSubNames " in
	*" agentsBoardStates "*) rigAssert "the one list is one of the names it carries" yes yes ;;
	*) rigAssert "the one list is one of the names it carries" no yes ;;
esac
rigSubCount=0
for rigSubName in $rigSubNames ; do
	rigSubValue="$( rigSubset "$rigInclude" "$rigSubName" )"
	rigStray="" ; rigStateWords=0
	for rigWord in $rigSubValue ; do
		if rigIn "$rigWord" "$rigStates" ; then rigStateWords=$(( rigStateWords + 1 )) ; else rigStray="$rigStray$rigWord " ; fi
	done
	[ "$rigStateWords" -gt 0 ] || continue
	rigAssert "$rigSubName is made of the one list's states alone" "$rigStray" ""
	rigSubCount=$(( rigSubCount + 1 ))
done
rigAssert "the include names a subset beyond its one list" "$( [ "$rigSubCount" -ge 2 ] && printf yes || printf no )" "yes"

echo "-- 2. every state of the one list has one home --"
rigOpen="$( rigSubset "$rigInclude" agentsBoardOpenStates )"
rigConcluded="$( rigSubset "$rigInclude" agentsBoardConcludedStates )"
rigUnhomed="" ; rigTwice=""
for rigWord in $rigStates ; do
	rigHomes=0
	rigIn "$rigWord" "$rigOpen" && rigHomes=$(( rigHomes + 1 ))
	rigIn "$rigWord" "$rigConcluded" && rigHomes=$(( rigHomes + 1 ))
	[ "$rigHomes" -ge 1 ] || rigUnhomed="$rigUnhomed$rigWord "
	[ "$rigHomes" -le 1 ] || rigTwice="$rigTwice$rigWord "
done
rigAssert "every state of the one list is open or concluded" "$rigUnhomed" ""
rigAssert "no state of the one list is both"                 "$rigTwice" ""

echo "-- 3. no group of board states is named outside the states include --"
## Every file that reads a named subset sources the include above its first read, so a state is never
## read as an empty string. A name assigned by this include is no read of it, so the include's own file
## is the one such file and no other may assign one. The population is derived from the include's names.
## The guard is a function the include defines, so a load that breaks is loud at the call.
rigNamePattern="$( rigSubsetNames "$rigInclude" | awk 'BEGIN { ORS = "" ; } { print ( NR > 1 ? "|" : "" ) "\\$" $1 ; }' )"
rigReadBeforeLoad="" ; rigLoadFiles=0
for rigFile in $( cd "$rigPackage" && LC_ALL=C grep -rlE "$rigNamePattern" sh-lib sh-scripts ) ; do
	case "$rigFile" in sh-lib/board/AgentsTools.BoardStates.decl.include) continue ;; esac
	rigLoadFiles=$(( rigLoadFiles + 1 ))
	rigReadAt="$( LC_ALL=C grep -nE "$rigNamePattern" "$rigPackage/$rigFile" | head -1 | LC_ALL=C cut -d: -f1 )"
	rigLoadAt="$( LC_ALL=C grep -n '\. "\$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardStates.decl.include"' "$rigPackage/$rigFile" | head -1 | LC_ALL=C cut -d: -f1 )"
	if [ -z "$rigLoadAt" ] || [ "$rigLoadAt" -ge "$rigReadAt" ] ; then rigReadBeforeLoad="$rigReadBeforeLoad$rigFile:$rigReadAt:$rigLoadAt " ; fi
done
rigAssert "every file that reads a subset sources the include above its first read" "$rigReadBeforeLoad" ""
rigAssert "the population is every such file, measured not listed" "$( [ "$rigLoadFiles" -gt 20 ] && printf yes || printf no )" "yes"
rigRows="$( rigScanRun "$rigPackage" "$rigInclude" "$rigInclude" | LC_ALL=C awk -F': ' '{ fileName = $1 ; sub( /:[0-9]+$/, "", fileName ) ; print fileName " " $2 ; }' | LC_ALL=C sort | LC_ALL=C uniq -c | LC_ALL=C awk '{ rowCount = $1 ; fileName = $2 ; sub( /^[ \t]*[0-9]+ +[^ ]+ +/, "" ) ; print fileName, rowCount, $0 ; }' | LC_ALL=C sort )"
rigWant="$( rigStanding | LC_ALL=C grep . | LC_ALL=C sort )"
printf '%s\n' "$rigWant" > "$rigTmp/want"
rigDiff="$( printf '%s\n' "$rigRows" | LC_ALL=C diff "$rigTmp/want" - || : )"
rigRowsCount="$( printf '%s' "$rigRows" | grep -c . )"
rigWantCount="$( printf '%s' "$rigWant" | grep -c . )"
rigAssert "the groups the scan finds are exactly the rows that stand, with their reasons" "$rigDiff" ""
[ -z "$rigDiff" ] || printf '%s\n' "$rigDiff" | sed 's/^/        /'
printf '        (%s rows found, %s rows standing)\n' "$rigRowsCount" "$rigWantCount"

echo "-- 4. the scan's own controls, both directions --"
## The control rig's own states include sits outside any board store, so no fixture writes into one.
rigFake="$rigTmp/fake"
mkdir -p "$rigFake/sh-lib/states" "$rigFake/sh-scripts"
rigFakeInclude="$rigFake/sh-lib/states/rig-states.include"
printf '#!/usr/bin/env bash\nagentsBoardStates="%s"\n' "$rigStates" > "$rigFakeInclude"
printf '#!/usr/bin/env bash\n## a comment naming running|review is no row\ncase "$s" in\n\trunning|review) : ;;\nesac\ncase "$s" in\n\trunning|parked|failed|finished) : ;;\nesac\n[ "$s" = running ] || :\n' > "$rigFake/sh-lib/states/AgentsTools.Planted.include"
rigAssert "the planted pipe-group is found, and the comment, the foreign vocabulary and the single state are not" \
	"$( rigScanRun "$rigFake" "$rigFakeInclude" "$rigFakeInclude" | sed 's|.*/||' | LC_ALL=C tr '\n' ' ' )" "AgentsTools.Planted.include:4: running|review "
printf '#!/usr/bin/env bash\nfor s in backlog pending running review ; do : ; done\n' > "$rigFake/sh-lib/states/AgentsTools.Planted.include"
rigAssert "the planted spaced run is found" "$( rigScanRun "$rigFake" "$rigFakeInclude" "$rigFakeInclude" | sed 's|.*/||' | LC_ALL=C tr '\n' ' ' )" "AgentsTools.Planted.include:2: backlog pending running review "
printf '#!/usr/bin/env bash\ncase "$s" in\n\trunning) : ;;\n\treview) : ;;\nesac\n' > "$rigFake/sh-lib/states/AgentsTools.Planted.include"
rigAssert "a file naming the states apart holds no group" "$( rigScanRun "$rigFake" "$rigFakeInclude" "$rigFakeInclude" )" ""
printf '#!/usr/bin/env bash\ncase "$k:$t" in\n\tinbox:"$who"|board:review|board:parked|board:retained) ;;\nesac\n' > "$rigFake/sh-lib/states/AgentsTools.Planted.include"
rigAssert "a planted board:-prefixed family is found, its members' prefix dropped" \
	"$( rigScanRun "$rigFake" "$rigFakeInclude" "$rigFakeInclude" | sed 's|.*/||' | LC_ALL=C tr '\n' ' ' )" "AgentsTools.Planted.include:3: review|parked|retained "
printf '#!/usr/bin/env bash\ncase "$k:$t" in\n\tinbox:"$who"|board:review|board:nonsense) ;;\nesac\n' > "$rigFake/sh-lib/states/AgentsTools.Planted.include"
rigAssert "a board:-prefixed family holding a non-state is foreign, no row" "$( rigScanRun "$rigFake" "$rigFakeInclude" "$rigFakeInclude" )" ""

echo "-- 5. a state added to the one list and given no home is homeless --"
rigGrown="$rigTmp/grown.include"
sed 's/^agentsBoardStates="\(.*\)"$/agentsBoardStates="\1 rig-new-state"/' "$rigInclude" > "$rigGrown"
rigGrownUnhomed=""
for rigWord in $( rigSubset "$rigGrown" agentsBoardStates ) ; do
	rigHomes=0
	rigIn "$rigWord" "$( rigSubset "$rigGrown" agentsBoardOpenStates )" && rigHomes=$(( rigHomes + 1 ))
	rigIn "$rigWord" "$( rigSubset "$rigGrown" agentsBoardConcludedStates )" && rigHomes=$(( rigHomes + 1 ))
	[ "$rigHomes" -ge 1 ] || rigGrownUnhomed="$rigGrownUnhomed$rigWord "
done
rigAssert "the grown list leaves rig-new-state with no home" "$rigGrownUnhomed" "rig-new-state "

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ BOARD STATE GROUPS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'BOARD_STATE_GROUPS: OK (%d assertions, offline)\n' "$rigPass"
