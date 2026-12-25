#!/usr/bin/env bash
## Census check (P2 of the routine-override pieces): every reader of a routine's `executors:` entry answers from the ONE
## parse (sh-lib/spawn/AgentsTools.RoutineExecutors.include), so a tier or an effort in the entry's parenthetical never
## reaches a member test. The readers are listed here by file and function, and the check is red while any of them reads
## the entry itself. A new reader of that line is added to the list, or it breaks the rule unseen.
## Held:
##   1. each listed reader answers its member set through the members read (AgentsToolsRoutineExecutorsMembersInto, which
##      starts no subshell and no process where the value holds no parenthetical, and answers from the parse where it does),
##      and holds no split of its own
##   2. the instrument answers both ways: a reader that splits the entry itself is refused, one that reads through the
##      members read is not
##   3. five readers answer an entry with a parenthetical as they answer it without one: the validator's single-member
##      gate, the validator's autorun pairing, the single-participant gate, the executor test of a routine name, and
##      the console's member slots
##   4. the members read's builtin path: a value without a parenthetical gives the same members as the parse, and
##      `magic-developer (easy)` gives `magic-developer` without its parenthetical
## Offline: a rig member directory and rig routine files only; nothing is started.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -d "$rigPackage/sh-lib" ] || rigRefuse "no package at the origin: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRoutineExecutorsReadersCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigMembers="$rigTmp/members"
mkdir -p "$rigWs/.local" "$rigHome" "$rigMembers" "$rigTmp/probe"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
for rigName in magic-tester magic-coordinator magic-librarian ; do
	mkdir -p "$rigMembers/$rigName"
	printf 'rig\n' > "$rigMembers/$rigName/$rigName.basic.md"
done

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## One call in the rig's own environment: no variable of this session reaches the code under test.
rigShell(){ ## script, its arguments...
	( cd "$rigWs" && env -i HOME="$rigHome" USER=rigacct PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" \
		MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigMembers" \
		bash -c "$1" rig "${@:2}" ) 2> /dev/null
}
## One members read, on the value given: the path taken as a marker, then the members it answers.
rigMembers(){ ## value
	rigShell '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.RoutineExecutors.include"
		out=""
		case "$1" in
			*"("*) out="$( AgentsToolsRoutineExecutorsParse members "$1" )" ; printf "parse:%s" "$out" ;;
			*) AgentsToolsRoutineExecutorsMembersInto out "$1" ; printf "builtin:%s" "$out" ;;
		esac' "$1"
}

## One reader's verdict, `<calls>:<splits>`: how many lines of its function (of the whole file where the function is
## empty) call the parse in the pattern given, and how many hold the split of its own that the reader had. A reader
## answers from the parse at one call or more and no split. The pattern and the text travel by the environment, so
## awk reads no backslash of them.
rigReader(){ ## file, function (may be empty), call pattern (ERE), old split text (may be empty)
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	RIG_FUNCTION="$2" RIG_CALL="$3" RIG_OLD="$4" awk '
		BEGIN { funcName = ENVIRON["RIG_FUNCTION"] ; callPattern = ENVIRON["RIG_CALL"] ; oldText = ENVIRON["RIG_OLD"] ; inBody = ( funcName == "" ) ; funcSeen = ( funcName == "" ) ; }
		funcName != "" && index( $0, funcName "(){" ) == 1 { inBody = 1 ; funcSeen = 1 ; next ; }
		funcName != "" && inBody && $0 == "}" { inBody = 0 ; next ; }
		!inBody { next ; }
		{ if ( $0 ~ callPattern ) callCount++ ; if ( oldText != "" && index( $0, oldText ) > 0 ) splitCount++ ; }
		END { if ( !funcSeen ) { printf "no-function" ; exit ; } printf "%d:%d", callCount, splitCount ; }
	' "$1"
}

