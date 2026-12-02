#!/usr/bin/env bash
## Behavioural check on what the scans put in front of a member at the start of every cycle: the whole scan is given to the member, so each section is
## relevant to its routine, each entry is enough to act on, and nothing unneeded rides along. Held, run and not read, in a rig of this check's own
## (the coordinator's work-duty scan, a member's, the process-inbox scan, and the render of the sweep's incoming messages):
##   A. the table of sessions shows every live session and each one a board item in running, review, blocked or parked names, newest first; ended ones nothing names are one counted line
##   B. the table of replies shows the open asks only, each with its asker, addressee, item and the first 200 bytes of its question, and one counted line for the settled
##   C. a member's notes are one line each, newest first, a note written or changed since its previous scan (the kept view of the scan) whole once, the section ending on the call that reads one
##   D. a member's Slack section is what is addressed to it, whole, and two counts of what the team channel held besides; the coordinator's section is as it was
##   E. the coordinator's board digest has no dispatch records, no held, tokens-total or handler lines, a parked item whose recheck-date is days ahead as one line, a blocked one whole
##   F. a member's board entries carry status (cut at 300), condition, approved-by, recheck-date, references and the newest three Decisions lines, and no run records or run lines
##   G. the coordinator's scan has the run state of each running item, the first 300 bytes of the handback of a review row, the newest three Decisions lines of a digest entry,
##      and the item and question of an open ask addressed to it
##   H. the process-inbox scan has the count of the member's open board items and the call that lists them in place of the items, and the notes as lines
##   I. a member's scan puts what is acted on first: handbacks ready, inquiries, what is addressed to it, board items, notes, then the Decisions of the epics
##   J. the render of the sweep's incoming messages keeps to a byte bound a pass: the oldest messages that fit, whole, and a last line that says how many remain
##   K. a blocked or parked entry whose blocked-on names a run carries one line with the state of that run: live, or ended with its status, exit and review word
## Offline: a Slack-shaped fake curl first on PATH; every tree is this rig's own.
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
. "$rigTest/check-fixtures/rig-processes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsScanFitCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigLivePids=""
trap 'rigProcSignalWithChildren TERM $rigLivePids ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/schedule/duty"
for rigMember in magic-coordinator keeper-rig magic-rig ; do
	mkdir -p "$rigTmp/skills/$rigMember"
	printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md" ; printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.armed.md"
done
mkdir -p "$rigTmp/skills/human-owner" && printf -- '---\nstatus: reference-only\n---\n# human-owner\n' > "$rigTmp/skills/human-owner/SKILL.md" && printf 'rig\n' > "$rigTmp/skills/human-owner/human-owner.basic.md"
cp "$rigTest/check-fixtures/work-duty.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigWs/.local/.agents/magic-team.agent.env"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills" rigOwnerOrigin="$rigOrigin"
rigOwnerInboxReady keeper-rig || rigRefuse "the inbox of keeper-rig could not be made ready"
rigOwnerInboxReady magic-coordinator || rigRefuse "the inbox of magic-coordinator could not be made ready"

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
rigLong(){ ## character, count -- that many of it
	LC_ALL=C awk -v rigChar="$1" -v rigCount="$2" 'BEGIN { for ( rigAt = 1 ; rigAt <= rigCount ; rigAt++ ) { printf "%s", rigChar ; } }'
}
rigCount(){ ## file, fixed text -- how many lines hold it
	LC_ALL=C grep -c -F -- "$2" "$1" || :
}
rigAt(){ ## file, line head (a fixed start of a line) -- the number of the first line that starts so, 0 where none
	LC_ALL=C awk -v rigHead="$2" 'index( $0, rigHead ) == 1 { print NR ; found = 1 ; exit ; } END { if ( ! found ) { print 0 ; } }' "$1"
}
rigSection(){ ## file, heading line -- the lines of that section, up to the next `## ` heading
	LC_ALL=C awk -v rigHeading="$2" '$0 == rigHeading { on = 1 ; next ; } /^## / { on = 0 ; } on' "$1"
}
## A section that holds items as blocks has `## ` headings inside it: it ends at the next heading of a section of the scan.
rigSpan(){ ## file, heading line -- the lines of that section, up to the next heading that is no item's
	LC_ALL=C awk -v rigHeading="$2" '$0 == rigHeading { on = 1 ; next ; } /^## (Active Inbox|Current Inbox|Other Inbox|Board Items|Handbacks|Inquiries standing|Slack|Decisions of|review items|board digest)/ { on = 0 ; } on' "$1"
}

