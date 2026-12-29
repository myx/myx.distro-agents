#!/usr/bin/env bash
## Behavioural check on the folder What Is Stuck of the console’s Activity, run rather than read, through the real dispatcher.
## Held: it says so where everything moves; it lists each cause in the order of the rig portal, what holds up most first; the left window shows what the selected one waits for, since when and what it holds up;
## Enter goes to the thing itself, a question, an item of the board or a session; a failed run says its routine and its number, leads to its member and is started again;
## and the board is read only while the folder is looked at.
## Offline: a rig workspace and team-data store of this check’s own, and no session of this machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenStuckLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT
rigLiveSkill magic-tester SKILL.md <<< $'---\nname: magic-tester\ndescription: rig member\n---'
rigLiveSkill magic-tester magic-tester.basic.md <<< $'---\nname: magic-tester\n---\nrig identity'
rigData="$rigStore"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	[ $# = 3 ] || rigRefuse "an assertion of $# words: $1"
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHold(){ ## what is asserted, drive, the words the frame holds...
	local holdName="$1" holdDrive="$2" holdWord holdMissing=""
	shift 2
	for holdWord in "$@" ; do
		[ "$( rigLiveHolds "$holdDrive" "$holdWord" )" = yes ] || holdMissing+="[$holdWord]"
	done
	rigAssert "$holdName" "$holdMissing" ""
}
rigIds(){ ## drive, tag -- the ids the driver printed on its `<tag>=` line of that drive
	LC_ALL=C sed -n "s/^$2=//p" "$rigTmp/screen-$1.out" | sed -n 1p
}
rigDrive(){ ## tag, the rest of the script as printf text -- the screen in the folder, with its rows read
	rigLiveWhere "$1"
	printf '%b' "size 130 40\nturn\nwait list 20\nat @activity stuck\nwait stuck 60\nturn\n$2" | rigLiveDrive
}
rigOpen(){ ## tag, how many rows down -- Enter on that row, and where the screen stands then
	local openKeys="" openAt
	for (( openAt = 0 ; openAt < $2 ; openAt++ )) ; do openKeys+=" DOWN" ; done
	rigDrive "$1" "keys$openKeys\nturn\nkeys ENTER\nturn\nturn\nwait list 60\nwait sessions 60\nturn\nget WHERE\nshow PAGE\n"
	printf '%s %s' "$( rigLiveVal WHERE path "$1" )" "$( rigLiveVal WHERE selected "$1" )"
}

rigOwnerBoardReady || rigRefuse "the board could not be made"

echo "-- 1. everything moves --"
rigLiveWhere home
printf 'turn\nwait list 20\nat @activity\nwait list 20\nturn\nrowids IDS\nshow PAGE\n' | rigLiveDrive
rigAssert "What Is Stuck stands in Activity, after its lists of sessions and agents" "$( rigIds home IDS )" ".. active-sessions closed-sessions top-tokens active-agents waiting-agents failed-agents closed-agents stuck asked"
rigAssert "and nothing of the board is read before it is opened" "$( rigLiveCalls '^--manager-stuck-list' home )" "0"
rigDrive none 'rowids IDS\nshow PAGE\n'
rigAssert "with nothing stuck the folder is empty" "$( rigIds none IDS )" ".."
rigHold "and says so in one sentence" none "Everything moves."

echo "-- 2. what is stuck --"
rigItem(){ ## state, name, date, header lines, title
	printf -- '---\ntype: task\nowner: keeper-x\ndate: %s\n%s\n---\n\n# %s\n\nThe text of the item.\n' "$3" "$4" "$5" | rigOwnerBoardPut "$1" "$2.md" || rigRefuse "the item $2 could not be written"
}
rigItem backlog task-20261101T0900Z-base '2026-11-01 09:00 +0200' $'item-products: rmm2\ngroomed-at: 2026-11-05 10:00 +0200' 'The base'
rigItem blocked task-20261101T1000Z-mid '2026-11-01 10:00 +0200' $'item-products: rmm2\nblocked-by: task-20261101T0900Z-base.md' 'The middle'
rigItem review task-20261105T0800Z-rev '2026-11-05 08:00 +0200' $'item-products: rmm2\nreview-since-epoch: 1793000000\nreview-by: magic-tester' 'To be reviewed'
## a session whose process is gone and whose record is still open
rigLiveSession s-still
rigLiveEnd
rigOwnerWrap '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnScope.decl.include" || exit 1
AgentsToolsSpawnScopeIndexAdd "$MMDAPP/.local/agents/spawned/s-still/s-still.spawn.md"' "note the run s-still in the index of the runs" || rigRefuse "the run could not be noted"
## a run that ended badly, in a session of its own
rigOwnerWrap '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnScope.decl.include" || exit 1
mkdir -p "$MMDAPP/.local/agents/spawned/box-bad" || exit 1
printf -- "---\nsession-id: s-bad\nspawn-id: box-bad\nhost: %s\nworkspace: ws-live-rig\nowner: magic-tester\nstatus: spawn-failed\nstarted-at: 2026-11-10 09:00 +0200\nroutine: nightly\nsession-comment: Bad night\n---\n\n# Spawn session: s-bad\n" "$( hostname -s )" | AgentsSpawnRecordWrite box-bad box-bad || exit 1
AgentsToolsSpawnScopeIndexAdd "$MMDAPP/.local/agents/spawned/box-bad/box-bad.spawn.md"' "write the run box-bad" || rigRefuse "the failed run could not be written"
rigAskId="$( printf 'May the middle be restarted?\n' | ( cd "$rigWs" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" \
	MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" bash "$rigFn" --intern-op-pending-reply-open magic-tester --to human-owner --session-id s-ask --kind question --item task-20261101T1000Z-mid --address-to human-owner ) )" \
	|| rigRefuse "the question could not be written"
rigAskId="${rigAskId##* }"

rigDrive list 'rowids IDS\nshow PAGE\n'
rigAssert "each cause has a row, what holds up most first and then the oldest" "$( rigIds list IDS )" ".. task-20261101T0900Z-base $rigAskId task-20261105T0800Z-rev s-bad s-still"
rigHold "the table gives each by its name and its kind" list "The base" "Blocked work" "May the middle be restarted?" "Question" "To be reviewed" "To be accepted" "Session that stands still" "Failed run"
rigAssert "the board was read once" "$( rigLiveCalls '^--manager-stuck-list$' list )" "1"

echo "-- 3. the one selected --"
rigDrive base 'keys DOWN\nturn\nshow PAGE\n'
rigHold "an item says its state, since when and what it holds up" base "Blocked work" "backlog" "waits since" "2026-11-05" "ago)" "holds up" "1 item" "rmm2"
rigDrive ask 'keys DOWN DOWN\nturn\nshow PAGE\n'
rigHold "a question says whom it waits for" ask "waits for" "human-owner"
rigDrive rev 'keys DOWN DOWN DOWN\nturn\nshow PAGE\n'
rigHold "a review says who accepts it, and that it holds up nothing" rev "waits for" "magic-tester" "holds up" "nothing"
rigDrive bad 'keys DOWN DOWN DOWN DOWN\nturn\nshow PAGE\n'
rigHold "a failed run says its member, its routine, since when it fails and its number" bad "magic-tester" "routine" "nightly" "failing since" "2026-11-10" "run" "box-bad"

echo "-- 4. Enter goes to the thing itself --"
rigAssert "an item opens on the board, in its state" "$( rigOpen toItem 1 )" "magic-team/teamdata/board/backlog task-20261101T0900Z-base.md"
rigAssert "a question opens among the questions" "$( rigOpen toAsk 2 )" "pending $rigAskId"
rigAssert "a session opens among the sessions" "$( rigOpen toSession 5 )" "magic-team/activity/active-sessions s-still"
rigDrive toOlder 'keys DOWN DOWN DOWN DOWN\nturn\nkeys ENTER\nturn\nwait closed-sessions 60\nturn\nwait wanted 60\nturn\nturn\nget WHERE\nrowids IDS\nshow PAGE\n'
rigAssert "a session that the closed list does not hold is read by its id alone, and stands selected in it" \
	"$( rigLiveVal WHERE path toOlder ) $( rigLiveVal WHERE selected toOlder ) $( rigLiveCalls '^--manager-session-read --session-id s-bad$' toOlder )" "magic-team/activity/closed-sessions s-bad 1"
rigAssert "and no older page of that list is read for it" "$( rigLiveCalls '^--manager-session-closed-list --page' toOlder )" "0"

echo "-- 5. what may be done with a failed run --"
rigDrive again 'keys DOWN DOWN DOWN DOWN\nturn\nkeys R\nturn\nwait action 60\nturn\nshow PAGE\n'
rigAssert "R starts that run again, once" "$( rigLiveCalls '^--manager-session-restart --session-id box-bad --run$' again )" "1"
rigDrive member 'keys DOWN DOWN DOWN DOWN\nturn\nkeys o\nturn\nturn\nwait list 60\nturn\nget WHERE\nshow PAGE\n'
rigAssert "o leads to its member" "$( rigLiveVal WHERE path member ) $( rigLiveVal WHERE selected member )" "magic-team/team magic-tester"
rigDrive other 'keys DOWN\nturn\nkeys R o\nturn\nget WHERE\nshow PAGE\n'
rigAssert "neither key does anything on another cause" "$( rigLiveCalls '^--manager-session-restart' other ) $( rigLiveVal WHERE path other )" "0 magic-team/activity/stuck"

echo
echo "AgentsManagerScreenStuckLiveCheck: $rigPassCount passed, $rigFailCount failed"
[ "$rigFailCount" = 0 ]
