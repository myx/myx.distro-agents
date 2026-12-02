#!/usr/bin/env bash
## Behavioural check on what only magic-coordinator's work-duty scan carries (F7.12; --intern-op-work-duty-input-scan, and
## AgentsTools.ExternalOwnerItems.include): the items of the human-owner and of the external contacts that are due, and the open permission asks,
## found by script, with no agent. Held, run and not read, in a rig of this check's own:
##   1. THE SECTIONS stand in the scan of magic-coordinator and in no other member's: the external owners' items that are due, and the permission asks.
##   2. WHICH ITEMS: those of the coordinator's incoming/ and of the board's active states whose owner is the human-owner (an identity record) or a name
##      that is no member of the roster; not an item of a member, of the coordinator itself or of a state that is done (processed).
##   3. WHEN DUE: an item whose recheck-date has passed, or one that changed since the duty of the coordinator last started (the marker the schedule
##      keeps); one that waits for its owner, untouched and with a recheck-date ahead, is not due again.
##   4. NO MARKER (no duty has started yet): every such item is due. And a scan twice in a row reads the same (the wait of the duty watches it).
##   5. THE BOARD, for the rules of magic-coordinator.advance.routine, in the coordinator's scan and in no other member's: the items of the active states, the
##      review items, the registries, the items whose recheck-date has arrived (and not the ones ahead), and the dependencies as the tooling last computed them.
##   6. THE OPEN ASKS addressed to magic-coordinator, of any kind and any owner, opened through the tool: an open death ask of keeper-rig and an open
##      readback of another member are listed; one closed through the tool is not.
##   7. THE ORDER of the coordinator's scan: the section of the human-owner's messages (Slack) and the board's active-state section (the digest) stand before the inbox section, and every named section stands in the order of the duty (first occurrence of each heading), the handbacks-ready section right after Slack, the open steps of the active epics directly after the epic decisions.
##   8. THE INBOX IN ONE LINE PER ITEM in the coordinator's scan: an item of 200 body lines takes one line carrying its file name, sender, date and first body line, and a line says how a body is read.
##   9. THE OPENING stays first in the coordinator's scan: its title line, the `**HOLDING:**` line ahead of every section where holding is set, and its standing state-and-lock note, whole, ahead of the Slack section.
##  10. THE CONTROL: another member's scan of the same fixture is as the order left it, with no reflections section while learning is off and the inquiries section added, its inbox item whole.
## Offline: a Slack-shaped fake curl first on PATH.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWorkDutyCoordinatorScanCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigWs/.local/.agents" "$rigWs/.local/agents/sessions/rig-session" "$rigWs/.local/agents/schedule/duty" "$rigTmp/skills/magic-coordinator" "$rigTmp/skills/keeper-rig" "$rigTmp/skills/human-owner"
for rigMember in magic-coordinator keeper-rig ; do printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md" ; printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.armed.md" ; done
printf -- '---\nstatus: reference-only\n---\n# human-owner\n' > "$rigTmp/skills/human-owner/SKILL.md"
printf 'rig\n' > "$rigTmp/skills/human-owner/human-owner.basic.md"
cp "$rigTest/check-fixtures/work-duty.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigHasRow(){ ## rows, item, owner, recheck, why -- how many lines are exactly that row
	printf '%s\n' "$1" | LC_ALL=C grep -c -x -F "$( printf '%s\t%s\t%s\t%s' "$2" "$3" "$4" "$5" )" || :
}
rigItem(){ ## folder below the data root, name, owner, recheck-date (may be empty), age: old|new
	mkdir -p "$rigData/$1"
	printf -- '---\ntype: task\nowner: %s\n%s---\n\n# rig\n' "$3" "${4:+recheck-date: $4$'\n'}" > "$rigData/$1/$2"
	[ "$5" != old ] || touch -t 202610010000 "$rigData/$1/$2"
}
rigScan(){ ## member -- the scan of that member
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_WAIT_REMIND=off MDAT_WAIT_POLL_SECONDS=1 python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigTool" --intern-op-work-duty-input-scan "$1" --session-id rig-session 2> /dev/null < /dev/null )
}
rigSection(){ ## text -- the lines of the external owners' section
	printf '%s\n' "$1" | LC_ALL=C awk '/^## External owners/ { on = 1 ; next ; } /^## / { on = 0 ; } on && NF'
}
rigItem inboxes/magic-coordinator/incoming note-20261019T0100Z-rig-own.md magic-coordinator "" new
rigItem inboxes/magic-coordinator/incoming note-20261019T0101Z-rig-ext-new.md "human-owner" "" new
rigItem board/backlog task-20261019T0102Z-rig-ext-old.md human-owner "" old
rigItem board/backlog task-20261019T0103Z-rig-ext-recheck.md human-owner "2020-01-01 00:00 +0000" old
rigItem board/blocked approval-20261019T0104Z-rig-ext-future.md human-owner "2099-01-01 00:00 +0000" old
rigItem board/pending task-20261019T0105Z-rig-contact.md "contact:ndm-pm" "" new
rigItem board/running task-20261019T0106Z-rig-member.md keeper-rig "" new
rigItem board/processed task-20261019T0107Z-rig-done.md human-owner "" new
rigLong(){ ## folder below the data root, name, sender, owner -- an inbox item of 200 body lines
	mkdir -p "$rigData/$1"
	{ printf -- '---\ntype: inquiry\nfrom: %s\nowner: %s\ndate: 2026-10-19 01:10 +0000\n---\n\n# rig long item first line\n' "$3" "$4" ; LC_ALL=C awk 'BEGIN { for ( rigLine = 1 ; rigLine <= 198 ; rigLine++ ) { printf "rig-long-line-%d\n", rigLine ; } ; }' ; } > "$rigData/$1/$2"
}
rigLong inboxes/magic-coordinator/incoming inquiry-20261019T0110Z-rig-long.md keeper-rig magic-coordinator
rigItem inboxes/magic-coordinator/incoming note-20261020T000000Z-work-duty-state-and-lock.md magic-coordinator "" new
rigLong inboxes/keeper-rig/incoming inquiry-20261019T0111Z-rig-keeper-long.md magic-coordinator keeper-rig
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills" rigOwnerOrigin="$rigOrigin"
rigEpicName=epic-blueprint-20261118T0000Z-rig-scan
printf -- '---\ndocument-contract: vault-item.epic-blueprint\ntype: epic-blueprint\nfrom: magic-coordinator\ndate: 2026-11-18 00:00 +0200\n---\n# The rig scan epic\n\nSource: `rig.sketch.md`.\n\nBuilders: magic-developer.\n\n## Decisions\n\n- One rule holds.\n\n---\n\n## S1 - The rig feature\n\nOwner: magic-developer. State: open.\n\n1. One outcome. Owner: magic-developer.\n\n## Done\n\n' | rigOwnerVaultPut "$rigEpicName.md" || rigRefuse "the vault epic could not be written"
printf -- '---\ntype: task\nowner: magic-coordinator\nreferences: %s\n---\n\n# rig\n' "$rigEpicName" > "$rigData/board/pending/task-20261019T0120Z-rig-epic.md"
: > "$rigWs/.local/agents/schedule/duty/magic-coordinator"
touch -t 202610150000 "$rigWs/.local/agents/schedule/duty/magic-coordinator"
touch -t 202610010000 "$rigData/board/backlog/task-20261019T0102Z-rig-ext-old.md" "$rigData/board/backlog/task-20261019T0103Z-rig-ext-recheck.md" "$rigData/board/blocked/approval-20261019T0104Z-rig-ext-future.md"

