#!/usr/bin/env bash
## Behavioural check on the restart's join (sh-lib/board/AgentsTools.ReviewFlow.decl.include, AgentsToolsReviewFlowReviewRestart):
## a session is joined by its id and any board state, and a failed or absent join is refused, never spawned into the caller's session.
##   1. no-thread record, the session is still passed; 2. a control names another session.
##   3. a failed join is refused, once, with the session id; 4. a processed item is passed in the board state list.
##   5. a record with no session is refused, with no spawn.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigInclude="$rigPackage/sh-lib/board/AgentsTools.ReviewFlow.decl.include"
[ -f "$rigInclude" ] || { echo "⛔ ERROR: no $rigInclude" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsReviewRestartJoinCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+wX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
rigSid="rig-session"
mkdir -p "$rigWs/.local/agents/spawned/$rigSid" "$rigWs/.local/agents/sessions/$rigSid" \
	"$rigData/board/running" "$rigData/vault" "$rigData/inboxes/rig-member/incoming" || exit 1
printf -- '---\nspawn-id: %s\nsession-id: %s\nowner: rig-member\nstatus: spawn-failed\n---\n' "$rigSid" "$rigSid" \
	> "$rigWs/.local/agents/spawned/$rigSid/$rigSid.spawn.md" || exit 1
printf -- '---\ntype: task\nowner: rig-member\n---\n\n# rig task\n' | rigOwnerBoardPut running task-rig-restart.md || exit 1
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
## The spawn is a recorder: the real proxy is never started, and the args it would have taken are printed.
rigRestartCall(){ ## the record to restart
	rigArgsFile="$rigTmp/args.$$"
	: > "$rigArgsFile"
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_ARGS_FILE="$rigArgsFile" RIG_JOIN_FAILS="${RIG_JOIN_FAILS:-no}" bash -c '
		. "$1" || exit 9
		AgentsToolsReviewFlow(){
			printf "%s\n" "$*" >> "$RIG_ARGS_FILE"
			case " $* " in *" --session-id "*) [ "$RIG_JOIN_FAILS" != yes ] || { echo "ERROR: the session join was refused by the rig" >&2 ; return 1 ; } ;; esac
			printf "RETURN: restarted rig-member on task-rig-restart.md\n"
		}
		AgentsToolsReviewFlowReviewRecord(){ return 0 ; }
		AgentsToolsReviewFlowReviewRestart task-rig-restart.md "$2" "" rig-tester
	' rig-restart "$rigInclude" "$1" > "$rigTmp/restart.out" 2>&1
	cat "$rigArgsFile"
}
echo "-- 1. no-thread record, the session is still passed --"
printf -- '---\nspawn-id: %s\nsession-id: %s\nowner: rig-member\nstatus: spawn-failed\n---\n' "$rigSid" "$rigSid" \
	> "$rigWs/.local/agents/spawned/$rigSid/$rigSid.spawn.md"
rigArgs="$( rigRestartCall "$rigWs/.local/agents/spawned/$rigSid/$rigSid.spawn.md" )"
rigAssert "the spawn args carry the session id" "$( printf '%s\n' "$rigArgs" | LC_ALL=C grep -c -- "--session-id $rigSid" )" "1"
rigAssert "and the record carried no thread" "$( grep -c '^session-thread:' "$rigWs/.local/agents/spawned/$rigSid/$rigSid.spawn.md" )" "0"
echo "-- 2. the control: a record that names another session passes that one --"
rigSid2="rig-session-b"
mkdir -p "$rigWs/.local/agents/spawned/$rigSid2" "$rigWs/.local/agents/sessions/$rigSid2"
printf -- '---\nspawn-id: %s\nsession-id: %s\nowner: rig-member\nstatus: spawn-failed\n---\n' "$rigSid2" "$rigSid2" \
	> "$rigWs/.local/agents/spawned/$rigSid2/$rigSid2.spawn.md"
rigArgs2="$( rigRestartCall "$rigWs/.local/agents/spawned/$rigSid2/$rigSid2.spawn.md" )"
rigAssert "the second session is the one passed" "$( printf '%s\n' "$rigArgs2" | LC_ALL=C grep -c -- "--session-id $rigSid2" )" "1"
echo "-- 3. a failed join is refused, never retried without the session id --"
printf -- '---\nspawn-id: %s\nsession-id: %s\nowner: rig-member\nstatus: spawn-failed\nsession-thread: rig-channel:1234\n---\n' "$rigSid" "$rigSid" \
	> "$rigWs/.local/agents/spawned/$rigSid/$rigSid.spawn.md"
RIG_JOIN_FAILS=yes
rigArgsFail="$( rigRestartCall "$rigWs/.local/agents/spawned/$rigSid/$rigSid.spawn.md" )"
RIG_JOIN_FAILS=no
rigAssert "one spawn call, with the session id" "$( printf '%s\n' "$rigArgsFail" | LC_ALL=C grep -c '^' ) $( printf '%s\n' "$rigArgsFail" | LC_ALL=C grep -c -- "--session-id $rigSid" )" "1 1"
rigAssert "the failed join is reported as not restarted" "$( grep -c 'RETURN: not restarted:' "$rigTmp/restart.out" )" "1"
echo "-- 4. the board item is read in any state --"
rigOwnerBoardMove running processed task-rig-restart.md || exit 1
rigArgsState="$( rigRestartCall "$rigWs/.local/agents/spawned/$rigSid/$rigSid.spawn.md" )"
rigAssert "the spawn sees the processed state" "$( printf '%s\n' "$rigArgsState" | LC_ALL=C grep -c -- '--board-state processed' )" "1"
echo "-- 5. a record with no session to join is refused, with no spawn --"
rigNoSidRecord="$rigTmp/nosid.spawn.md"
printf -- '---\nspawn-id: rig-no-session\nowner: rig-member\nstatus: spawn-failed\n---\n' > "$rigNoSidRecord"
rigArgsNoSid="$( rigRestartCall "$rigNoSidRecord" )"
rigAssert "no spawn call is made without a session" "$( printf '%s' "$rigArgsNoSid" | LC_ALL=C grep -c '^' )" "0"
rigAssert "the refusal says there is no session to join" "$( grep -c 'RETURN: not restarted: task-rig-restart records no session to join' "$rigTmp/restart.out" )" "1"
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ REVIEW RESTART JOIN CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'REVIEW_RESTART_JOIN: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