## The records of the runs and the board of this rig.
rigRecord(){ ## session the record names, its own spawn id, the member that owns it, extra header lines
	mkdir -p "$rigWs/.local/agents/spawned/$2" || rigRefuse "could not make the record folder of $2"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: %s\nhost: %s\nowner: %s\n%s---\n\n# rig record\n' "$1" "$2" "$1" "$rigHost" "$3" "${4:-}" > "$rigWs/.local/agents/spawned/$2/$2.spawn.md"
}
rigLiveRun(){ ## session the record names, the run's own spawn id, the member that runs there, its started-at
	local livePid liveBegan
	bash -c 'sleep 240 ; :' rig-live-run --session-id "$2" > /dev/null 2>&1 < /dev/null &
	livePid=$!
	rigLivePids="$rigLivePids $livePid"
	rigProcNote "$livePid"
	disown "$livePid" 2> /dev/null || :
	liveBegan="$( PATH="$rigProcPath" ps -o lstart= -p "$livePid" 2> /dev/null | PATH="$rigProcPath" LC_ALL=C awk 'NF { $1 = $1 ; gsub( / /, "_" ) ; print ; exit ; }' )"
	[ -n "$liveBegan" ] || rigRefuse "the live run stand-in did not start, so nothing below would be measured"
	rigRecord "$1" "$2" "$3" "status: spawn-started
started-at: $4
run-process: $livePid $liveBegan
"
}
rigItem(){ ## state, item name, header lines (each ending in a newline), body
	printf -- '---\n%s---\n\n%s\n' "$3" "$4" | rigOwnerBoardPut "$1" "$2.md" || rigRefuse "the board item $1/$2 could not be written"
}
rigDecided(){ ## title, the Decisions lines
	printf '# %s\n\n## Decisions\n\n%s' "$1" "$2"
}
rigLiveRun rig-live-sess rig-live-spawn keeper-rig '2026-11-30 10:00 +0200'
rigLiveRun rig-live-free rig-live-free keeper-rig '2026-11-29 10:00 +0200'
rigRecord rig-ended-named rig-ended-named keeper-rig "status: spawn-succeeded
exit-code: 0
started-at: 2026-11-01 10:00 +0200
"
rigRecord rig-disp-sess rig-disp-sess keeper-rig "status: spawn-failed
exit-code: 1
started-at: 2026-11-15 10:00 +0200
"
for rigOld in 1 2 3 ; do
	rigRecord "rig-ended-old$rigOld" "rig-ended-old$rigOld" magic-developer "status: spawn-succeeded
