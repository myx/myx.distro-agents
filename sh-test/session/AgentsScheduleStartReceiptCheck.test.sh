#!/usr/bin/env bash
## Behavioural check on the start receipt the schedule writes for a pending item it starts from
## AgentsToolsDispatcherScheduleSpawn (sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include):
## a successful start whose spawner prints `SESSION_ID=<id>` writes the item's execution-receipt as
## `spawn:<id>:<utc>`; a start whose spawner prints no such line keeps `spawn:unknown:<utc>`.
## The spawner is a stand-in that prints the line and starts nothing.
## Offline: a board and a schedule tree of this check's own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigInclude="$rigPackage/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigInclude" ] || rigRefuse "the schedule's include is not at $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsScheduleStartReceiptCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigData="$rigWs/data"
mkdir -p "$rigWs/.local/agents/schedule/starting" "$rigHome" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome" rigOwnerSkills="$rigTmp/skills" rigOwnerOrigin="$MDLT_ORIGIN"
rigOwnerBoardReady || exit 1

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then rigPassCount=$(( rigPassCount + 1 ))
	else rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; fi
	return 0
}

cat > "$rigTmp/prelude.sh" <<'PRELUDE'
MMDAPP="$RIG_WS" ; export MMDAPP
MDAT_DATA_ROOT="$RIG_DATA" ; export MDAT_DATA_ROOT
MDAT_WORKSPACE_MODE=team-rig ; export MDAT_WORKSPACE_MODE
set +e +u
DistroAgentsTools(){ printf '%s\n' "$*" >> "$RIG_CALLS" ; [ -z "${RIG_SESSION_LINE:-}" ] || printf '%s\n' "$RIG_SESSION_LINE" ; }
. "$RIG_INCLUDE" > /dev/null 2>&1 || exit 1
AgentsToolsConfigOption(){ printf '%s\n' "-" ; }
## One start of the pending key; its background start is waited for by the rc file the spawner leaves.
rigStart(){
	local startRc=0 startLeft=100
	rm -rf "$MMDAPP/.local/agents/schedule/starting"
	AgentsToolsDispatcherScheduleSpawn "$RIG_ITEM" --routine magic-team.verify.routine.md magic-developer > /dev/null 2>&1 || startRc=$?
	while [ "$startRc" = 0 ] && [ ! -f "$MMDAPP/.local/agents/schedule/starting/$RIG_ITEM.rc" ] && [ "$startLeft" -gt 0 ] ; do sleep 0.1 ; startLeft=$(( startLeft - 1 )) ; done
	exit "$startRc"
}
rigStart
PRELUDE

rigItem(){ ## file name -- one approved item in board-running, written by the board's own writer
	local itemName="$1"
	{ printf '%s\n' '---' ; printf '%s\n' 'type: task' 'owner: magic-developer' 'approved-by: human-owner' 'handler-routine: magic-team.verify.routine.md' ; printf '%s\n' '---' '' '# an item' ; } | rigOwnerBoardPut running "$itemName" || exit 1
}
rigRun(){ ## item name, session text of the stand-in (may be empty) -- one start, rc in rigStartRc
	: > "$rigTmp/calls"
	rigStartRc=0
	env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigTmp/home" MDLT_ORIGIN="$MDLT_ORIGIN" MDSC_CMD=check \
		RIG_WS="$rigWs" RIG_DATA="$rigData" RIG_CALLS="$rigTmp/calls" RIG_INCLUDE="$rigInclude" \
		RIG_ITEM="pending.${1%.md}" RIG_SESSION_LINE="$2" bash "$rigTmp/prelude.sh" > "$rigTmp/out" 2>&1 || rigStartRc=$?
}
rigReceipt(){ LC_ALL=C sed -n 's/^execution-receipt: spawn://p' "$rigData/board/running/$1" | LC_ALL=C sed -n 1p ; }

rigNamed="task-20261225T0000Z-rig-start-receipt.md"
rigAnonymous="task-20261225T0000Z-rig-start-receipt-unknown.md"
rigItem "$rigNamed"
rigItem "$rigAnonymous"

rigRun "$rigNamed" 'SESSION_ID=rig-start-session-1'
rigAssert "the start succeeds" "$rigStartRc" 0
rigAssert "the spawner was called for the start" "$( grep -c -F -- '--spawn-session' "$rigTmp/calls" )" 1
rigAssert "the receipt names the session the spawn printed" \
	"$( printf '%s\n' "$( rigReceipt "$rigNamed" )" | LC_ALL=C grep -c -E '^rig-start-session-1:[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' )" 1
rigRun "$rigAnonymous" ''
rigAssert "the control succeeds too" "$rigStartRc" 0
rigAssert "with no session line the receipt still says unknown, with its time" \
	"$( printf '%s\n' "$( rigReceipt "$rigAnonymous" )" | LC_ALL=C grep -c -E '^unknown:[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCHEDULE START RECEIPT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'SCHEDULE_START_RECEIPT: OK (%d assertions, offline)\n' "$rigPassCount"