echo "-- 1. the sections are the coordinator's --"
rigCoord="$( rigScan magic-coordinator )"
rigKeeper="$( rigScan keeper-rig )"
rigAssert "the coordinator's scan has the external owners' section and the permission asks" "$( printf '%s\n' "$rigCoord" | LC_ALL=C grep -c -e '^## External owners' -e '^## permission asks addressed to permission-escalation.routine' )" 2
rigAssert "a keeper's scan has neither" "$( printf '%s\n' "$rigKeeper" | LC_ALL=C grep -c -e '^## External owners' -e '^## permission asks' || : )" 0

echo "-- 2 and 3. which items, and when they are due --"
rigRows="$( rigSection "$rigCoord" )"
rigAssert "a new item of the human-owner in the coordinator's incoming/ is due, as changed" "$( rigHasRow "$rigRows" incoming/note-20261019T0101Z-rig-ext-new.md human-owner - changed )" 1
rigAssert "a board item of the human-owner whose recheck-date passed is due, as recheck-passed" "$( rigHasRow "$rigRows" backlog/task-20261019T0103Z-rig-ext-recheck.md human-owner '2020-01-01 00:00 +0000' recheck-passed )" 1
rigAssert "an item of an external contact that changed since the duty started is due" "$( rigHasRow "$rigRows" pending/task-20261019T0105Z-rig-contact.md contact:ndm-pm - changed )" 1
rigAssert "an old item that waits for its owner, with no recheck-date, is not due" "$( printf '%s\n' "$rigRows" | LC_ALL=C grep -c 'rig-ext-old' || : )" 0
rigAssert "one with a recheck-date ahead, untouched, is not due" "$( printf '%s\n' "$rigRows" | LC_ALL=C grep -c 'rig-ext-future' || : )" 0
rigAssert "an item of a member, one of the coordinator's own and one that is done are none of them listed" "$( printf '%s\n' "$rigRows" | LC_ALL=C grep -c -e 'rig-member' -e 'rig-own' -e 'rig-done' || : )" 0
rigAssert "three rows in all" "$( printf '%s\n' "$rigRows" | LC_ALL=C awk -F'\t' 'NF == 4' | wc -l | tr -d ' ' )" 3

