#!/usr/bin/env bash
## Behavioural check on what a Wait says about the caller's own CheckList (: an idle Wait returns the unclosed items

## instead of waiting, so a member finishes or closes them before it waits for DISMISSED, and every other Wait carries the count
## alone). Through the real Wait tool (AgentsUniversalHarness.sh --intern-tool Wait) and its own stateful call, offline: a plain
## file: source where a source is named, and a curl that fails at once, so no request leaves the machine. Held:
##   1. a TIMEOUT of a Wait that named a source carries the count, and never the items
##   2. so does a wait that delivers an arrival
##   3. a list with every item closed says so, and a session with no list says to write one
##   4. an idle Wait -- no source named, and a handback given -- returns at once with the open items
##   5. and it does so again on the very next call, unchanged list and all (S22 item 6: the list is the queue)
##   6. mode continue is waiting on purpose, so it makes the ordinary wait and carries the count alone
##   7. an idle Wait with nothing open waits as it always did
##   8. a work duty's list is its round: its Wait is given the open items first even where it names a source of its own or
##      continues, so one open ask holds only the item it gates; control: a duty with nothing open waits
##   9. a pending item due later is no open work, for an idle Wait and for a duty's Wait: the Wait goes on to wait. Held as before:
##      an item due now or past, one with no due mark, one in progress, one a parent set, and any such item beside one due later
##  10. the list's own wait item is the call being made, so it holds no idle Wait, pending or in progress, for an idle Wait and for a
##      duty's Wait. Held as before: any other open item, beside it or alone, and a wait item a parent set; and it is never counted or carried
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigMember="magic-tester"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to send under"

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessWaitCheckListCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigWs/bin"
printf 'SLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
## A curl that fails at once: the sources a call names are files, and the default ones are read into WAIT-NEVER-READ without a request.
printf '#!/bin/sh\nexit 22\n' > "$rigWs/bin/curl"
chmod +x "$rigWs/bin/curl"

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigSession="rig-wait-checklist"
rigFolder="$rigWs/.local/agents/sessions/$rigSession"
rigList="$rigFolder/$rigMember.checklist.md"
rigFile="$rigWs/quiet.txt"
: > "$rigFile"

rigCall(){ ## json argument object, the wait's own bound in seconds
	local rigBound="${2:-2}"
	( cd "$rigWs" && printf '%s' "$1" | env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT MDAT_SPAWN_SESSION_ID="$rigSession" MMDAPP="$rigWs" MDAT_SPAWN_AGENT="$rigMember" MDAT_HARNESS_WAIT_TIMEOUT="$rigBound" PATH="$rigWs/bin:$PATH" \
		bash "$rigHarness" --intern-tool Wait ) > "$rigWs/out" 2> "$rigWs/err"
}
rigIso(){ ## seconds from now, as a UTC date-time
	date -u -r "$(( $( date +%s ) + $1 ))" +%Y-%m-%dT%H:%M:%S 2> /dev/null || date -u -d "@$(( $( date +%s ) + $1 ))" +%Y-%m-%dT%H:%M:%S
}
rigHead(){ head -1 "$rigWs/out" | sed 's/ (.*//' ; }
rigLines(){ LC_ALL=C grep -c -e "$1" "$rigWs/out" ; }

echo "-- 1. a Wait that named a source, come back quiet --"
mkdir -p "$rigFolder"
printf -- '- [x] Read the plan\n- [~] Fix the index (in progress: Fixing the index)\n- [ ] Run the suite\n' > "$rigList"
rigCall "{\"sources\":\"file:$rigFile\",\"timeout\":2}"
rigAssert "the call is a TIMEOUT" "$( rigHead )" "WAIT-RESULT: TIMEOUT"
rigAssert "the count is carried, and only the count" "$( rigLines '^CHECKLIST: 1 pending, 1 in progress -- mark done what finished, add what you took on$' )" "1"
rigAssert "no item is carried" "$( rigLines '^- \[ \] ' )" "0"

