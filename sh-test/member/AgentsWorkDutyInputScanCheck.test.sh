#!/usr/bin/env bash
## Behavioural check on the work-duty input scan: `--intern-op-work-duty-input-scan <team-member> [--session-id <id>]`, a scan a routine declares (`input-scan-def: work-duty`) and the spawner runs, no operation an agent calls. It collects the inbox items not yet processed (incoming/ alone) and the Slack that is tagged to the member (a mention of it in the team channel or its session thread, and any DM) immediately, and the team channel over a collect window; collect is a wait, not a sleep, on the pointer-and-watch primitive the session chat file is read by (a pointer at the last message already seen, kept in the session in session.chat.pointers, a watch from it, and a return with everything accumulated when either the window elapses or an immediate message appears, whichever comes first, saying which on a `# returned: window|immediate` line); the window is the setting WAIT_COLLECT_SECONDS beside WAIT_ROUND_SECONDS in the settings catalogue (a minute when it is not set).
## Held: the scan is one of the tooling's scans (the runner's names), runs for the member given, exit 0; the catalogue holds WAIT_COLLECT_SECONDS among the CLI's workspace settings; a team channel message that tags nobody is collected over the window, the scan returning after the window, not before and not long after; the incoming inbox item is listed and the processed one is not; a message that tags the member (@member, or its Slack account) or any DM ends the collect at once, long before the window, with what was accumulated before it, and so does a mention in the session thread; a second scan of the session does not repeat what the first returned (the pointer); what the tooling posted itself is no input (a start post and an activity post that name the member, and the hand-back of a run that reports to nobody, end no collect and are not reported, while the hand-back of a run that reports to the member is news); a tagged message of a session chat thread where the member's own instance is present is returned for knowledge only, its row marked `[fyi: ...]` and a `# fyi: ... -- for your knowledge, not yours to answer` line before it, and starts nothing, while the same message with the instance gone (its run ended) is a normal item, unmarked, and the scan is input.
## Offline: a Slack-shaped fake curl first on PATH; every tree is this rig's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
for rigScanDef in "$rigOrigin"/myx/myx.distro-agents/sh-lib/*/AgentsTools.InputScanDef.include ; do break ; done
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWorkDutyInputScanCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## Each scene's scan starts the workspace's communications reader on the team rig, and a reader whose folder is gone says its leave line through the writer that makes the folder again, so a reader outliving the rm paints its comms folder back.
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's control-thread fixture is missing from the package"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigTmp/skills/keeper-rig"
printf 'rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.basic.md" ; printf 'rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.armed.md"
cp "$rigTest/check-fixtures/work-duty.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"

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
rigNow="$( date +%s )"
rigWs="" rigData="" rigDir="" rigSession="rig-wd-session"
rigScene(){ ## name, the collect window in seconds
	rigNow="$( date +%s )"
	rigDir="$rigTmp/$1"
	rigWs="$rigDir/ws" rigData="$rigDir/data"
	rm -rf "$rigDir"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/sessions/$rigSession" "$rigData/board"
	rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=%s\n' "$2" > "$rigWs/.local/.agents/magic-team.agent.env"
	printf -- '---\ntype: note\nfrom: magic-coordinator\n---\n\nRIG-INCOMING-NOTE\n' | rigOwnerInboxPut keeper-rig note-20261019T0100Z-rig-open.md
	printf -- '---\ntype: note\nfrom: magic-coordinator\nprocessed-at: 2026-10-19 01:05 +0000\n---\n\nRIG-PROCESSED-NOTE\n' | rigOwnerInboxPut keeper-rig note-20261019T0000Z-rig-done.md
	: > "$rigDir/api.log"
	## The pointers of the session, a little behind now: what the last collect of this session had got to.
	printf 'collect:keeper-rig:slack:magic-team\t%s.000000\ncollect:keeper-rig:tagged:keeper-rig\t%s.000000\n' "$(( rigNow - 100 ))" "$(( rigNow - 100 ))" > "$rigWs/.local/agents/sessions/$rigSession/session.chat.pointers"
}
rigMsg(){ ## ts user text [thread ts]
	printf '{"ts":"%s","user":"%s","text":"%s"%s}' "$1" "$2" "$3" "${4:+,\"thread_ts\":\"$4\"}"
}
rigHistory(){ ## channel, messages...
	local historyChannel="$1" historyOut="" historyOne
	shift
	for historyOne in "$@" ; do historyOut="$historyOut${historyOut:+,}$historyOne" ; done
	printf '{"ok":true,"messages":[%s],"has_more":false}\n' "$historyOut" > "$rigDir/history.$historyChannel.json"
}
rigCall(){ ## result name, op words... -- one call from the rig workspace; rc, out, err and how long it took
	local callName="$1" callStart callRc=0
	shift
	callStart="$( date +%s )"
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigDir" MDAT_WAIT_REMIND=off MDAT_WAIT_POLL_SECONDS=1 python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigTool" "$@" ) > "$rigDir/$callName.out" 2> "$rigDir/$callName.err" < /dev/null || callRc=$?
	printf '%s' "$callRc" > "$rigDir/$callName.rc"
	printf '%s' "$(( $( date +%s ) - callStart ))" > "$rigDir/$callName.took"
}
## The run of the member in the rig's session, as the spawner records it: `spawn-started` until the tooling closes it, which is the one rule a run is over by; `spawn-succeeded` is a run that ended, and so no presence.
rigInstance(){ ## spawn id, status, host
	mkdir -p "$rigWs/.local/agents/spawned/$1"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: rig-parent\nparent-member: keeper-rig\nstart-context: spawned\nowner: keeper-rig\nhost: %s\nstatus: %s\n---\n\n# Spawn session: %s\n' \
		"$rigSession" "$1" "$3" "$2" "$1" > "$rigWs/.local/agents/spawned/$1/$1.spawn.md"
}
rigSeat(){ ## spawn id -- the member's seat in the rig's session, naming that run, as a start takes it
	mkdir -p "$rigWs/.local/agents/sessions/$rigSession/seats"
	printf '%s\n' "$1" > "$rigWs/.local/agents/sessions/$rigSession/seats/keeper-rig"
}
rigReportEmpty(){ ## result name -- rc 0 where the report holds nothing to start on (AgentsToolsInputScanReportEmpty)
	bash -c '. "$1" ; AgentsToolsInputScanReportEmpty "$2"' rig "$rigScanDef" "$rigDir/$1.out" 2> /dev/null && printf empty || printf input
}

echo "-- the scan runs for the member, and is one of the tooling's scans --"
rigScene run 3
rigCall run --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "exit 0, no invalid option"                                "$( cat "$rigDir/run.rc" ):$( LC_ALL=C grep -c -F 'invalid option' "$rigDir/run.err" )" "0:0"
rigAssert "a scan name the runner and the validator know"            "$( bash -c ". '$rigScanDef' ; AgentsToolsInputScanNames | LC_ALL=C grep -c -x work-duty" )" 1
rigCall noarg --intern-op-work-duty-input-scan
rigAssert "with no member it says its syntax"                        "$( cat "$rigDir/noarg.rc" ):$( LC_ALL=C grep -c 'syntax is <team-member>' "$rigDir/noarg.err" )" "1:1"

echo "-- the settings catalogue holds WAIT_COLLECT_SECONDS --"
rigCall digest --manager-config-digest
rigAssert "the digest prints it as a line of the CLI's workspace settings, beside WAIT_ROUND_SECONDS" "$( LC_ALL=C awk -F'\t' '$1 == "line" && $2 == "cli" && $3 == "workspace" && ( $4 == "WAIT_COLLECT_SECONDS" || $4 == "WAIT_ROUND_SECONDS" ) { print $4 ; }' "$rigDir/digest.out" | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "WAIT_COLLECT_SECONDS WAIT_ROUND_SECONDS "
rigAssert "set to what the rig set, a whole number of seconds"        "$( LC_ALL=C awk -F'\t' '$1 == "line" && $2 == "cli" && $3 == "workspace" && $4 == "WAIT_COLLECT_SECONDS" { print $5 " " $6 ; }' "$rigDir/digest.out" )" "set 3"

echo "-- the team channel is collected over the window --"
rigScene window 3
rigHistory CRIG00001 "$( rigMsg "$(( rigNow - 50 )).000001" URIGOTHER RIG-TEAM-PLAIN )"
rigCall window --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "after the window: not before it, and not long after"      "$( [ "$( cat "$rigDir/window.took" )" -ge 3 ] && [ "$( cat "$rigDir/window.took" )" -le 25 ] && echo window || echo "took:$( cat "$rigDir/window.took" )" )" window
rigAssert "saying so"                                                "$( LC_ALL=C grep -c -F -- '# returned: window' "$rigDir/window.out" || : )" 1
## A member's scan holds what is addressed to it, whole, and counts the rest of the team channel (AgentsScanFitCheck holds the section's form): the message that tags nobody is a count.
rigAssert "the message that tags nobody is not in the report, and is counted as a team-channel row left out" "$( LC_ALL=C grep -c -F -- RIG-TEAM-PLAIN "$rigDir/window.out" || : ):$( LC_ALL=C grep -c -F -- '# team-channel rows left out: 1 -- ' "$rigDir/window.out" || : )" "0:1"
rigAssert "behind the source it is of"                               "$( LC_ALL=C grep -c -F -- '# arrived on: slack:magic-team' "$rigDir/window.out" || : )" 1

echo "-- the inbox: what is not processed --"
rigAssert "the incoming note is listed, the processed one is not"    "$( LC_ALL=C grep -c -F -- note-20261019T0100Z-rig-open "$rigDir/window.out" || : | LC_ALL=C sed -e 's/^[1-9][0-9]*$/listed/' ):$( LC_ALL=C grep -c -F -- note-20261019T0000Z-rig-done "$rigDir/window.out" || : )" "listed:0"

echo "-- a tag ends the collect at once --"
rigScene tagged 25
rigHistory CRIG00001 "$( rigMsg "$(( rigNow - 50 )).000001" URIGOTHER RIG-TEAM-EARLIER )" "$( rigMsg "$(( rigNow - 40 )).000001" URIGOTHER 'RIG-TEAM-TAGGED @keeper-rig please look' )"
rigCall tagged --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "long before the window"                                   "$( [ "$( cat "$rigDir/tagged.took" )" -lt 20 ] && echo quick || echo "took:$( cat "$rigDir/tagged.took" )" )" quick
rigAssert "returned: immediate"                                      "$( LC_ALL=C grep -c -F -- '# returned: immediate' "$rigDir/tagged.out" || : )" 1
rigAssert "the tagged message is in the report, whole; what was accumulated before it, naming nobody, is a count"    "$( LC_ALL=C grep -c -F -- RIG-TEAM-TAGGED "$rigDir/tagged.out" || : ):$( LC_ALL=C grep -c -F -- RIG-TEAM-EARLIER "$rigDir/tagged.out" || : ):$( LC_ALL=C grep -c -F -- '# team-channel rows left out: 1 -- ' "$rigDir/tagged.out" || : )" "1:0:1"
rigScene account 25
printf 'keeper-rig=URIGKEEP1=rigk=Rig=Keeper=d\n' > "$rigWs/.local/.agents/slack-mention-ids.cache"
rigHistory CRIG00001 "$( rigMsg "$(( rigNow - 40 )).000001" URIGOTHER 'RIG-ACCOUNT-TAGGED <@URIGKEEP1> look' )"
rigCall account --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "a mention by its Slack account tags it too"               "$( [ "$( cat "$rigDir/account.took" )" -lt 20 ] && echo quick || echo "took:$( cat "$rigDir/account.took" )" ):$( LC_ALL=C grep -c -F -- '# returned: immediate' "$rigDir/account.out" || : )" "quick:1"

echo "-- any DM, and a mention in the session thread --"
## The team bot's DM is the coordinator's: a member with no account of its own (keeper-rig, here) lists the bot's DMs and takes from them only what tags it.
rigScene dmbot 25
printf '[{"id":"DRIGDM001","is_im":true,"is_mpim":false,"user":"URIGFRIEND","is_user_deleted":false,"is_member":true}]\n' > "$rigDir/dms.json"
rigHistory DRIGDM001 "$( rigMsg "$(( rigNow - 30 )).000001" URIGFRIEND RIG-BOTDM-UNTAGGED )" "$( rigMsg "$(( rigNow - 20 )).000001" URIGFRIEND 'RIG-BOTDM-TAGGED @keeper-rig look' )"
rigCall dmbot --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "in the bot's DM, a message that tags the member ends the collect; one that tags nobody is not the member's" "$( [ "$( cat "$rigDir/dmbot.took" )" -lt 20 ] && echo quick || echo "took:$( cat "$rigDir/dmbot.took" )" ):$( LC_ALL=C grep -c -F -- RIG-BOTDM-TAGGED "$rigDir/dmbot.out" || : ):$( LC_ALL=C grep -c -F -- RIG-BOTDM-UNTAGGED "$rigDir/dmbot.out" || : )" "quick:1:0"
rigAssert "behind the conversation it is of"                          "$( LC_ALL=C grep -c -F -- '# in DRIGDM001' "$rigDir/dmbot.out" || : )" 1
rigScene thread 25
printf 'CRIGSES01:%s.000001\n' "$(( rigNow - 400 ))" > "$rigWs/.local/agents/sessions/$rigSession/session.thread"
## The member's instance in that session: its run and the seat it holds. The thread is where that instance is present, so its messages are FYI.
rigInstance rig-run-instance spawn-started rig-elsewhere
rigSeat rig-run-instance
printf '{"ok":true,"messages":[%s,%s],"has_more":false}\n' "$( rigMsg "$(( rigNow - 400 )).000001" URIGOTHER RIG-THREAD-ROOT )" "$( rigMsg "$(( rigNow - 30 )).000001" URIGOTHER 'RIG-THREAD-MENTION @keeper-rig' "$(( rigNow - 400 )).000001" )" > "$rigDir/replies.CRIGSES01.$(( rigNow - 400 )).000001.json"
rigCall thread --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "a mention in the session thread ends it at once"           "$( [ "$( cat "$rigDir/thread.took" )" -lt 20 ] && echo quick || echo "took:$( cat "$rigDir/thread.took" )" ):$( LC_ALL=C grep -c -F -- '# returned: immediate' "$rigDir/thread.out" || : ):$( LC_ALL=C grep -c -F -- RIG-THREAD-MENTION "$rigDir/thread.out" || : ):$( LC_ALL=C grep -c -F -- RIG-THREAD-ROOT "$rigDir/thread.out" || : )" "quick:1:1:0"
rigAssert "the session-thread mention is for its knowledge, not to answer"  "$( LC_ALL=C grep -c -F -- 'for your knowledge, not yours to answer' "$rigDir/thread.out" || : )" 1
rigAssert "the row itself says it is FYI, right after its sender"       "$( LC_ALL=C grep -c -F -- '[fyi: the session chat thread of keeper-rig' "$rigDir/thread.out" || : )" 1

echo "-- the pointer --"
rigScene pointer 3
rigHistory CRIG00001 "$( rigMsg "$(( rigNow - 50 )).000001" URIGOTHER RIG-TEAM-ONCE )"
rigCall p1 --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigCall p2 --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "the first scan returns the message (as a count of the team channel's rows left out), the second of the session does not"  "$( LC_ALL=C grep -c -F -- '# team-channel rows left out: 1 -- ' "$rigDir/p1.out" || : ):$( LC_ALL=C grep -c -F -- '# team-channel rows left out' "$rigDir/p2.out" || : )" "1:0"
rigAssert "the pointer is kept for the member, at the last message returned"        "$( LC_ALL=C awk -F'\t' '$1 == "collect:keeper-rig:slack:magic-team" { print $2 ; }' "$rigWs/.local/agents/member-pointers/keeper-rig.pointers" )" "$(( rigNow - 50 )).000001"

echo "-- what the tooling posted itself is no input --"
## The tooling marks what it posts itself (tracking and the spawn id of the session, AgentsSlackMessagesFormat.awk): the collect does not end on such a post, though it names the member, and does not report it; a hand-back of a run that reports to the member is news, of one the member launched that reports to nobody is none.
rigMsgTool(){ ## ts, user, text, kind, session
	printf '{"ts":"%s","user":"%s","text":"%s","metadata":{"event_type":"magic_sender","event_payload":{"sender":"magic-team","tracking":"%s","session":"%s"}}}' "$1" "$2" "$3" "$4" "$5"
}
rigLaunched(){ ## spawn id, reports-to
	mkdir -p "$rigWs/.local/agents/spawned/$1"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: rig-parent\nparent-member: keeper-rig\nstart-context: spawned\nowner: keeper-rig-other\nreports-to: %s\nstatus: spawn-succeeded\n---\n\n# Spawn session: %s\n' "$1" "$1" "$2" "$1" > "$rigWs/.local/agents/spawned/$1/$1.spawn.md"
}
rigScene tooling 3
rigLaunched rig-launched none
rigHistory CRIG00001 "$( rigMsgTool "$(( rigNow - 40 )).000001" URIGBOT01 'RIG-TOOL-START @keeper-rig session started' session-root rig-launched )" "$( rigMsgTool "$(( rigNow - 30 )).000001" URIGBOT01 'RIG-TOOL-ACTIVITY @keeper-rig' activity rig-launched )"
rigCall tooling --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "a start post and an activity post of the tooling, both naming the member: the collect runs its window, and reports neither" "$( [ "$( cat "$rigDir/tooling.took" )" -ge 3 ] && echo window || echo "took:$( cat "$rigDir/tooling.took" )" ):$( LC_ALL=C grep -c -F -- '# returned: window' "$rigDir/tooling.out" || : ):$( LC_ALL=C grep -c -F -- RIG-TOOL-START "$rigDir/tooling.out" || : ):$( LC_ALL=C grep -c -F -- RIG-TOOL-ACTIVITY "$rigDir/tooling.out" || : )" "window:1:0:0"
rigScene toolaway 3
rigLaunched rig-away none
rigHistory CRIG00001 "$( rigMsgTool "$(( rigNow - 40 )).000001" URIGBOT01 'RIG-AWAY-HANDBACK @keeper-rig done' handback rig-away )"
rigCall toolaway --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "the hand-back of a run the member launched that reports to nobody: no tag, the window runs" "$( [ "$( cat "$rigDir/toolaway.took" )" -ge 3 ] && echo window || echo "took:$( cat "$rigDir/toolaway.took" )" ):$( LC_ALL=C grep -c -F -- RIG-AWAY-HANDBACK "$rigDir/toolaway.out" || : )" "window:0"
rigScene toolhome 25
rigLaunched rig-home keeper-rig
rigHistory CRIG00001 "$( rigMsgTool "$(( rigNow - 40 )).000001" URIGBOT01 'RIG-HOME-HANDBACK @keeper-rig done' handback rig-home )"
rigCall toolhome --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "the hand-back of a run that reports to the member is news: it ends the collect at once" "$( [ "$( cat "$rigDir/toolhome.took" )" -lt 20 ] && echo quick || echo "took:$( cat "$rigDir/toolhome.took" )" ):$( LC_ALL=C grep -c -F -- '# returned: immediate' "$rigDir/toolhome.out" || : ):$( LC_ALL=C grep -c -F -- RIG-HOME-HANDBACK "$rigDir/toolhome.out" || : )" "quick:1:1"
rigScene toolchat 25
rigHistory CRIG00001 "$( rigMsg "$(( rigNow - 40 )).000001" URIGOTHER 'RIG-PERSON-TAG @keeper-rig look' )"
rigCall toolchat --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "control: a person's tag in the same rig still ends it at once" "$( [ "$( cat "$rigDir/toolchat.took" )" -lt 20 ] && echo quick || echo "took:$( cat "$rigDir/toolchat.took" )" ):$( LC_ALL=C grep -c -F -- '# returned: immediate' "$rigDir/toolchat.out" || : )" "quick:1"

echo "-- a session thread where the member's instance is present is FYI, not work --"
rigScene fyi 3
rm -f "$rigData/inboxes/keeper-rig/incoming/"*.md
printf 'CRIGSES01:%s.000001\n' "$(( rigNow - 400 ))" > "$rigWs/.local/agents/sessions/$rigSession/session.thread"
## A scan at a start runs before the run's own process exists: what is there is its record, spawn-started, and nothing to ask of a process.
rigInstance rig-run-live spawn-started rig-elsewhere
printf '{"ok":true,"messages":[%s],"has_more":false}\n' "$( rigMsg "$(( rigNow - 30 )).000001" URIGOTHER 'RIG-FYI-MENTION @keeper-rig' "$(( rigNow - 400 )).000001" )" > "$rigDir/replies.CRIGSES01.$(( rigNow - 400 )).000001.json"
rigCall fyi --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "the message is returned, marked FYI in its row and said to be for knowledge only" "$( LC_ALL=C grep -c -F -- RIG-FYI-MENTION "$rigDir/fyi.out" || : ):$( LC_ALL=C grep -c -F -- '[fyi: the session chat thread of keeper-rig' "$rigDir/fyi.out" || : ):$( LC_ALL=C grep -c -F -- 'for your knowledge, not yours to answer' "$rigDir/fyi.out" || : )" "1:1:1"
rigAssert "an FYI is no input for a start: the scan counts as empty"        "$( rigReportEmpty fyi )" empty
rigAssert "and the member is left no work and nothing to wait on: no duty started, no tag news" "$( [ -e "$rigWs/.local/agents/schedule/duty/keeper-rig" ] && echo duty || echo noduty ):$( [ -e "$rigWs/.local/agents/schedule/tags/keeper-rig" ] && echo tag || echo notag )" "noduty:notag"
rigScene fyiabsent 25
rm -f "$rigData/inboxes/keeper-rig/incoming/"*.md
printf 'CRIGSES01:%s.000001\n' "$(( rigNow - 400 ))" > "$rigWs/.local/agents/sessions/$rigSession/session.thread"
## The same session thread with the member's run ended: no instance is present there, so the mention is work again.
rigInstance rig-run-ended spawn-succeeded rig-elsewhere
printf '{"ok":true,"messages":[%s],"has_more":false}\n' "$( rigMsg "$(( rigNow - 30 )).000001" URIGOTHER 'RIG-ABSENT-MENTION @keeper-rig' "$(( rigNow - 400 )).000001" )" > "$rigDir/replies.CRIGSES01.$(( rigNow - 400 )).000001.json"
rigCall fyiabsent --intern-op-work-duty-input-scan keeper-rig --session-id "$rigSession"
rigAssert "no instance present there: the message is a normal item, unmarked" "$( LC_ALL=C grep -c -F -- RIG-ABSENT-MENTION "$rigDir/fyiabsent.out" || : ):$( LC_ALL=C grep -c -F -- '[fyi:' "$rigDir/fyiabsent.out" || : )" "1:0"
rigAssert "and the scan is input for a start"                              "$( rigReportEmpty fyiabsent )" input

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WORK DUTY INPUT SCAN CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WORK_DUTY_INPUT_SCAN: OK (%d assertions, offline)\n' "$rigPassCount"