exit-code: 0
started-at: 2026-10-0$rigOld 10:00 +0200
"
done
rigY="$( rigLong y 400 )"
rigDecisions="- 2026-11-20T01:00Z keeper-rig answer: DEC-OLDEST text
- 2026-11-20T02:00Z keeper-rig answer: DEC-TWO text
- 2026-11-20T03:00Z keeper-rig verdict: DEC-THREE-VERDICT $rigY
- 2026-11-20T04:00Z keeper-rig answer: DEC-NEWEST text
"
rigItem running task-20261120T0100Z-rig-run "type: task
owner: keeper-rig
session-id: rig-live-sess
spawn-id: rig-live-spawn
" "$( rigDecided 'Rig run item' "$rigDecisions" )"
rigItem running dispatch-20261120T0200Z-rig-disp "type: dispatch
owner: keeper-rig
status: dispatch-started
session-id: rig-disp-sess
spawn-id: rig-disp-sess
" '# Rig dispatch record'
rigItem review task-20261121T0100Z-rig-rev-adv "type: task
owner: keeper-rig
review-by: advance.routine
session-id: rig-ended-named
spawn-id: rig-ended-named
" "$( rigDecided 'Rig review item' "- 2026-11-21T01:00Z keeper-rig handback: HAND-ADV $( rigLong h 400 )
" )"
rigItem review task-20261121T0200Z-rig-rev-duty "type: task
owner: magic-coordinator
review-by: keeper-rig.work-duty.routine
" "$( rigDecided 'Rig duty review item' "- 2026-11-21T02:00Z magic-coordinator handback: HAND-DUTY $( rigLong d 400 )
" )"
rigEpicName=epic-blueprint-20261118T0000Z-rig-fit
rigItem pending task-20261122T0100Z-rig-keeper "type: task
owner: keeper-rig
status: $( rigLong s 400 )
condition: rig-condition-text
approved-by: human-owner
recheck-date: 2099-01-01 00:00 +0000
references: $rigEpicName rig-ref-two
" "$( rigDecided 'Rig keeper item' "$rigDecisions" )"
rigItem parked task-20261123T0100Z-rig-parkfar "type: task
owner: magic-developer
recheck-date: 2099-01-01 00:00 +0000
" '# Rig parked far'
rigItem parked task-20261123T0200Z-rig-parknear "type: task
owner: magic-developer
recheck-date: 2020-01-01 00:00 +0000
" '# Rig parked near'
rigItem blocked task-20261123T0300Z-rig-blocked "type: task
owner: magic-developer
recheck-date: 2099-01-01 00:00 +0000
" '# Rig blocked item'
printf -- '---\ndocument-contract: vault-item.epic-blueprint\ntype: epic-blueprint\nfrom: magic-coordinator\ndate: 2026-11-18 00:00 +0200\n---\n# The rig fit epic\n\nSource: `rig.sketch.md`.\n\nBuilders: magic-developer.\n\n## Decisions\n\n- One rule holds.\n\n---\n\n## S1 - The rig feature\n\nOwner: magic-developer. State: open.\n\n1. One outcome. Owner: magic-developer.\n\n## Done\n\n' | rigOwnerVaultPut "$rigEpicName.md" || rigRefuse "the vault epic could not be written"

## The inbox of the member: three notes (two of them written before the scan its kept view stands for, one after) and an inquiry.
rigNote(){ ## file name, first body line, tail marker
	printf -- '---\ntype: note\nfrom: keeper-src\ndate: 2026-10-19 01:00 +0000\n---\n\n%s\nbody two %s\nbody three %s\n' "$2" "$3" "$3" | rigOwnerInboxPut keeper-rig "$1" || rigRefuse "the note $1 could not be written"
}
rigNote note-20261019T0100Z-rig-old1.md 'OLD1 FIRST LINE' OLD1-TAIL
rigNote note-20261019T0200Z-rig-old2.md 'OLD2 FIRST LINE' OLD2-TAIL
touch -t 202610010000 "$rigData/inboxes/keeper-rig/incoming/note-20261019T0100Z-rig-old1.md"
touch -t 202610020000 "$rigData/inboxes/keeper-rig/incoming/note-20261019T0200Z-rig-old2.md"
rigKept="$rigWs/.local/agents/sessions/rig-session/scan-view.work-duty.keeper-rig"
mkdir -p "$rigWs/.local/agents/sessions/rig-session" "$rigWs/.local/agents/sessions/rig-session-c"
printf 'the view the session was last given\n' > "$rigKept"
touch -t 202610150000 "$rigKept"
rigNote note-20261120T0300Z-rig-new.md 'NEW FIRST LINE' NEW-TAIL
printf -- '---\ntype: inquiry\nfrom: magic-coordinator\ndate: 2026-11-20 03:00 +0000\n---\n\nINQUIRY-FIRST-LINE\nINQUIRY-TAIL\n' | rigOwnerInboxPut keeper-rig inquiry-20261120T0310Z-rig-inq.md || rigRefuse "the inquiry could not be written"

## Slack: a plain team-channel message, one naming another member, one tagging the member.
rigNow="$( date +%s )"
printf 'collect:keeper-rig:slack:magic-team\t%s.000000\ncollect:keeper-rig:tagged:keeper-rig\t%s.000000\n' "$(( rigNow - 100 ))" "$(( rigNow - 100 ))" > "$rigWs/.local/agents/sessions/rig-session/session.chat.pointers"
printf 'collect:magic-coordinator:slack:magic-team\t%s.000000\ncollect:magic-coordinator:tagged:magic-coordinator\t%s.000000\n' "$(( rigNow - 100 ))" "$(( rigNow - 100 ))" > "$rigWs/.local/agents/sessions/rig-session-c/session.chat.pointers"
printf '{"ok":true,"messages":[{"ts":"%s.000001","user":"URIGOTHER","text":"D-PLAIN nobody named"},{"ts":"%s.000001","user":"URIGOTHER","text":"D-OTHERS <@UOTHERMEMBER> look"},{"ts":"%s.000001","user":"URIGOTHER","text":"D-TAGGED @keeper-rig look"}],"has_more":false}\n' "$(( rigNow - 50 ))" "$(( rigNow - 45 ))" "$(( rigNow - 40 ))" > "$rigTmp/history.CRIG00001.json"
: > "$rigTmp/api.log"

rigScan(){ ## result name, the scan's op words...
	local scanName="$1"
	shift
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigTmp" MDAT_WAIT_REMIND=off MDAT_WAIT_POLL_SECONDS=1 python3 -I -B "$rigTest/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigTool" "$@" ) > "$rigTmp/$scanName.out" 2> "$rigTmp/$scanName.err" < /dev/null || :
}
rigAsk(){ ## arguments... -- one ask operation of the tool in the rig (stdin passes through), its stdout
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" bash "$rigTool" "$@" 2> /dev/null )
}
rigQ="$( rigLong Q 300 )"
rigAskOne="$( printf '%s\n' "$rigQ" | rigAsk --intern-op-pending-reply-open keeper-rig --to magic-coordinator --kind question --address-to magic-coordinator --item task-20261120T0100Z-rig-run | head -1 )"
rigAskTwo="$( printf 'a readback\n' | rigAsk --intern-op-pending-reply-open magic-rig --to magic-coordinator --kind readback --address-to magic-coordinator | head -1 )"
rigAskDone="$( printf 'a settled question\n' | rigAsk --intern-op-pending-reply-open keeper-rig --to magic-coordinator --kind question --address-to magic-coordinator | head -1 )"
[ -n "$rigAskOne" ] && [ -n "$rigAskTwo" ] && [ -n "$rigAskDone" ] || rigRefuse "the open op gave no record id"
rigAsk --intern-op-pending-reply-close "$rigAskDone" --if-open --status reply-received --verdict fine > /dev/null
: > "$rigWs/.local/agents/schedule/duty/magic-coordinator"
touch -t 202610150000 "$rigWs/.local/agents/schedule/duty/magic-coordinator"

rigScan coord --intern-op-work-duty-input-scan magic-coordinator --session-id rig-session-c
rigScan keep1 --intern-op-work-duty-input-scan keeper-rig --session-id rig-session
touch "$rigKept"
rigScan keep2 --intern-op-work-duty-input-scan keeper-rig --session-id rig-session
rigScan inbox --intern-op-member-work-session-input-scan keeper-rig
rigCoord="$rigTmp/coord.out" rigKeep="$rigTmp/keep1.out" rigKeepTwo="$rigTmp/keep2.out" rigInbox="$rigTmp/inbox.out"
[ -s "$rigCoord" ] && [ -s "$rigKeep" ] && [ -s "$rigInbox" ] || rigRefuse "a scan printed nothing: $( head -c 300 "$rigTmp/coord.err" )"

## The runs and items of section K are written after the scans above and read by a scan of their own, so no other section reads them.
rigRecord rig-ended-blk rig-ended-blk keeper-rig "status: spawn-succeeded
exit-code: 0
started-at: 2026-10-05 10:00 +0200
spawns: dispatch-20261125T0100Z-rig-blk
"
rigRecord rig-ended-rej rig-ended-rej keeper-rig "status: spawn-succeeded
exit-code: 0
started-at: 2026-10-06 10:00 +0200
spawns: dispatch-20261125T0200Z-rig-rej
"
rigItem processed dispatch-20261125T0100Z-rig-blk "type: dispatch
owner: magic-developer
spawn-id: rig-ended-blk
" '# Rig accepted dispatch'
rigItem pending dispatch-20261125T0200Z-rig-rej "type: dispatch
owner: magic-developer
spawn-id: rig-ended-rej
" '# Rig rejected dispatch'
rigItem blocked task-20261125T0300Z-rig-wait-ended "type: task
owner: magic-developer
blocked-on: rig-ended-blk
recheck-date: 2099-01-01 00:00 +0000
" '# Rig waits on an accepted run'
rigItem blocked task-20261125T0400Z-rig-wait-live "type: task
owner: magic-developer
blocked-on: rig-live-sess
recheck-date: 2099-01-01 00:00 +0000
" '# Rig waits on a live run'
rigItem blocked task-20261125T0500Z-rig-wait-none "type: task
owner: magic-developer
blocked-on: rig-no-such-run
recheck-date: 2099-01-01 00:00 +0000
" '# Rig waits on no run'
rigItem parked task-20261125T0600Z-rig-wait-parked "type: task
owner: magic-developer
blocked-on: rig-ended-rej
recheck-date: 2020-01-01 00:00 +0000
" '# Rig parked on a rejected run'
## The table of sessions is kept for a pass, with a stamp of its own: both go, so the scan reads the records above.
rm -f "$rigWs/.local/agents/spawned-sessions.render."* "$rigWs/.local/agents/spawned-sessions.records.stamp"
rigScan coordWait --intern-op-work-duty-input-scan magic-coordinator --session-id rig-session-c
rigWait="$rigTmp/coordWait.out"
[ -s "$rigWait" ] || rigRefuse "the scan of section K printed nothing: $( head -c 300 "$rigTmp/coordWait.err" )"

echo "-- A. the table of sessions --"
rigSessions="$( rigSection "$rigCoord" '## spawned sessions' )"
rigRows="$( printf '%s\n' "$rigSessions" | LC_ALL=C awk 'NF == 13 && $1 != "columns:" { printf "%s ", $1 ; }' )"
rigAssert "every live session, then each a running or review item names, newest first, and no other" "$rigRows" "rig-live-sess rig-live-free rig-disp-sess rig-ended-named "
rigAssert "one line says how many ended sessions no item names were left out" "$( printf '%s\n' "$rigSessions" | LC_ALL=C grep -c -x -F '... and 3 ended sessions not shown: no board item in running, review, blocked or parked names them' || : )" 1

echo "-- B. the table of replies --"
rigReplies="$( rigSection "$rigCoord" '## pending replies' )"
rigAssert "the open asks are listed with asker, addressee and item, and the settled one is not" "$( printf '%s\n' "$rigReplies" | LC_ALL=C grep -c -e "^- $rigAskOne.md asker keeper-rig to magic-coordinator item task-20261120T0100Z-rig-run " -e "^- $rigAskTwo.md asker magic-rig to magic-coordinator item - " || : ):$( printf '%s\n' "$rigReplies" | LC_ALL=C grep -c -F "$rigAskDone" || : )" "2:0"
rigAssert "an open ask carries the first 200 bytes of its question, no more" "$( printf '%s\n' "$rigReplies" | LC_ALL=C grep -F "$rigAskOne.md" | LC_ALL=C awk -F' [|] ' '{ print length( $2 ) ; }' )" 200
rigAssert "one line says how many settled asks were left out" "$( printf '%s\n' "$rigReplies" | LC_ALL=C grep -c -x -F '... and 1 settled asks (reply-received, withdrawn) not shown: only the open ones are listed' || : )" 1

echo "-- E. the board digest --"
rigAssert "no dispatch record has an entry in the digest" "$( rigCount "$rigCoord" '## running/dispatch-' )" 0
rigAssert "a parked item whose recheck-date is days ahead is one line, and has no entry" "$( rigCount "$rigCoord" '- parked/task-20261123T0100Z-rig-parkfar.md | Rig parked far | recheck-date 2099-01-01 00:00 +0000' ):$( rigCount "$rigCoord" '## parked/task-20261123T0100Z-rig-parkfar.md' )" "1:0"
rigAssert "a parked item whose recheck-date has passed, and a blocked one, keep their entry" "$( rigCount "$rigCoord" '## parked/task-20261123T0200Z-rig-parknear.md' ):$( rigCount "$rigCoord" '## blocked/task-20261123T0300Z-rig-blocked.md' )" "1:1"
rigAssert "no entry has a held, tokens-total or handler-routine (resolved) line" "$( LC_ALL=C grep -c -e '^held (by ' -e '^tokens-total: ' -e '^handler-routine (resolved): ' "$rigCoord" || : )" 0

echo "-- G. what a completion needs --"
rigRunState="$( rigSection "$rigCoord" '## running items: run state' )"
rigAssert "the running item has a run-state line: its live session, and its verdict cut at 300 bytes" "$( printf '%s\n' "$rigRunState" | LC_ALL=C grep -F -- '- running/task-20261120T0100Z-rig-run.md | task keeper-rig | session rig-live-sess live (' | LC_ALL=C awk -F' [|] ' '{ print length( $4 ) ; }' )" 300
rigAssert "the dispatch record's run state says how its session ended" "$( printf '%s\n' "$rigRunState" | LC_ALL=C grep -c -F -- '- running/dispatch-20261120T0200Z-rig-disp.md | dispatch keeper-rig | session rig-disp-sess ended (failed: spawn-failed, exit 1)' || : )" 1
rigAssert "the review row addressed to the advance routine has the first 300 bytes of its handback line" "$( rigSection "$rigCoord" '## review items addressed to advance.routine' | LC_ALL=C grep -F -- '- task-20261121T0100Z-rig-rev-adv [review-by: advance.routine] | ' | LC_ALL=C awk -F' [|] ' '{ print length( $2 ) ; }' )" 300
rigAssert "the digest entry has the newest three Decisions lines of its item, and not the oldest" "$( rigCount "$rigCoord" 'DEC-NEWEST' ):$( rigCount "$rigCoord" 'DEC-TWO' ):$( rigCount "$rigCoord" 'DEC-OLDEST' )" "2:2:0"
rigAsks="$( rigSection "$rigCoord" '## open asks addressed to magic-coordinator' )"
rigAssert "an open ask addressed to the coordinator has its asker, its item and its question's first 200 bytes" "$( printf '%s\n' "$rigAsks" | LC_ALL=C grep -F -- "- $rigAskOne.md owner keeper-rig session - item task-20261120T0100Z-rig-run | " | LC_ALL=C awk -F' [|] ' '{ print length( $2 ) ; }' )" 200
rigAssert "one without an item says so" "$( printf '%s\n' "$rigAsks" | LC_ALL=C grep -c -F -- "- $rigAskTwo.md owner magic-rig session - item - | a readback" || : )" 1
rigAssert "the coordinator's Slack section is the team channel as before: the plain message is in it" "$( rigCount "$rigCoord" 'D-PLAIN' ):$( rigCount "$rigCoord" '## Slack: tagged to magic-coordinator, and the team channel over ' )" "1:1"

echo "-- K. the run a blocked or parked item waits on --"
rigWaitSessions="$( rigSection "$rigWait" '## spawned sessions' )"
rigWaitEnded="$( rigSection "$rigWait" '## blocked/task-20261125T0300Z-rig-wait-ended.md' )"
rigWaitLive="$( rigSection "$rigWait" '## blocked/task-20261125T0400Z-rig-wait-live.md' )"
rigWaitNone="$( rigSection "$rigWait" '## blocked/task-20261125T0500Z-rig-wait-none.md' )"
rigWaitParked="$( rigSection "$rigWait" '## parked/task-20261125T0600Z-rig-wait-parked.md' )"
rigAssert "a blocked entry waiting on an ended run whose dispatch item was accepted says how it ended and that it was accepted" "$( printf '%s\n' "$rigWaitEnded" | LC_ALL=C grep -c -x -F 'blocked-on run state: rig-ended-blk ended (finished: spawn-succeeded, exit 0), review accepted' || : )" 1
rigAssert "a blocked entry waiting on a live run says it is live" "$( printf '%s\n' "$rigWaitLive" | LC_ALL=C grep -c -F 'blocked-on run state: rig-live-sess live (' || : )" 1
rigAssert "control: a blocked entry naming no run has its entry and no run-state line" "$( rigCount "$rigWait" '## blocked/task-20261125T0500Z-rig-wait-none.md' ):$( printf '%s\n' "$rigWaitNone" | LC_ALL=C grep -c -F 'blocked-on run state:' || : )" "1:0"
rigAssert "a parked entry waiting on an ended run whose dispatch item is pending says only that its item is pending" "$( printf '%s\n' "$rigWaitParked" | LC_ALL=C grep -c -x -F 'blocked-on run state: rig-ended-rej ended (finished: spawn-succeeded, exit 0), review none (item in pending)' || : )" 1
rigAssert "the sessions a blocked or parked item names are rows of the table, and the left-out count does not hold them" "$( printf '%s\n' "$rigWaitSessions" | LC_ALL=C awk 'NF == 13 && ( $1 == "rig-ended-blk" || $1 == "rig-ended-rej" ) { found++ ; } END { print found + 0 ; }' ):$( printf '%s\n' "$rigWaitSessions" | LC_ALL=C grep -c -x -F '... and 3 ended sessions not shown: no board item in running, review, blocked or parked names them' || : )" "2:1"

echo "-- D. a member's Slack section --"
rigAssert "the heading says what the section holds" "$( rigCount "$rigKeep" '## Slack: addressed to keeper-rig (tagged, mentioned or a direct message), the team channel counted' )" 1
rigAssert "the message that tags the member is in it, whole, and the two that do not are not" "$( rigCount "$rigKeep" 'D-TAGGED' ):$( rigCount "$rigKeep" 'D-PLAIN' ):$( rigCount "$rigKeep" 'D-OTHERS' )" "1:0:0"
rigAssert "one line counts what the team channel named nobody in, and says where it is read" "$( rigCount "$rigKeep" '# team-channel rows left out: 1 -- they name nobody; read the channel with --slack-read magic-team' )" 1
rigAssert "one line counts what was for the member's knowledge, and says where it is read" "$( rigCount "$rigKeep" '# for-your-knowledge rows left out: 1 -- they name other members; read the channel with --slack-read magic-team' )" 1

echo "-- C. a member's notes --"
rigNotes="$( rigSpan "$rigKeep" '## Current Inbox Notes' )"
rigNotesFile="$rigTmp/notes.section"
printf '%s\n' "$rigNotes" > "$rigNotesFile"
rigAssert "a note from before the previous scan is one line: file name, sender, date and first body line" "$( rigCount "$rigNotesFile" '- inbox/note-20261019T0100Z-rig-old1.md | from keeper-src | 2026-10-19 01:00 +0000 | OLD1 FIRST LINE' )" 1
rigAssert "none of its other body lines is in the scan" "$( rigCount "$rigKeep" 'OLD1-TAIL' ):$( rigCount "$rigKeep" 'OLD2-TAIL' )" "0:0"
rigAssert "a note written since the previous scan is whole" "$( rigCount "$rigNotesFile" '## inbox/note-20261120T0300Z-rig-new.md' ):$( rigCount "$rigKeep" 'NEW-TAIL' )" "1:2"
rigAssert "the newest is first: the whole note, then the lines, the newer of them first" "$( rigNewAt="$( rigAt "$rigNotesFile" '## inbox/note-20261120T0300Z-rig-new.md' )" rigTwoAt="$( rigAt "$rigNotesFile" '- inbox/note-20261019T0200Z-rig-old2.md' )" rigOneAt="$( rigAt "$rigNotesFile" '- inbox/note-20261019T0100Z-rig-old1.md' )" ; [ "$rigNewAt" -gt 0 ] && [ "$rigNewAt" -lt "$rigTwoAt" ] && [ "$rigTwoAt" -lt "$rigOneAt" ] && printf newest-first || printf "not:$rigNewAt,$rigTwoAt,$rigOneAt" )" newest-first
rigAssert "the section's last line names the call that reads a note" "$( LC_ALL=C awk 'NF { last = $0 ; } END { print ( index( last, "--get-inbox-item <file name>" ) > 0 ) ? "names-it" : "silent:" last ; }' "$rigNotesFile" )" names-it
rigNotesTwo="$( rigSpan "$rigKeepTwo" '## Current Inbox Notes' )"
rigAssert "a scan after the view was kept again: the same note is a line, and is whole no more" "$( printf '%s\n' "$rigNotesTwo" | LC_ALL=C grep -c -F -- '- inbox/note-20261120T0300Z-rig-new.md | from keeper-src | 2026-10-19 01:00 +0000 | NEW FIRST LINE' || : ):$( rigCount "$rigKeepTwo" 'NEW-TAIL' )" "1:0"
rigAssert "the inquiry stays whole" "$( rigCount "$rigKeep" 'INQUIRY-TAIL' )" 1

echo "-- F. a member's board entries --"
rigBoard="$( rigSpan "$rigKeep" '## Board Items' )"
rigBoardFile="$rigTmp/board.section"
printf '%s\n' "$rigBoard" > "$rigBoardFile"
rigAssert "no run record of the member has an entry, and no entry has a held or tokens-total line" "$( rigCount "$rigBoardFile" '## running/dispatch-' ):$( LC_ALL=C grep -c -e '^held (by ' -e '^tokens-total: ' "$rigBoardFile" || : )" "0:0"
rigAssert "the entry has its status cut at 300 bytes, and says how long it was" "$( LC_ALL=C grep -c -F "status: $( rigLong s 300 ) [cut: 400 characters" "$rigBoardFile" || : )" 1
rigAssert "the entry has its condition, approved-by, recheck-date and references" "$( rigCount "$rigBoardFile" 'condition: rig-condition-text' ):$( rigCount "$rigBoardFile" 'approved-by: human-owner' ):$( rigCount "$rigBoardFile" 'recheck-date: 2099-01-01 00:00 +0000' ):$( rigCount "$rigBoardFile" "references: $rigEpicName rig-ref-two" )" "1:1:1:1"
rigAssert "the entry has the newest three lines of its Decisions, and not the oldest" "$( rigCount "$rigBoardFile" 'DEC-NEWEST' ):$( rigCount "$rigBoardFile" 'DEC-TWO' ):$( rigCount "$rigBoardFile" 'DEC-OLDEST' )" "2:2:0"
rigAssert "the handbacks ready for the duty carry the first 300 bytes of the handback line, and the ready line is as it was" "$( rigSection "$rigKeep" '## Handbacks ready for the duty' | LC_ALL=C grep -F -- '- task-20261121T0200Z-rig-rev-duty [review-by: keeper-rig.work-duty.routine] | ' | LC_ALL=C awk -F' [|] ' '{ print length( $2 ) ; }' ):$( rigSection "$rigKeep" '## Handbacks ready for the duty' | LC_ALL=C grep -c -x -F '# ready: 1' || : )" "300:1"

echo "-- I. the order of a member's scan --"
rigOrder="$( LC_ALL=C awk 'BEGIN { want = split( "^## Handbacks ready for the duty$|^## Active Inbox Inquiry Items$|^## Slack: addressed to |^## Board Items$|^## Current Inbox Notes$|^## Decisions of the active epics$", head, "|" ) ; } { for ( rigAt = 1 ; rigAt <= want ; rigAt++ ) { if ( ! seen[rigAt] && $0 ~ head[rigAt] ) { seen[rigAt] = NR ; } } } END { for ( rigAt = 1 ; rigAt <= want ; rigAt++ ) { if ( ! seen[rigAt] || ( rigAt > 1 && seen[rigAt] < seen[rigAt - 1] ) ) { print "out-of-order-at:" head[rigAt] ; exit ; } } print "in-order" ; }' "$rigKeep" )"
rigAssert "handbacks ready, inquiries, what is addressed to the member, board items, notes, then the Decisions of the epics" "$rigOrder" in-order

echo "-- H. the process-inbox scan --"
rigOpen="$( LC_ALL=C grep -l -x 'owner: keeper-rig' "$rigData"/board/backlog/*.md "$rigData"/board/pending/*.md "$rigData"/board/running/*.md "$rigData"/board/review/*.md "$rigData"/board/blocked/*.md "$rigData"/board/parked/*.md 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )"
rigAssert "the board section is one line: the count of the member's open board items and the call that lists them" "$( rigSection "$rigInbox" '## Board Items' | LC_ALL=C grep -c -x -F "$rigOpen open board items of keeper-rig (backlog|pending|running|review|blocked|parked). List them with --get-my-board-items keeper-rig." || : )" 1
rigAssert "no item of the board has an entry in it" "$( LC_ALL=C grep -c -E '^## (backlog|pending|running|review|blocked|parked)/' "$rigInbox" || : )" 0
rigAssert "its notes are one line each" "$( LC_ALL=C grep -c -E '^- inbox/note-.* \| from keeper-src \| ' "$rigInbox" || : ):$( rigCount "$rigInbox" 'NEW-TAIL' )" "3:0"

echo "-- J. the sweep's incoming messages --"
rigBlocks="$rigTmp/blocks.txt"
{
	for rigMsg in 1 2 3 4 ; do printf '## msg%s\nts: 17000000%02d.000001\nsource: srcA\n%s\n\n' "$rigMsg" "$rigMsg" "$( rigLong x 100 )" ; done
	printf '## msg5\nts: 1700000005.000001\nsource: srcB\nbbb\n'
} > "$rigBlocks"
rigRender="$rigOrigin/myx/myx.distro-agents/sh-lib/comms/AgentsSessionContextImRender.awk"
rigBound="$( LC_ALL=C awk -v cap=10 -v imByteBound=300 -f "$rigRender" "$rigBlocks" )"
rigFree="$( LC_ALL=C awk -v cap=10 -f "$rigRender" "$rigBlocks" )"
rigAssert "past the bound the oldest messages that fit are shown, whole, and no newer one" "$( printf '%s\n' "$rigBound" | LC_ALL=C grep '^## msg' | LC_ALL=C tr '\n' ' ' )" "## msg1 ## msg2 "
rigAssert "the last line says how many remain and that the next pass continues from the pointer" "$( printf '%s\n' "$rigBound" | LC_ALL=C tail -n 1 | LC_ALL=C grep -c -F '**NOTE:** bounded -- 3 of 5 messages remain, not shown' ):$( printf '%s\n' "$rigBound" | LC_ALL=C tail -n 1 | LC_ALL=C grep -c -F 'the next pass continues from the pointer' )" "1:1"
rigAssert "control: with no bound every message is shown and no line says otherwise" "$( printf '%s\n' "$rigFree" | LC_ALL=C grep -c '^## msg' ):$( printf '%s\n' "$rigFree" | LC_ALL=C grep -c 'bounded --' )" "5:0"
rigAssert "the sweep names its bound once, as one number, and passes it" "$( rigCount "$rigOrigin/myx/myx.distro-agents/sh-lib/magic/AgentsTools.InternOpSweepInputScan.include" 'local sweepImBytes=200000' ):$( rigCount "$rigOrigin/myx/myx.distro-agents/sh-lib/magic/AgentsTools.InternOpSweepInputScan.include" '--im-byte-bound "$sweepImBytes"' )" "1:1"

## The size of each scan of this rig, section by section, as measured lines of the log: no assertion rests on them.
rigMeasure(){ ## label, scan file
	LC_ALL=C awk -v rigLabel="$1" '
		function rigFlush() { if ( rigName != "" ) { printf "  measured: %s | %s | %d bytes\n", rigLabel, rigName, rigBytes ; } }
		BEGIN { rigName = "(opening)" ; }
		/^## (Active Inbox|Current Inbox|Other Inbox|Board Items|Handbacks|Inquiries standing|Slack|Decisions of|Open steps|review items|board digest|recheck|board dependencies|External owners|permission asks|open asks|spawned sessions|pending replies|team members|running items|Inbox:)/ { rigFlush() ; rigName = $0 ; rigBytes = 0 ; }
		{ rigBytes += length( $0 ) + 1 ; }
		END { rigFlush() ; }' "$2"
}
rigMeasure coordinator "$rigCoord"
rigMeasure member "$rigKeep"
rigMeasure process-inbox "$rigInbox"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCAN FIT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SCAN_FIT: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