echo "-- 4. no marker, and a scan twice --"
rm -f "$rigWs/.local/agents/schedule/duty/magic-coordinator"
rigAll="$( rigSection "$( rigScan magic-coordinator )" | LC_ALL=C awk -F'\t' 'NF == 4' | wc -l | tr -d ' ' )"
rigAssert "with no duty started yet, every such item is due: the five" "$rigAll" 5
rigAssert "a scan twice in a row reads the same (the external owners' and the asks' sections)" "$( rigScan magic-coordinator | LC_ALL=C awk '/^## External owners/ { on = 1 ; } /^## Slack/ { on = 0 ; } on' | cksum ):" "$( rigScan magic-coordinator | LC_ALL=C awk '/^## External owners/ { on = 1 ; } /^## Slack/ { on = 0 ; } on' | cksum ):"

echo "-- 5. the board sections --"
rigItem board/pending task-20261019T0108Z-rig-due.md keeper-rig "2020-01-01 00:00 +0000" old
rigCoord="$( rigScan magic-coordinator )"
rigKeeper="$( rigScan keeper-rig )"
rigAssert "the coordinator's scan has the board digest, the review items, the rechecks due and the dependencies" "$( printf '%s\n' "$rigCoord" | LC_ALL=C grep -c -x -e '## board digest' -e '## review items addressed to advance.routine' -e '## recheck dates due' -e '## board dependencies' -e '(none recomputed yet)' )" 5
rigAssert "a keeper's scan has none of them" "$( printf '%s\n' "$rigKeeper" | LC_ALL=C grep -c -e '^## board digest' -e '^## recheck dates due' -e '^## board dependencies' || : )" 0
rigDue="$( printf '%s\n' "$rigCoord" | LC_ALL=C awk '/^## recheck dates due/ { on = 1 ; next ; } /^## / { on = 0 ; } on && NF' )"
rigAssert "the recheck-date that has arrived is listed with its date, and the one ahead is not" "$( printf '%s\n' "$rigDue" | LC_ALL=C grep -c -x -F -e '- pending/task-20261019T0108Z-rig-due.md recheck-date 2020-01-01 00:00 +0000 last-round-at -' ):$( printf '%s\n' "$rigDue" | LC_ALL=C grep -c -F 'rig-ext-future' || : )" "1:0"
rigAssert "the items of the active states are in the digest" "$( printf '%s\n' "$rigCoord" | LC_ALL=C grep -c -x -e '## running/task-20261019T0106Z-rig-member.md' -e '## pending/task-20261019T0105Z-rig-contact.md' -e '## blocked/approval-20261019T0104Z-rig-ext-future.md' )" 3
rm -f "$rigWs/.local/agents/board-dependencies.last"
printf '## board dependencies (recomputed 2026-10-20T10:00:00Z)\n\ncycles: none\n' > "$rigWs/.local/agents/board-dependencies.last"
rigAssert "the dependencies section is the report the tooling kept" "$( rigScan magic-coordinator | LC_ALL=C grep -c -x -F -e '## board dependencies (recomputed 2026-10-20T10:00:00Z)' )" 1