echo "-- 2. a wait that delivers an arrival --"
: > "$rigFile"
( sleep 1 ; printf 'arrived\n' > "$rigFile" ) &
rigCall "{\"sources\":\"file:$rigFile\",\"timeout\":8}" 8
rigAssert "the arrival is delivered" "$( head -1 "$rigWs/out" )" "WAIT-RESULT: RECEIVED"
rigAssert "the arrival carries the count too" "$( rigLines '^CHECKLIST: 1 pending, 1 in progress -- mark done what finished, add what you took on$' )" "1"
rigAssert "and still no item" "$( rigLines '^- \[ \] ' )" "0"

echo "-- 3. every item closed, and no list at all --"
printf -- '- [x] Read the plan\n- [x] Fix the index\n- [x] Run the suite\n' > "$rigList"
rigCall "{\"mode\":\"continue\"}"
rigAssert "a closed list says how many" "$( rigLines '^CHECKLIST: all 3 closed$' )" "1"
rm -f "$rigList"
rigCall "{\"mode\":\"continue\"}"
rigAssert "a session with no list is told to write one" "$( rigLines '^CHECKLIST: none on record, so write one with CheckList$' )" "1"

echo "-- 4. an idle Wait returns the open items at once --"
printf -- '- [x] Read the plan\n- [~] Fix the index (in progress: Fixing the index)\n- [ ] Run the suite\n' > "$rigList"
date +%s > "$rigFolder/handback.given"
rigCall '{"timeout":2}'
rigAssert "it returns the items, not a wait" "$( head -1 "$rigWs/out" )" "CHECKLIST: 1 pending, 1 in progress. Finish or close them before you wait for DISMISSED."
rigAssert "the pending item is carried" "$( rigLines '^- \[ \] ' )" "1"
rigAssert "the in-progress item is never carried as a line" "$( rigLines '^- \[~\] ' )" "0"
rigAssert "nothing was waited on" "$( rigLines '^WAIT-RESULT' )" "0"

echo "-- 5. the same call again, with the list unchanged, returns them again --"
rigCall '{"timeout":2}'
rigAssert "the list is the queue, so it returns again, not a wait" "$( head -1 "$rigWs/out" )" "CHECKLIST: 1 pending, 1 in progress. Finish or close them before you wait for DISMISSED."
rigAssert "the pending item is carried again" "$( rigLines '^- \[ \] ' )" "1"
rigAssert "and still no wait" "$( rigLines '^WAIT-RESULT' )" "0"

echo "-- 6. mode continue is waiting on purpose, and checks nothing --"
rigCall '{"mode":"continue","timeout":2}'
rigAssert "it makes the ordinary wait" "$( rigHead )" "WAIT-RESULT: TIMEOUT"
rigAssert "and carries the count alone" "$( rigLines '^CHECKLIST: 1 pending, 1 in progress -- mark done what finished, add what you took on$' )" "1"

echo "-- 7. an idle Wait with nothing open waits --"
printf -- '- [x] Read the plan\n- [x] Fix the index\n- [x] Run the suite\n' > "$rigList"
rigCall '{"timeout":2}'
rigAssert "nothing open, so it waits" "$( rigHead )" "WAIT-RESULT: TIMEOUT"
rigAssert "and says the list is closed" "$( rigLines '^CHECKLIST: all 3 closed$' )" "1"

