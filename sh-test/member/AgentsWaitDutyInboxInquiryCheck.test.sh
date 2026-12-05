#!/usr/bin/env bash
## Behavioural check on the `inquiries` source of a duty's wait (AgentsWaitProbeInquiries, sh-lib/wait/AgentsTools.MemberWaitLocal.include, and the
## floor of a session's wait, sh-lib/wait/AgentsTools.MemberWaitSources.include). A duty works inquiries. Its notes are read by its input scan,
## and it touches no other document of its inbox. So its routine's `wait-sources:` names `inquiries:{{team-member}}`, which lists the `inquiry-*`
## items of the inbox alone. Held:
##   1. a duty session's default wait, with no source named: its sources hold `inquiries:magic-coordinator` from its routine and no `inbox:` source,
##      and, its inbox holding a state note, a sweep note, a reflection and another document, no inbox-typed source arrived and none of the four is named
##   2. an inquiry beside them: `inquiries:magic-coordinator` arrived, the inquiry is named, and none of the four is
##   3. an explicit `inquiries:magic-coordinator` in a session that runs no routine lists the inquiry alone
##   4. an explicit `inbox:magic-coordinator`, in a session that runs no routine and in a duty session, keeps the whole listing, all five named
##   5. `inquiries:` of another member is refused as `inbox:` of another member is
## Offline: a Slack-shaped fake curl logs and answers any call; every tree is this rig's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
## A wait may start the control thread of a session of its rig that is not finished: the rig ends it.
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitDutyInboxInquiryCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; chmod -R u+rwx -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigW="$rigTmp/ws" rigD="$rigTmp/data" rigH="$rigTmp/home"
mkdir -p "$rigW/.local/.agents" "$rigW/.local/agents/spawned/rig" "$rigW/.local/agents/members/magic-coordinator" "$rigH"
## The rig's own workspace has a source folder: the context of the tool is detected from it.
rigCopyTree "${rigHere%/myx/myx.distro-agents/sh-lib}" "$rigW/source" || rigRefuse "the rig's source copy could not be made"
printf '# magic-coordinator\n' > "$rigW/.local/agents/members/magic-coordinator/SKILL.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigW/.local/.agents/magic-team.agent.env"
rigIn="$rigD/inboxes/magic-coordinator/incoming"
rigInboxReady "$rigD" magic-coordinator
rigDoc(){ ## file name, type -- one document in the coordinator's incoming/
	printf -- '---\ntype: %s\nfrom: magic-librarian\ndate: 2026-10-18 09:00 +0000\n---\n\n# Rig document %s\n' "$2" "$1" > "$rigIn/$1"
}
## What a duty's inbox holds beside its inquiries: the routine's own state note, the sweep's note, a reflection, and a document of another kind.
rigOthers="note-20261020T000000Z-work-duty-state-and-lock.md note-20260812T231137Z-sweep-state.md reflection-20261018T0900Z-rig.md memo-20261018T0900Z-rig.md"
rigDoc note-20261020T000000Z-work-duty-state-and-lock.md note
rigDoc note-20260812T231137Z-sweep-state.md note
rigDoc reflection-20261018T0900Z-rig.md reflection
rigDoc memo-20261018T0900Z-rig.md memo
rigInquiry="inquiry-20261018T0900Z-rig.md"
rigRecord(){ ## session id, routine -- the spawn record that says which routine the session runs
	printf -- '---\nspawn-id: %s\nsession-id: %s\nroutine: %s\nstatus: spawn-started\n---\n\n# Spawn session: %s\n' "$1" "$1" "$2" "$1" > "$rigW/.local/agents/spawned/rig/$1.spawn.md"
}
rigWait(){ ## result name, session id, sources named (none: the default wait) -- one pass of a wait of that session
	local waitRc=0 waitName="$1" waitId="$2" waitSources=() waitOne
	shift 2
	for waitOne in "$@" ; do waitSources+=( --wait-source "$waitOne" ) ; done
	## The wait is the session's default wait by its id, as the harness makes it (AgentsHarnessToolWait): a wait of another form has no
	## routine floor, and so no duty.
	## The routine of the session is found in the members' folders, which the rig names by the skillset of its copy of the package.
	( cd "$rigW" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SANDBOX_ROOT HOME="$rigH" MMDAPP="$rigW" MDLT_ORIGIN="$rigW/source" MDAT_DATA_ROOT="$rigD" RIG_SCENARIO="$rigTmp" \
		MDAT_SESSION_ID="$waitId" MDAT_SPAWN_SESSION_ID="$waitId" MDAT_SPAWN_AGENT=magic-coordinator MDAT_WAIT_REMIND=off MDAT_SKILLSET_ROOT="$rigW/source/myx/myx.distro-agents/skillset/magic-team" \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigW/source/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member magic-coordinator ${waitSources[@]+"${waitSources[@]}"} --wait-default --wait-session-id "$waitId" --wait-timeout 0 ) > "$rigTmp/$waitName.out" 2> "$rigTmp/$waitName.err" < /dev/null 4> /dev/null || waitRc=$?
	printf '%s' "$waitRc" > "$rigTmp/$waitName.rc"
}
rigResult(){ ## result name -- the outcome word of its WAIT-RESULT line, or none
	local resultWord
	resultWord="$( LC_ALL=C sed -n 's/^WAIT-RESULT: \([A-Z]*\).*/\1/p' "$rigTmp/$1.out" | head -1 )"
	printf '%s' "${resultWord:-none}"
}
rigRan(){ ## result name -- ran where the wait gave TIMEOUT or RECEIVED, else its word
	case "$( rigResult "$1" )" in TIMEOUT|RECEIVED) printf ran ;; *) rigResult "$1" ;; esac
}
rigInboxArrived(){ ## result name -- how many times the result says the inbox arrived
	LC_ALL=C grep -c -x -F -- '# arrived on: inbox:magic-coordinator' "$rigTmp/$1.out" || :
}
rigInquiriesArrived(){ ## result name -- how many times the result says the inquiries arrived
	LC_ALL=C grep -c -x -F -- '# arrived on: inquiries:magic-coordinator' "$rigTmp/$1.out" || :
}
rigSourcesLine(){ ## result name, pattern -- how many times the sources line of the result holds the pattern
	LC_ALL=C grep -c -E -- "^# sources: .*$2" "$rigTmp/$1.out" || :
}
rigNamedOthers(){ ## result name -- how many of the four documents that are no inquiry the result names
	local namedOne namedCount=0
	for namedOne in $rigOthers ; do
		! LC_ALL=C grep -q -F -- "$namedOne" "$rigTmp/$1.out" || namedCount=$(( namedCount + 1 ))
	done
	printf '%s' "$namedCount"
}
rigNamedInquiry(){ ## result name -- yes where the result names the inquiry
	LC_ALL=C grep -q -F -- "$rigInquiry" "$rigTmp/$1.out" && printf yes || printf no
}