echo "-- 6. the open asks addressed to magic-coordinator --"
rigAsk(){ ## arguments... -- one ask operation of the tool in the rig (stdin passes through), its stdout
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" bash "$rigTool" "$@" 2> /dev/null )
}
mkdir -p "$rigTmp/skills/magic-rig" && printf 'rig\n' > "$rigTmp/skills/magic-rig/magic-rig.basic.md" && printf 'rig\n' > "$rigTmp/skills/magic-rig/magic-rig.armed.md"
rigDeath="$( printf 'keeper-rig died\n' | rigAsk --intern-op-pending-reply-open keeper-rig --to magic-coordinator --kind death --address-to magic-coordinator | head -1 )"
rigReadback="$( printf 'my reading\n' | rigAsk --intern-op-pending-reply-open magic-rig --to magic-coordinator --kind readback --address-to magic-coordinator | head -1 )"
rigClosed="$( printf 'a question\n' | rigAsk --intern-op-pending-reply-open keeper-rig --to magic-coordinator --kind question --address-to magic-coordinator | head -1 )"
[ -n "$rigDeath" ] && [ -n "$rigReadback" ] && [ -n "$rigClosed" ] || rigRefuse "the open op gave no record id"
rigAsk --intern-op-pending-reply-close "$rigClosed" --if-open --status reply-received --verdict fine > /dev/null
rigAsks="$( rigScan magic-coordinator | LC_ALL=C awk '/^## open asks addressed to magic-coordinator$/ { on = 1 ; next ; } /^## / { on = 0 ; } on && NF' )"
rigAssert "an open death ask of keeper-rig is listed" "$( printf '%s\n' "$rigAsks" | LC_ALL=C grep -c -F -e "- $rigDeath.md owner keeper-rig session - item - | " || : )" 1
rigAssert "an open readback of another member is listed" "$( printf '%s\n' "$rigAsks" | LC_ALL=C grep -c -F -e "- $rigReadback.md owner magic-rig session - item - | " || : )" 1
rigAssert "a closed one is not listed" "$( printf '%s\n' "$rigAsks" | LC_ALL=C grep -c -F -e "$rigClosed" || : )" 0