echo "-- 1. each reader answers from the parse --"
## The readers, one a row, fields separated by ~: a label, the file under sh-lib, the function (empty: the whole file),
## the pattern of a line that calls the parse on this reader's own value, and the text of the split the reader had
## before (empty: none to look for).
rigReaderCount=0
while IFS='~' read -r rigLabel rigFile rigFunction rigCall rigOld ; do
	[ -n "$rigLabel" ] || continue
	rigReaderCount=$(( rigReaderCount + 1 ))
	rigVerdict="$( rigReader "$rigPackage/sh-lib/$rigFile" "$rigFunction" "$rigCall" "$rigOld" )"
	case "$rigVerdict" in
		no-file|no-function) rigGot="$rigVerdict" ;;
		0:*|*:[1-9]*) rigGot="calls:splits $rigVerdict" ;;
		*) rigGot="parse" ;;
	esac
	rigAssert "$rigLabel answers from the parse ($rigFile, ${rigFunction:-whole file})" "$rigGot" "parse"
done <<'RIG_READERS'
permission holds of a routine~grants/AgentsTools.PermissionHolds.decl.include~AgentsToolsPermissionRoutineHolds~AgentsToolsRoutineExecutorsMembersInto rhMemberList "\$rhExecutors"~
permission denies of a routine~grants/AgentsTools.PermissionHolds.decl.include~AgentsToolsPermissionRoutineDenies~AgentsToolsRoutineExecutorsMembersInto dnMemberList "\$dnExecutors"~
access block of a spawn brief~grants/AgentsTools.PermissionHolds.decl.include~AgentsToolsPermissionAccessBlock~AgentsToolsRoutineExecutorsMembersInto abMemberList "\$abExecutors"~
operation allowed by a routine~session/AgentsTools.ThisSession.decl.include~AgentsToolsThisSessionRoutineAllows~AgentsToolsRoutineExecutorsMembersInto allowsMemberList "\$allowsExecutors"~
single-participant gate~session/AgentsTools.ThisSession.decl.include~AgentsToolsThisSessionSingleParticipant~AgentsToolsRoutineExecutorsMembersInto singleMemberList "\$singleExecutors"~
executor of a routine name~board/AgentsTools.ItemDecisions.decl.include~AgentsToolsItemDecisionsRoutineIsExecutor~AgentsToolsRoutineExecutorsMembersInto reMemberList "\$reExec"~
operations requirement row~routine/AgentsTools.RoutineRequirements.decl.include~AgentsToolsRoutineRequirementsRequirement~AgentsToolsRoutineExecutorsMembersInto opsExecutorList~
sweep scan members~comms/AgentsTools.Collect.decl.include~AgentsToolsCollectScanMembers~AgentsToolsRoutineExecutorsMembersInto scanExecutorList~
autorun skip of any-member routines~schedule/AgentsTools.DispatcherSchedule.decl.include~AgentsToolsDispatcherScheduleAutorun~case "\$\( AgentsToolsRoutineExecutorsParse member-list "\$autoExecutors"~case "$autoExecutors" in
hand-over executor test~session/AgentsTools.HandbackNext.decl.include~AgentsToolsHandbackNext~AgentsToolsRoutineExecutorsMembersInto nextMemberList "\$nextExecutors"~
validator single-member gate~team-data/AgentsTools.DocValidateRuleSets.decl.include~AgentsToolsDocValidateRuleSetsRoutine~AgentsToolsRoutineExecutorsMembersInto routineMemberGate "\$routineEffectiveExec"~
validator autorun pairing~team-data/AgentsTools.DocValidateRuleSets.decl.include~AgentsToolsDocValidateRuleSetsRoutine~case "\$\( AgentsToolsRoutineExecutorsParse member-list "\$routineEffectiveExec"~case "$routineEffectiveExec" in
validator member loop~team-data/AgentsTools.DocValidateRuleSets.decl.include~AgentsToolsDocValidateRuleSetsRoutine~AgentsToolsRoutineExecutorsParse members "\$routineLine"~routineLine//,/ }
console routine rows~manager/AgentsTools.OpManagerRoutineList.exec.include~AgentsToolsManagerRoutineRows~AgentsToolsRoutineExecutorsParse member-list "\$rowsExecutors"~
console member slots~manager/AgentsTools.OpManagerRoutineSlots.exec.include~~AgentsToolsRoutineExecutorsParse entries "\$slotsLine"~
start roster~spawn/AgentsTools.SpawnRoutine.decl.include~AgentsToolsSpawnRoutineExecutorsRoster~AgentsToolsRoutineExecutorsParse entries "\$rosterValue"~IFS=','
start partition~spawn/AgentsTools.SpawnSession.exec.include~~AgentsToolsRoutineExecutorsParse member-list "\$routineExecutorsLine"~routineExecutorsLine//,/ }
RIG_READERS
rigAssert "the census read its readers at all" "$( [ "$rigReaderCount" -gt 0 ] && echo read || echo none )" "read"