echo "-- 8. a work duty is given its open items first, whatever its Wait names --"
rigDuty="rig-wait-duty"
mkdir -p "$rigWs/.local/agents/sessions/$rigDuty" "$rigWs/.local/agents/spawned/$rigDuty"
printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: %s\nroutine: magic-coordinator.work-duty.routine.md\nstatus: spawn-started\n---\n' "$rigDuty" "$rigDuty" "$rigMember" > "$rigWs/.local/agents/spawned/$rigDuty/$rigDuty.spawn.md"
printf -- '- [x] the inbox\n- [ ] the due items\n' > "$rigWs/.local/agents/spawned/$rigDuty/$rigMember.checklist.md"
rigSessionWas="$rigSession" ; rigSession="$rigDuty"
rigCall "{\"sources\":\"file:$rigFile\",\"timeout\":2}"
rigAssert "a duty naming a source of its own is given its open item, not a wait" "$( head -1 "$rigWs/out" ):$( rigLines '^WAIT-RESULT' )" "CHECKLIST: 1 pending. Finish or close them before you wait for DISMISSED.:0"
rigCall '{"mode":"continue","timeout":2}'
rigAssert "a duty continuing its wait is given it too" "$( head -1 "$rigWs/out" ):$( rigLines '^WAIT-RESULT' )" "CHECKLIST: 1 pending. Finish or close them before you wait for DISMISSED.:0"
printf -- '- [x] the inbox\n- [x] the due items\n' > "$rigWs/.local/agents/spawned/$rigDuty/$rigMember.checklist.md"
rigCall "{\"sources\":\"file:$rigFile\",\"timeout\":2}"
rigAssert "control: a duty with nothing open waits on what it named" "$( rigHead )" "WAIT-RESULT: TIMEOUT"
rigSession="$rigSessionWas"

echo "-- 9. an item due later is no open work yet --"
rigLater="$( rigIso 3600 )" ; rigEarlier="$( rigIso -3600 )"
rigDueCases(){ ## the list file, what is called, the wait's json argument object
	local rigDueMarks="${1%.checklist.md}.checklist-sources.md"
	printf -- '- [ ] RIG-LATER-ITEM (due: %s)\n' "$rigLater" > "$1"
	rigCall "$3"
	rigAssert "$2: a pending item due in an hour lets the Wait through" "$( rigLines '^WAIT-RESULT' )" "1"
	printf -- '- [ ] RIG-EARLIER-ITEM (due: %s)\n' "$rigEarlier" > "$1"
	rigCall "$3"
	rigAssert "$2: a pending item due an hour ago is held" "$( rigLines '^WAIT-RESULT' )" "0"
	printf -- '- [ ] RIG-PLAIN-ITEM\n' > "$1"
	rigCall "$3"
	rigAssert "$2: control: a pending item with no due mark is held" "$( rigLines '^WAIT-RESULT' ):$( rigLines '^CHECKLIST: 1 pending' )" "0:1"
	printf -- '- [~] RIG-ACTIVE-ITEM (due: %s)\n' "$rigLater" > "$1"
	rigCall "$3"
	rigAssert "$2: an item in progress due in an hour is held" "$( rigLines '^WAIT-RESULT' )" "0"
	printf -- '- [ ] RIG-ACTIVE-ITEM (due: %s) (in progress: Working on it)\n' "$rigLater" > "$1"
	rigCall "$3"
	rigAssert "$2: a pending item in the in-progress form, due in an hour, is held" "$( rigLines '^WAIT-RESULT' )" "0"
	printf -- '- [ ] RIG-LATER-ITEM (due: %s)\n- [ ] RIG-PLAIN-ITEM\n' "$rigLater" > "$1"
	rigCall "$3"
	rigAssert "$2: an item due in an hour beside one with no due mark is held, and only the plain one is counted" "$( rigLines '^WAIT-RESULT' ):$( rigLines '^CHECKLIST: 1 pending' )" "0:1"
	printf -- '- [ ] RIG-LATER-ITEM (due: %s)\n- [ ] RIG-EARLIER-ITEM (due: %s)\n' "$rigLater" "$rigEarlier" > "$1"
	rigCall "$3"
	rigAssert "$2: an item due in an hour beside one due an hour ago is held" "$( rigLines '^WAIT-RESULT' )" "0"
	printf -- '- [ ] RIG-LATER-PARENT (due: %s)\n' "$rigLater" > "$1"
	printf -- 'parent\tRIG-LATER-PARENT\n' > "$rigDueMarks"
	rigCall "$3"
	rigAssert "$2: an item a parent set, due in an hour, is held" "$( rigLines '^WAIT-RESULT' )" "0"
	rm -f "$rigDueMarks"
}
date +%s > "$rigFolder/handback.given"
rigDueCases "$rigList" "idle Wait" '{"timeout":2}'
rigSessionWas="$rigSession" ; rigSession="$rigDuty"
rigDueCases "$rigWs/.local/agents/spawned/$rigDuty/$rigMember.checklist.md" "duty Wait" "{\"sources\":\"file:$rigFile\",\"timeout\":2}"
rigSession="$rigSessionWas"

