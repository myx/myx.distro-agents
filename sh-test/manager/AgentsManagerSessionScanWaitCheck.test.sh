#!/usr/bin/env bash
## Behavioural check on the session that waits on its input scan before its agent starts:
## the session list shows it as `starting` with no run row, in the console's live list, in
## `--manager-session-list --active` and in `--active-sessions`. The check also holds that
## an ended or expired wait is not listed and that the wait's file is cleaned up.
## Offline: only this rig's tree is read or written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="${MDLT_ORIGIN}/myx/myx.distro-agents"
rigPackage="$rigHere"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigDispatcher="$rigPackage/sh-scripts/DistroAgentsDispatcher.fn.sh"
rigInputScan="$rigPackage/sh-lib/session/AgentsTools.InputScanDef.decl.include"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigDispatcher" ] || rigRefuse "the dispatcher is not at the origin this workspace resolves: $rigDispatcher"
[ -f "$rigInputScan" ] || rigRefuse "the input-scan include is missing from the package: $rigInputScan"
. "$rigInputScan" || rigRefuse "the input-scan include could not be loaded"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerSessionScanWaitCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT

rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigSkills="$rigTmp/skills"
rigAgents="$rigWs/.local/agents"
mkdir -p "$rigWs/.local/.agents" "$rigAgents/spawned" "$rigAgents/sessions" "$rigAgents/pending" "$rigAgents/live" "$rigAgents/temp" "$rigHome" "$rigSkills/magic-team"
rigSession="scan-wait-session-00000001"
rigSpawn="scan-wait-spawn-00000001"
rigMember="magic-coordinator"
rigRoutine="$rigSkills/magic-team/magic-team.advance.routine.md"
printf '# routine\n' > "$rigRoutine"
rigStarted="2026-12-22_15:00_+0200"