echo "-- 7 to 9. the order, the inbox in one line per item, the opening --"
rigOrder="$( rigScan magic-coordinator )"
rigAssert "the section of the human-owner's messages stands before the inbox section" "$( printf '%s\n' "$rigOrder" | LC_ALL=C awk '/^## Slack: tagged to / { slack = NR ; } /^## Inbox: items not yet processed$/ { inbox = NR ; } END { print ( slack > 0 && inbox > slack ) ? "before" : "not-before" ; }' )" before
rigAssert "the board's active-state section stands before the inbox section" "$( printf '%s\n' "$rigOrder" | LC_ALL=C awk '/^## board digest$/ { board = NR ; } /^## Inbox: items not yet processed$/ { inbox = NR ; } END { print ( board > 0 && inbox > board ) ? "before" : "not-before" ; }' )" before
rigAssert "an inbox item of 200 body lines takes one line carrying its file name, sender, date and first body line" "$( printf '%s\n' "$rigOrder" | LC_ALL=C grep -F 'inquiry-20261019T0110Z-rig-long.md' )" '- inbox/inquiry-20261019T0110Z-rig-long.md | from keeper-rig | 2026-10-19 01:10 +0000 | # rig long item first line'
rigAssert "none of the other 199 body lines of that item is in the scan" "$( printf '%s\n' "$rigOrder" | LC_ALL=C grep -c 'rig-long-line-' || : )" 0
rigAssert "the first line after the inbox heading says how a body is read" "$( printf '%s\n' "$rigOrder" | LC_ALL=C awk '/^## Inbox: items not yet processed$/ { on = 1 ; next ; } on && NF { print ( index( $0, "--get-inbox-item" ) > 0 ) ? "says" : "silent" ; exit ; }' )" says
rigAssert "in the coordinator's scan the handbacks-ready heading stands before the board digest heading" "$( printf '%s\n' "$rigOrder" | LC_ALL=C awk '/^## Handbacks ready for the duty$/ { ready = NR ; } /^## board digest$/ { board = NR ; } END { print ( ready > 0 && board > ready ) ? "before" : "not-before" ; }' )" before
rigAssert "the sections stand in the order of the duty: Slack, handbacks ready, review queue, board digest, rechecks, dependencies, epic decisions, open steps, external owners, permission asks, open asks, inbox" "$( printf '%s\n' "$rigOrder" | LC_ALL=C awk 'BEGIN { want = split( "^## Slack: tagged to |^## Handbacks ready for the duty$|^## review items addressed to advance.routine$|^## board digest$|^## recheck dates due$|^## board dependencies|^## Decisions of the active epics$|^## Open steps of the active epics$|^## External owners|^## permission asks addressed to permission-escalation.routine|^## open asks addressed to magic-coordinator$|^## Inbox: items not yet processed$", head, "|" ) ; } { for ( rigAt = 1 ; rigAt <= want ; rigAt++ ) { if ( ! seen[rigAt] && $0 ~ head[rigAt] ) { seen[rigAt] = NR ; } } } END { for ( rigAt = 1 ; rigAt <= want ; rigAt++ ) { if ( ! seen[rigAt] || ( rigAt > 1 && seen[rigAt] < seen[rigAt - 1] ) ) { print "out-of-order-at:" head[rigAt] ; exit ; } } print "in-order" ; }' )" in-order
rigAssert "the open-steps heading stands directly after the decisions and before the due items" "$( printf '%s\n' "$rigOrder" | LC_ALL=C awk '/^## / { if ( prior == "## Decisions of the active epics" ) { afterDecisions = $0 ; } if ( prior == "## Open steps of the active epics" ) { afterSteps = $0 ; } prior = $0 ; } END { print ( afterDecisions == "## Open steps of the active epics" && afterSteps ~ /^## External owners/ ) ? "directly" : "not-directly:" afterDecisions ; }' )" directly
rigAssert "the standing state-and-lock note stays whole and stands ahead of the Slack section, not as an inbox line" "$( printf '%s\n' "$rigOrder" | LC_ALL=C awk '/^## inbox\/note-20261020T000000Z-work-duty-state-and-lock.md$/ { lock = NR ; } /^## Slack: tagged to / { slack = NR ; } index( $0, "- inbox/note-20261020T000000Z-work-duty-state-and-lock.md" ) == 1 { line++ ; } END { print ( lock > 0 && slack > lock && line == 0 ) ? "whole-first" : "not-first" ; }' )" whole-first
rigAssert "the scan opens with its title line" "$( printf '%s\n' "$rigOrder" | LC_ALL=C awk 'NR == 1 { sub( /, taken .*$/, "" ) ; print ; exit ; }' )" '# Work duty input scan: magic-coordinator'
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\nMDAT_SCHEDULE_HOLDING=on\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigHold="$( rigScan magic-coordinator )"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "with holding set the HOLDING line is the third line, ahead of every section" "$( printf '%s\n' "$rigHold" | LC_ALL=C awk 'NR == 3 && /^\*\*HOLDING:\*\* the schedule holds new work\./ { line = 1 ; } /^## / && !firstHead { firstHead = NR ; } END { print ( line && firstHead > 3 ) ? "opens" : "does-not-open" ; }' )" opens

echo "-- 10. the control: another member's scan is unchanged --"
rigKeeperScan="$( rigScan keeper-rig | LC_ALL=C sed -e '1s/, taken .*$//' -e "s#$rigData#DATA#g" -e "s#$rigWs#WS#g" )"
rigAssert "a keeper's inbox item stays whole: its 198 body lines are in the scan" "$( printf '%s\n' "$rigKeeperScan" | LC_ALL=C grep -c 'rig-long-line-' || : )" 198
## THE GOLDEN SUM, recomputed (was 375398742:5057): a member's scan puts what is acted on first -- handbacks ready, inquiries, what is addressed to the member, its board
## items, notes, the Decisions of the epics -- under a Slack heading that says what it now holds (`addressed to <member>`), its board entries are lean, and a blank line
## stands between the three groups. Each of those is a held behaviour of AgentsScanFitCheck; the sum pins the whole text once more.
## The inbox instruction line in it is the one of the inquiry rule (AgentsInboxInstructionLineCheck), which is 203 bytes longer than the line the lean order was first summed with.
rigAssert "a keeper's scan is the member's order (handbacks ready, inquiries, Slack, board items, notes, epic decisions), with learning off (cksum, title time and rig paths set aside)" "$( printf '%s\n' "$rigKeeperScan" | cksum | LC_ALL=C awk '{ print $1 ":" $2 ; }' )" 4119280887:5337

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WORK DUTY COORDINATOR SCAN CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WORK_DUTY_COORDINATOR_SCAN: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