echo "-- 9b. an edit, a once or a read is never held by an item past its due time --"
for rigPass in '{"mode":"close"}' '{"mode":"read-from-sources"}' "{\"mode\":\"once\",\"sources\":\"file:$rigFile\",\"timeout\":2}" ; do
	printf -- '- [ ] RIG-EARLIER-ITEM (due: %s)\n' "$rigEarlier" > "$rigList"
	rigCall "$rigPass"
	rigAssert "$rigPass passes an item past due" "$( rigLines '^WAIT-RESULT' )" "1"
	rigSession="$rigDuty"
	printf -- '- [ ] RIG-EARLIER-ITEM (due: %s)\n' "$rigEarlier" > "$rigWs/.local/agents/spawned/$rigDuty/$rigMember.checklist.md"
	rigCall "$rigPass"
	rigAssert "$rigPass of a duty passes it too" "$( rigLines '^WAIT-RESULT' )" "1"
	rigSession="$rigSessionWas"
done

echo "-- 10. the list's own wait item holds no idle Wait --"
rigWaitCases(){ ## the list file, what is called, the wait's json argument object
	local rigWaitMarks="${1%.checklist.md}.checklist-sources.md" rigWaitText='wait for more: call `ThisSession`, operation `idle-wait`.'
	printf -- '- [ ] %s\n' "$rigWaitText" > "$1"
	rigCall "$3"
	rigAssert "$2: the wait item pending lets the Wait through" "$( rigLines '^WAIT-RESULT' )" "1"
	printf -- '- [~] %s (in progress: Waiting)\n' "$rigWaitText" > "$1"
	rigCall "$3"
	rigAssert "$2: the wait item in progress lets the Wait through" "$( rigLines '^WAIT-RESULT' )" "1"
	printf -- '- [ ] %s (in progress: Waiting)\n' "$rigWaitText" > "$1"
	rigCall "$3"
	rigAssert "$2: the wait item in the in-progress form lets the Wait through" "$( rigLines '^WAIT-RESULT' )" "1"
	printf -- '- [ ] wait-for-more\n' > "$1"
	rigCall "$3"
	rigAssert "$2: the bare step name of the wait item lets the Wait through" "$( rigLines '^WAIT-RESULT' )" "1"
	printf -- '- [x] RIG-DONE-ITEM\n- [ ] %s\n' "$rigWaitText" > "$1"
	rigCall "$3"
	rigAssert "$2: the wait item pending beside a closed item lets the Wait through" "$( rigLines '^WAIT-RESULT' )" "1"
	printf -- '- [ ] %s\n- [ ] RIG-OTHER-ITEM\n' "$rigWaitText" > "$1"
	rigCall "$3"
	rigAssert "$2: another pending item beside the wait item holds the Wait" "$( rigLines '^WAIT-RESULT' )" "0"
	rigAssert "$2: and only that item is counted and carried" "$( rigLines '^CHECKLIST: 1 pending\. ' ):$( rigLines '^- \[ \] RIG-OTHER-ITEM$' ):$( rigLines 'wait for more' )" "1:1:0"
	printf -- '- [~] %s (in progress: Waiting)\n- [ ] RIG-OTHER-ITEM\n' "$rigWaitText" > "$1"
	rigCall "$3"
	rigAssert "$2: another pending item beside the wait item in progress holds the Wait" "$( rigLines '^WAIT-RESULT' )" "0"
	rigAssert "$2: and the wait item in progress is not counted as work in progress" "$( head -1 "$rigWs/out" )" "CHECKLIST: 1 pending. Finish or close them before you wait for DISMISSED."
	printf -- '- [~] RIG-ACTIVE-ITEM (in progress: Working on it)\n- [ ] %s\n' "$rigWaitText" > "$1"
	rigCall "$3"
	rigAssert "$2: another item in progress beside the wait item pending holds the Wait" "$( rigLines '^WAIT-RESULT' ):$( head -1 "$rigWs/out" )" "0:CHECKLIST: 0 pending, 1 in progress. Finish or close them before you wait for DISMISSED."
	printf -- '- [ ] RIG-PLAIN-ITEM\n' > "$1"
	rigCall "$3"
	rigAssert "$2: control: a list with no wait item holds the Wait as it did" "$( rigLines '^WAIT-RESULT' ):$( rigLines '^CHECKLIST: 1 pending' )" "0:1"
	printf -- '- [ ] %s\n' "$rigWaitText" > "$1"
	printf -- 'parent\t%s\n' "$rigWaitText" > "$rigWaitMarks"
	rigCall "$3"
	rigAssert "$2: control: a wait item a parent set holds the Wait" "$( rigLines '^WAIT-RESULT' ):$( rigLines '^CHECKLIST: 1 pending' )" "0:1"
	rm -f "$rigWaitMarks"
}
date +%s > "$rigFolder/handback.given"
rigWaitCases "$rigList" "idle Wait" '{"timeout":2}'
rigSessionWas="$rigSession" ; rigSession="$rigDuty"
rigWaitCases "$rigWs/.local/agents/spawned/$rigDuty/$rigMember.checklist.md" "duty Wait" "{\"sources\":\"file:$rigFile\",\"timeout\":2}"
rigSession="$rigSessionWas"