echo "-- 2. the instrument answers both ways --"
printf '%s\n' 'RigSplitter(){' '	local rigList' "	rigList=\"\$( printf '%s' \"\$1\" | LC_ALL=C tr ',' ' ' )\"" '}' > "$rigTmp/probe/split.include"
printf '%s\n' 'RigMembersRead(){' '	local rigList' '	AgentsToolsRoutineExecutorsMembersInto rigList "$1"' '}' > "$rigTmp/probe/parsed.include"
rigAssert "a reader that splits the entry itself is refused" \
	"$( rigReader "$rigTmp/probe/split.include" RigSplitter 'AgentsToolsRoutineExecutorsMembersInto ' "tr ',' ' '" )" "0:1"
rigAssert "a reader that reads through the members read is accepted" \
	"$( rigReader "$rigTmp/probe/parsed.include" RigMembersRead 'AgentsToolsRoutineExecutorsMembersInto ' "tr ',' ' '" )" "1:0"
rigAssert "a reader that is not there is refused, never passed" \
	"$( rigReader "$rigTmp/probe/parsed.include" RigNoSuch 'AgentsToolsRoutineExecutorsMembersInto ' "tr ',' ' '" )" "no-function"
## A routine complete by the contract, its executors, kind and extra frontmatter lines as given.
rigRoutine(){ ## name, executors value, kind, extra frontmatter lines, directory
	{
		printf -- '---\ntype: routine\nexecutors: %s\nmaintainers: magic-tester\nrequires-session-kind: %s\n' "$2" "$3"
		printf '%s' "$4"
		printf -- '---\n# magic-tester.%s.routine — the actual procedure\n\n# Summary\n\nA rig routine.\n\n' "$1"
		printf '# Opening steps\n\n1. **open**: open.\n\n# Steps\n\n1. **work**: work.\n\n# Closure steps\n\n1. **close**: close.\n\n'
		printf "# Routine's local procedures\n\nNone.\n\n# Routine's local rules\n\nNone.\n\n# Routine-specific tooling\n\nNone.\n\n# Maintainer Notes\n\nNone.\n"
	} > "$5/magic-tester.$1.routine.md"
	printf '%s' "$5/magic-tester.$1.routine.md"
}
rigValidateRows(){ ## routine file
	rigShell '"$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh" --skillset-validate-routine "$1" 2>&1' "$1"
}
rigCheckpointRows=$'access-control: executors:allow-tool:--executor-checkpoint-push\nruns-at: none\n'
rigAutorunRow=$'runs-at: daily 09:00\n'

echo "-- 3. the members read's builtin path --"
rigAssert "builtin path: a value with no parenthetical gives the same members as the parse" \
	"$( rigMembers 'magic-developer, magic-tester' )" "builtin:magic-developer magic-tester"