echo "-- 1. a duty's default wait holds its inquiries, and a note, a reflection or another document of its inbox wakes nothing --"
rigRecord rig-duty-one magic-coordinator.work-duty.routine.md
rigWait d1 rig-duty-one
rigAssert "the wait ran"                                              "$( rigRan d1 )" ran
## The control of the rig itself: the wait knows the session, so its header names the routine's own sources beside the inquiries.
rigAssert "the wait is the duty session's: its sources hold the duty's tags" "$( rigSourcesLine d1 'tagged:magic-coordinator' )" 1
## Where that control fails, the wait's own header and its last errors say why the session was not taken as the duty's.
[ "$( rigSourcesLine d1 'tagged:magic-coordinator' )" = 1 ] || { LC_ALL=C grep -E '^(WAIT-RESULT|WAIT-MODE|# sources|# member)' "$rigTmp/d1.out" | cut -c1-300 | sed 's/^/        said: /' ; tail -4 "$rigTmp/d1.err" | cut -c1-300 | sed 's/^/        err: /' ; }
rigAssert "its sources hold inquiries:magic-coordinator from its routine"  "$( rigSourcesLine d1 'inquiries:magic-coordinator' )" 1
rigAssert "its sources hold no inbox: source"                          "$( rigSourcesLine d1 '(^| )inbox:' )" 0
rigAssert "no inbox-typed source arrived"                             "$( rigInboxArrived d1 ):$( rigInquiriesArrived d1 )" 0:0
rigAssert "none of the four documents is named"                       "$( rigNamedOthers d1 )" 0

echo "-- 2. an inquiry wakes it on the inquiries source, and it alone is named --"
rigDoc "$rigInquiry" inquiry
rigRecord rig-duty-two magic-coordinator.work-duty.routine.md
rigWait d2 rig-duty-two
rigAssert "RECEIVED, on the inquiries, with the inquiry named"        "$( rigResult d2 ):$( rigInquiriesArrived d2 ):$( rigNamedInquiry d2 )" "RECEIVED:1:yes"
rigAssert "the inbox itself is no source of it"                       "$( rigInboxArrived d2 )" 0
rigAssert "none of the four other documents is named"                 "$( rigNamedOthers d2 )" 0

echo "-- 3. an explicit inquiries source in a session that runs no routine lists the inquiry alone --"
rigWait q1 rig-plain-two inquiries:magic-coordinator
rigAssert "RECEIVED, on the inquiries, with the inquiry named and none of the four" "$( rigResult q1 ):$( rigInquiriesArrived q1 ):$( rigNamedInquiry q1 ):$( rigNamedOthers q1 )" "RECEIVED:1:yes:0"

echo "-- 4. an explicit inbox source keeps the whole listing --"
rigWait p1 rig-plain-one inbox:magic-coordinator
rigAssert "a session that runs no routine: RECEIVED, on the inbox, with the inquiry and the four named" "$( rigResult p1 ):$( rigInboxArrived p1 ):$( rigNamedInquiry p1 ):$( rigNamedOthers p1 )" "RECEIVED:1:yes:4"
rigRecord rig-duty-three magic-coordinator.work-duty.routine.md
rigWait d3 rig-duty-three inbox:magic-coordinator
rigAssert "a duty session: RECEIVED, on the inbox, with the inquiry and the four named" "$( rigResult d3 ):$( rigInboxArrived d3 ):$( rigNamedInquiry d3 ):$( rigNamedOthers d3 )" "RECEIVED:1:yes:4"

echo "-- 5. the inquiries of another member are refused, as its inbox is --"
rigWait r1 rig-plain-three inbox:magic-librarian
rigWait r2 rig-plain-four inquiries:magic-librarian
rigAssert "inbox: of another member: ERROR, naming the own inbox only" "$( rigResult r1 ):$( LC_ALL=C grep -c -F 'inbox:<own member name> is the own inbox only' "$rigTmp/r1.err" || : )" "ERROR:1"
rigAssert "inquiries: of another member: ERROR, naming the own inbox only" "$( rigResult r2 ):$( LC_ALL=C grep -c -F 'inquiries:<own member name> is the own inbox only' "$rigTmp/r2.err" || : )" "ERROR:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT DUTY INBOX INQUIRY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_DUTY_INBOX_INQUIRY: OK (%d assertions, offline)\n' "$rigPassCount"