rigPass=0 ; rigFail=0
rigEnv=()
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigRun(){ ## tool path, arguments...
	local runTool="$1" ; shift
	rigRc=0
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" \
		${rigEnv[@]+"${rigEnv[@]}"} bash "$runTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigRows(){ ## row kind, session id -- that kind's rows for the session
	awk -F'\t' -v wantKind="$1" -v wantSession="$2" '$1 == wantKind && $2 == wantSession { print ; }' "$rigTmp/out"
}
rigMark(){ ## member, session id, spawn id, routine path, until epoch, started text
	MMDAPP="$rigWs" AgentsToolsInputScanWaitMark "$@"
}

echo "-- 1. an input-scan wait is a session, listed as starting and with no run --"
rigRun "$rigTool" --manager-session-list
rigAssert "control: without a wait the session is not listed" "$( rigRows session "$rigSession" | grep -c . || : )" "0"
rigWaitPath="$( rigMark "$rigMember" "$rigSession" "$rigSpawn" "$rigRoutine" "$(( $( date +%s ) + 300 ))" "$rigStarted" )" || rigWaitPath=""
rigAssert "the wait leaves a waiting-session file" "$( [ -f "$rigWaitPath" ] && echo file || echo none )" "file"
rigRun "$rigTool" --manager-session-list --active
rigAssert "the active session list names the waiting session in state starting" "$( rigRows session "$rigSession" | awk -F'\t' '{ print $4 ; }' )" "starting"
rigAssert "the waiting session has no run row" "$( rigRows run "$rigSession" | grep -c . || : )" "0"
rigAssert "the waiting session has no run count and no state tally" "$( rigRows session "$rigSession" | awk -F'\t' '{ print $7 ":" $8 ; }' )" "0:-"
rigRun "$rigTool" --manager-session-list
rigAssert "the whole session list names it as starting" "$( rigRows session "$rigSession" | awk -F'\t' '{ print $4 ; }' )" "starting"
rigRun "$rigTool" --manager-session-closed-list
rigAssert "the closed-session list does not name a waiting start" "$( rigRows session "$rigSession" | grep -c . || : )" "0"
rigAssert "the waiting session is in the console's live list" \
	"$( rigRun "$rigTool" --manager-session-active-list ; rigRows session "$rigSession" | awk -F'\t' '{ print $4 ; }' )" "starting"
rigRun "$rigDispatcher" --active-sessions --scope all
rigAssert "the dispatcher's active-sessions list names it as starting" "$( rigRows session "$rigSession" | awk -F'\t' '{ print $4 ; }' )" "starting"
rigRun "$rigDispatcher" --all-sessions --scope all
rigAssert "the dispatcher's all-sessions list names it as starting" "$( rigRows session "$rigSession" | awk -F'\t' '{ print $4 ; }' )" "starting"
rigRun "$rigDispatcher" --waiting-sessions --scope all
rigAssert "the dispatcher's waiting-sessions list names it as starting" "$( rigRows session "$rigSession" | awk -F'\t' '{ print $4 ; }' )" "starting"
rigRun "$rigDispatcher" --active-sessions --scope member "$rigMember"
rigAssert "the member scope names its waiting start" "$( rigRows session "$rigSession" | awk -F'\t' '{ print $4 ; }' )" "starting"
rigRun "$rigTool" --manager-session-read --session-id "$rigSession"
rigAssert "the console can read the waiting session" "$rigRc:$( rigRows session "$rigSession" | awk -F'\t' '{ print $4 ; }' )" "0:starting"

echo "-- 2. an expired wait is not a live session, and its file is cleaned up --"
rigMark "$rigMember" "$rigSession" "$rigSpawn" "$rigRoutine" "$(( $( date +%s ) - 5 ))" "$rigStarted" > /dev/null || rigRefuse "the expired wait could not be written"
rigRun "$rigTool" --manager-session-list --active
rigAssert "no row is listed for an expired wait" "$( rigRows session "$rigSession" | grep -c . || : )" "0"
rigAssert "the expired wait's file is gone" "$( [ -e "$rigWaitPath" ] && echo present || echo gone )" "gone"

echo "-- 3. a cleared wait is no longer listed --"
rigWaitPath="$( rigMark "$rigMember" "$rigSession" "$rigSpawn" "$rigRoutine" "$(( $( date +%s ) + 300 ))" "$rigStarted" )" || rigWaitPath=""
rm -f -- "$rigWaitPath"
rigRun "$rigTool" --manager-session-list --active
rigAssert "no row is listed after the wait's file is cleared" "$( rigRows session "$rigSession" | grep -c . || : )" "0"

echo "-- 4. the scan wait itself records its waiting session, and clears it when the wait ends --"
rigAwaitSession="scan-wait-await-00000001" ; rigAwaitSpawn="scan-wait-await-spawn-00000001"
rigAwaitDir="$rigTmp/await-reports" ; rigAwaitSeen="$rigTmp/await.seen" ; rigAwaitReceived="$rigTmp/await.received"
mkdir -p "$rigAwaitDir"
rigAwaitRc=0
(
	MMDAPP="$rigWs"
	. "$rigPackage/sh-lib/routine/AgentsTools.RoutineRequirements.decl.include" || exit 1
	AgentsToolsRoutineRequirementsWaitWords(){ printf '%s\n' "inbox:$rigMember" ; }
	DistroAgentsTools(){
		case "$1" in
			--intern-op-member-work-session-input-scan)
				if [ -f "$rigAwaitReceived" ] ; then printf 'input came\n' ; else printf '# nothing\n' ; fi
			;;
			--wait-for-input)
				cat "$MMDAPP/.local/agents/scan-waits"/* > "$rigAwaitSeen" 2> /dev/null
				: > "$rigAwaitReceived"
				printf 'WAIT-RESULT: RECEIVED\n'
			;;
			*) return 1 ;;
		esac
	}
	AgentsToolsInputScanDefAwait "member-work-session --wait 30" "$rigMember" "$rigAwaitSession" "$rigAwaitSpawn" "$rigRoutine" "$rigAwaitDir"
) > "$rigTmp/await.out" 2>&1 || rigAwaitRc=$?
rigAssert "the scan wait ends when the input it waits for comes" "$rigAwaitRc" "0"
rigAssert "while it waited, the waiting session's file held its session and member" \
	"$( awk -F'\t' '{ print $1 ":" $6 ; }' "$rigAwaitSeen" 2> /dev/null )" "$rigAwaitSession:$rigMember"
rigAssert "the wait's file is gone after the wait ends" "$( [ -e "$rigAgents/scan-waits/$rigAwaitSpawn" ] && echo present || echo gone )" "gone"

echo "-- 5. a session the duty batch has left is active, parked and then ready --"
rigDutySession="duty-batch-session-00000001"
rigDutyRc=0
(
	MMDAPP="$rigWs"
	. "$rigPackage/sh-lib/schedule/AgentsTools.DutyBatch.decl.include" || exit 1
	AgentsToolsDutyBatch "$rigMember" "$rigDutySession"
) || rigDutyRc=$?
rigAssert "the duty batch leaves the session" "$rigDutyRc" "0"
rigRun "$rigTool" --manager-session-list --active
rigAssert "the active session list shows the duty-batch session as parked" "$( rigRows session "$rigDutySession" | awk -F'\t' '{ print $4 ; }' )" "parked"
rigRun "$rigTool" --manager-session-active-list
rigAssert "the console's live list shows the duty-batch session as parked" "$( rigRows session "$rigDutySession" | awk -F'\t' '{ print $4 ; }' )" "parked"
rigAssert "the parked session is in the active phase" "$( rigRows session "$rigDutySession" | awk -F'\t' '{ print $16 ; }' )" "active"
rigRun "$rigDispatcher" --waiting-sessions --scope all
rigAssert "the waiting-sessions list shows the duty-batch session as parked" "$( rigRows session "$rigDutySession" | awk -F'\t' '{ print $4 ; }' )" "parked"
rigRun "$rigTool" --manager-session-read --session-id "$rigDutySession"
rigAssert "the console can read the duty-batch session" "$rigRc:$( rigRows session "$rigDutySession" | awk -F'\t' '{ print $4 ; }' )" "0:parked"
rigEnv=( MDAT_DUTY_READY_TTL_SECONDS=1 )
sleep 2
rigRun "$rigTool" --manager-session-list --active
rigAssert "past the ready TTL the duty-batch session is active and ready" "$( rigRows session "$rigDutySession" | awk -F'\t' '{ print $4 ":" $16 ; }' )" "ready:active"
rigEnv=()

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MANAGER SESSION SCAN WAIT CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SESSION_SCAN_WAIT: OK (%d assertions, offline)\n' "$rigPass"