rigAssert "builtin path: the same value through the parse's members mode gives the same members" \
	"$( rigShell '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.RoutineExecutors.include" ; printf "parse:%s" "$( AgentsToolsRoutineExecutorsParse members "magic-developer, magic-tester" )"' )" "parse:magic-developer magic-tester"
rigAssert "builtin path: magic-developer (easy) gives magic-developer without (easy)" \
	"$( rigMembers 'magic-developer (easy)' )" "parse:magic-developer"

echo "-- 4. an entry with a parenthetical answers as it does without one --"
rigAssert "validator: one member with a parenthetical raises no not-one-member row" \
	"$( rigValidateRows "$( rigRoutine one 'magic-tester (effort:high)' standalone "$rigCheckpointRows" "$rigTmp" )" | grep -c 'not one member' || : )" "0"
rigAssert "validator: two members raise the not-one-member row (control)" \
	"$( rigValidateRows "$( rigRoutine two 'magic-tester, magic-librarian' standalone "$rigCheckpointRows" "$rigTmp" )" | grep -c 'not one member' || : )" "1"
rigAssert "validator: a runs-at beside magic-team with a parenthetical raises the starts-nothing row" \
	"$( rigValidateRows "$( rigRoutine team 'magic-team (effort:none)' coworking "$rigAutorunRow" "$rigTmp" )" | grep -c 'starts nothing' || : )" "1"
rigAssert "validator: a runs-at beside one member with a parenthetical raises no starts-nothing row (control)" \
	"$( rigValidateRows "$( rigRoutine solo 'magic-tester (effort:none)' coworking "$rigAutorunRow" "$rigTmp" )" | grep -c 'starts nothing' || : )" "0"
rigSingle(){ ## routine file
	rigShell '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.ThisSession.decl.include"
		AgentsToolsThisSessionSingleParticipant "$1" ; printf "%s" "$?"' "$1"
}
rigAssert "single-participant gate: one member with a parenthetical is single" \
	"$( rigSingle "$( rigRoutine gate 'magic-tester (effort:high)' standalone '' "$rigTmp" )" )" "0"
rigAssert "single-participant gate: two members are not single (control)" \
	"$( rigSingle "$( rigRoutine gatetwo 'magic-tester, magic-librarian' standalone '' "$rigTmp" )" )" "1"
rigIsExecutor(){ ## routine name, member
	rigShell '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.ItemDecisions.decl.include"
		AgentsToolsItemDecisionsRoutineIsExecutor "$1" "$2" ; printf "%s" "$?"' "$1" "$2"
}
rigRoutine seat 'magic-tester (effort:high), magic-librarian (light)' standalone '' "$rigMembers/magic-tester" > /dev/null
rigAssert "executor test: a member named with a parenthetical is an executor"   "$( rigIsExecutor seat.routine magic-tester )" "0"
rigAssert "executor test: the second member of the list is an executor"         "$( rigIsExecutor seat.routine magic-librarian )" "0"
rigAssert "executor test: a member not named is not an executor (control)"      "$( rigIsExecutor seat.routine magic-coordinator )" "1"
rigSlots(){ ## routine selector
	rigShell '"$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --manager-routine-slots "$1" < /dev/null' "$1" | awk -F'\t' '$1 == "slot" && $2 == "executors" { printf "%s%s", ( slotCount++ ? "," : "" ), $3 ; } END { printf "" ; }'
}
rigRoutine plain 'magic-tester, magic-librarian' standalone '' "$rigMembers/magic-tester" > /dev/null
rigAssert "console slots: an entry list with parentheticals gives one slot a member" "$( rigSlots magic-tester.seat.routine.md )" "magic-tester,magic-librarian"
rigAssert "console slots: a plain entry list gives one slot a member (control)"      "$( rigSlots magic-tester.plain.routine.md )" "magic-tester,magic-librarian"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ROUTINE EXECUTORS READERS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ROUTINE_EXECUTORS_READERS: OK (%d assertions, %d readers, offline)\n' "$rigPassCount" "$rigReaderCount"
