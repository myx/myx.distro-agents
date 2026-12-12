#!/usr/bin/env bash
## Behavioural check on S15's duty batch (epic-blueprint-20261102T0000Z-refactorings, S15 Open 1 and Open 2, S15.6): a
## duty keeps its batch outside the agent, parks the session it leaves on a quiet wait, and picks one that is ready.
## Its statements are listed in MAGIC.md, "The duty batch".
set -u
: "${MMDAPP:?MMDAPP is not set}"
: "${MDLT_ORIGIN:?MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subject is absent before the change lands, and every statement below is then false: the base run reads
## 10 of 10 failed, each naming what it wanted. The rig itself starts either way, so no failure here is a rig fault.
## Its own file, found by the function it defines over the subsystem folders, never by one fixed folder: a move of the
## file leaves this check running, and every load below names this one found file.
rigSubject="$( grep -l -F 'AgentsToolsDutyBatch(){' "$rigPackage"/sh-lib/*/"AgentsTools.DutyBatch.decl.include" 2> /dev/null | sed -n 1p )"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyBatchCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigMember=rig-a
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
## All the calls below are the batch's own: one process each, holding one workspace, exactly as a duty of the
## member reaches it. `park` writes the marker and `pick` answers what the idle wait takes.
rigBatch(){ ## workspace, operation and its words
	[ -f "$rigSubject" ] || { printf 'none' ; return 0 ; }
	MMDAPP="$1" MDAT_DUTY_BATCH_FILE="$rigSubject" bash -c '
		. "$MDAT_DUTY_BATCH_FILE" || exit 1
		case "$1" in
			park) AgentsToolsDutyBatch "$2" "$3" ;;
			state) AgentsToolsDutyBatchStateInto rigState "$2" "$3" ; printf "%s" "$rigState" ;;
			pick) AgentsToolsDutyBatchReadyPickInto rigPicked "$2" "${3:-}" || { printf "none" ; exit 0 ; } ; printf "%s" "$rigPicked" ;;
		esac
	' rigbatch "${@:2}" 2> /dev/null
}
## Whether the duty has left the session, read off the marker the writer made.
## A session and its chat, made by the stores' own writers: the session by the session store's own `AgentsToolsSessionStoreWrite`,
## its chat by the chat's own append, so the readiness rule is read against what the tooling really makes. No store path is
## built here: both functions build it from the workspace.
rigChatLog="$rigTmp/chat.log"
rigChat(){ ## session
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" || exit 1
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.decl.include" || exit 1
		AgentsToolsSessionStoreWrite "$1" "RIG00000:1700000000.000000" || exit 1
		printf "rig message\n" | AgentsToolsSessionChatAppend "$1" rig-bot all - - own > /dev/null 2>&1
	' rigchat "$1" > "$rigChatLog" 2>&1 || rigRefuse "the session $1 and its chat could not be written by the stores' own writers: $( tail -2 "$rigChatLog" 2> /dev/null | tr '\n' ' ' )"
}
## Whether the duty has left the session, asked of the batch's own reader: no path of the batch is built here.
rigParked(){ ## workspace, member, session
	rigBatch "$1" state "$2" "$3"
}
rigMarks(){ ## workspace, member, session... -- which of these the duty has left, named
	local marksWs="$1" marksMember="$2" marksOne marksOut=""
	shift 2
	for marksOne in "$@" ; do
		[ -z "$( rigBatch "$marksWs" state "$marksMember" "$marksOne" )" ] || marksOut="$marksOut$marksOne "
	done
	printf '%s' "$marksOut"
}


echo "-- 1. a session the duty leaves is parked, and nothing is picked while nothing else is ready --"
rigAssert "the writer parks the session it is given" "$( rigBatch "$rigWs" park "$rigMember" rig-s-one ; rigParked "$rigWs" "$rigMember" rig-s-one )" "parked"
rigAssert "and the batch holds that one mark, and no other" "$( rigMarks "$rigWs" "$rigMember" rig-s-one rig-s-absent )" "rig-s-one "
rigAssert "with no other session ready, the pick takes nothing" "$( rigBatch "$rigWs" pick "$rigMember" rig-s-one )" "none"

echo "-- 2. a message written after the stamp makes a parked session ready, and it is picked --"
rigBatch "$rigWs" park "$rigMember" rig-s-two > /dev/null
sleep 2
rigChat rig-s-two
rigAssert "a message in a parked session makes it ready and picked" "$( rigBatch "$rigWs" pick "$rigMember" rig-s-one )" "rig-s-two"
rigAssert "the session the duty is in is never picked" "$( rigBatch "$rigWs" pick "$rigMember" rig-s-two )" "none"

echo "-- 3. the ready TTL --"
rigChat rig-s-three
rigBatch "$rigWs" park "$rigMember" rig-s-three > /dev/null
sleep 2
rigAssert "inside the TTL, a parked session with an older chat is not ready" \
	"$( MDAT_DUTY_READY_TTL_SECONDS=100000 rigBatch "$rigWs" pick "$rigMember" "" )" "rig-s-two"
rigAssert "past the TTL it is ready, and being the older line it is picked" \
	"$( MDAT_DUTY_READY_TTL_SECONDS=1 rigBatch "$rigWs" pick "$rigMember" "" )" "rig-s-one"

echo "-- 4. the batch is kept outside the agent --"
rigAssert "a fresh process reads the same lines" "$( rigParked "$rigWs" "$rigMember" rig-s-one ; printf ' ' ; rigParked "$rigWs" "$rigMember" rig-s-three )" "parked parked"
rigAssert "a workspace holding no batch picks nothing" "$( rigBatch "$rigTmp/nowhere" pick "$rigMember" "" )" "none"

echo "-- 5. the order: of two ready sessions the earlier is picked --"
rigBatch "$rigWs" park "$rigMember" rig-s-five > /dev/null
sleep 2
rigBatch "$rigWs" park "$rigMember" rig-s-six > /dev/null
rigAssert "the earlier ready line is picked before the later" "$( MDAT_DUTY_READY_TTL_SECONDS=1 rigBatch "$rigWs" pick "$rigMember" "" )" "rig-s-one"

printf 'DUTY_BATCH: %s (%d passed, %d failed)\n' "$([ "$rigFailCount" = 0 ] && echo OK || echo FAIL)" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ] || exit 1
exit 0