echo "-- 11. a Wait shows where the run stands, from the session's own stack --"
printf -- '- [x] Read the plan\n- [x] Fix the index\n- [x] Run the suite\n' > "$rigList"
mkdir -p "$rigWs/.local/agents/spawned/$rigSession"
printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: %s\nroutine-stack: rig-a.routine.md:open\nroutine-stack: rig-b.routine.md:current\n---\n' \
	"$rigSession" "$rigSession" "$rigMember" > "$rigWs/.local/agents/spawned/$rigSession/$rigSession.spawn.md"
rigCall '{"mode":"continue","timeout":2}'
rigAssert "the Wait names the routine in force"                "$( rigLines '^STACK: rig-b.routine.md in force' )" 1
rigAssert "and the frame a return reaches"                     "$( rigLines '^STACK: rig-b.routine.md in force, and the frame below it still asks for work -- NEXT: return to rig-a.routine.md$' )" 1
printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: %s\nroutine-stack: rig-a.routine.md:done\nroutine-stack: rig-b.routine.md:current\n---\n' \
	"$rigSession" "$rigSession" "$rigMember" > "$rigWs/.local/agents/spawned/$rigSession/$rigSession.spawn.md"
rigCall '{"mode":"continue","timeout":2}'
rigAssert "with no frame below asking for work, it names the handback" "$( rigLines '^STACK: rig-b.routine.md in force, and no frame below it asks for work -- NEXT: hand back$' )" 1
rm -f "$rigWs/.local/agents/spawned/$rigSession/$rigSession.spawn.md"
rigCall '{"mode":"continue","timeout":2}'
rigAssert "control: a session with no record gets no standing line" "$( rigLines '^STACK: ' )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS WAIT CHECKLIST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_WAIT_CHECKLIST: OK (%d assertions, offline)\n' "$rigPassCount"
