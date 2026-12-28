#!/usr/bin/env bash
## Behavioural check on where a Wait notes the replies a member owes (sh-lib/wait/AgentsTools.MemberWaitResult.exec.include), running the real Wait over a fake Slack and a real inbox. Held: a person's Slack message a stateful Wait hands over is noted in schedule/owed/<member> by its reply address with the account and the text, a line of the tooling (`[tracking:`) in the same return is not noted, and the same message returned to another run adds no second line (a run's own next Wait is not used, since it does not hand an unchanged conversation over again); an inbox item that carries a thread address in its header is noted by that address with its author from the item body, and the Wait shows that address under the item's name as a `# reply-to:` line; only what is new is noted (an item already in the baseline of the same hit is not noted again by a later return, and with no baseline only an item younger than three owed periods is); a Wait with a Slack hit and an inbox hit notes each address once with the Wait's own epoch, as does a collect that names the member's mentions; a newer message in a dismissed thread is still handed over by the Wait, for the member to judge, and is not noted as owed.
## The owed block is the Wait's own queue and lists only replies owed in a conversation the wait's sources read (a wait of one named conversation, in a session with no routine, lists the reply owed there and not another's; a session that reads no conversation prints no block; a floor of dms: alone lists a direct conversation's owed reply and not a channel's; a floor with mentions: lists both); what arrived comes first (with 200 replies owed and one new message the message is printed before the owed block, and the human-owner's message first among what arrived). The kinds run are slack, inbox and a collect; replies, chat, dms, mentions, channel and thread take the same arm of the same case and are not run.
## Each rig run is a run of a routine that declares dms: and mentions: of its member: a wait notes what is owed only where its routine's `wait-sources:` reads the member's conversations, and a session with no routine owes nothing (AgentsWaitFloorByRoutineCheck). Offline: a Slack-shaped fake curl is first on PATH, every workspace is a folder of the rig's own, and no model CLI is started.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigFixtures="$rigTest/check-fixtures"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="rig-member"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigTool" ] || rigRefuse "the team tooling is not at the origin this workspace resolves: $rigTool"
for rigOwedInclude in "$rigHere"/*/AgentsTools.OwedReplies.decl.include ; do break ; done
[ -f "$rigOwedInclude" ] || rigRefuse "the owed-replies include is missing"
. "$rigFixtures/rig-temp.include.sh" || exit 1
. "$rigFixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOwedRepliesWaitNoteCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/skills/$rigMember"
printf '%s\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf -- '---\ntype: routine\nexecutors: %s\nwait-sources: dms:{{team-member}} mentions:{{team-member}}\n---\n\n# rig duty\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.work-duty.routine.md"
cp "$rigFixtures/wait-own-post-replies.curl.stub.sh" "$rigTmp/bin/curl.stub" || rigRefuse "the fake curl fixture is missing from the package"
## The mentions source searches the member's mentions: the fake answers that one search from the scenario's search.json, with no match where it has none, and everything else by the fixture.
printf '#!/usr/bin/env bash\ncase " $* " in *api/search.messages*) cat > /dev/null ; cat "$RIG_SCENARIO/search.json" 2> /dev/null || printf %%s\\\\n %s ; exit 0 ;; esac\nexec "${0%%/*}/curl.stub" "$@"\n' "'{\"ok\":true,\"messages\":{\"total\":0,\"matches\":[]}}'" > "$rigTmp/bin/curl"
chmod +x "$rigTmp/bin/curl" "$rigTmp/bin/curl.stub"
rigWaitPath="$rigTmp/bin:$PATH"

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
rigDir="" rigSession="" rigOut="" rigWs="" rigData="" rigHome="" rigSkills="$rigTmp/skills" rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )"
rigScene(){ ## scenario name
	rigNow="$( date +%s )"
	rigDir="$rigTmp/$1" rigSession="rig-sess-$1" rigWs="$rigDir/ws" rigData="$rigDir/data" rigHome="$rigDir/home"
	rm -rf "$rigDir"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/sessions/$rigSession" "$rigHome"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-RIG\n' > "$rigWs/.local/.agents/$rigMember.agent.env"
	: > "$rigDir/api.log"
	rigInboxReady "$rigData" "$rigMember" || rigRefuse "could not make the inbox ready to be written"
	rigDutyRun "$rigSession"
}
rigDutyRun(){ ## run id -- the run's spawn record, naming the rig's duty routine
	printf -- '---\nspawn-id: %s\nsession-id: %s\nowner: %s\nroutine: %s.work-duty.routine.md\nstatus: spawn-started\n---\n' "$1" "$1" "$rigMember" "$rigMember" | rigOwnerSpawnPut "$1" || rigRefuse "the spawn record of $1 could not be written"
}
rigHistory(){ ## the conversation: one person's message naming the member, and one line of the tooling
	printf '{"ok":true,"messages":[{"ts":"%s.000001","user":"URIGOTHER","text":"@rig-member RIG-N-ONE where does the variable go?"},{"ts":"%s.000001","user":"URIGOTHER","text":"RIG-N-TOOL a line of the tooling","metadata":{"event_type":"rig_tracking","event_payload":{"tracking":"start"}}}],"has_more":false}\n' \
		"$(( rigNow - 90 ))" "$(( rigNow - 80 ))" > "$rigDir/history.CRIGXXX01.json"
}
rigWait(){ ## output basename, then the operation's arguments after the member
	local waitName="$1" waitPid waitWatch
	shift
	rigOut="$rigDir/$waitName.out"
	env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_WAIT_POLL_SECONDS -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_CONVERSATION_THREADS \
		"PATH=$rigWaitPath" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigData" "MDAT_SKILLSET_ROOT=$rigSkills" "MDAT_SESSION_ID=$rigSession" \
		MDAT_WAIT_POLL_SECONDS=1 MDAT_WAIT_SETTLE_SECONDS=1 MDAT_WAIT_REMIND=off \
		"$rigTool" --wait-for-input --team-member "$rigMember" "$@" > "$rigOut" 2> "$rigDir/$waitName.err" &
	waitPid=$!
	( waitLeft=60 ; while [ "$waitLeft" -gt 0 ] ; do kill -0 "$waitPid" 2> /dev/null || exit 0 ; sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
	printf 'rig: the wait did not return within 60s, and was killed\n' >> "$rigDir/$waitName.err" ; kill -TERM "$waitPid" 2> /dev/null ; sleep 2 ; kill -KILL "$waitPid" 2> /dev/null ) &
	waitWatch=$!
	wait "$waitPid" 2> /dev/null
	## The watcher ends by itself within a second of the wait: a kill would leave its sleep running past this check.
	wait "$waitWatch" 2> /dev/null || :
}
rigOwedCount(){ if [ -f "$rigWs/.local/agents/schedule/owed/$rigMember" ] ; then wc -l < "$rigWs/.local/agents/schedule/owed/$rigMember" | LC_ALL=C tr -d ' ' ; else printf 0 ; fi ; }
rigEpochOk(){ ## -- whether the first line of the store carries an epoch between the scene's start and now
	local epochSeen epochNow
	epochSeen="$( head -1 "$rigWs/.local/agents/schedule/owed/$rigMember" 2> /dev/null | LC_ALL=C cut -f1 )" ; epochNow="$( date +%s )"
	case "$epochSeen" in ''|*[!0-9]*) printf no ; return 0 ;; esac
	[ "$epochSeen" -ge "$rigNow" ] && [ "$epochSeen" -le "$epochNow" ] && printf yes || printf no
}
rigOwedHas(){ ## fixed text -- how many lines of the owed store hold it
	if [ -f "$rigWs/.local/agents/schedule/owed/$rigMember" ] ; then grep -c -F -- "$1" "$rigWs/.local/agents/schedule/owed/$rigMember" || : ; else printf 0 ; fi
}
rigItem(){ ## item name, the thread root ts, the message's own ts, the author, the text
	printf -- '---\ntype: note\nfrom: %s\nowner: %s\ncommunication-channel-id: slack:CRIGXXX01:%s\n---\n\n## slack-message CRIGXXX01:%s\nsource: slack\nchannel: CRIGXXX01\nts: %s\nauthor: %s\n\n%s\n' \
		"$rigMember" "$rigMember" "$2" "$3" "$3" "$4" "$5" | rigOwnerInboxPut "$rigMember" "$1"
}

echo "-- a person's Slack message is noted by its reply address --"
rigScene slack
rigHistory
## A bound of its own: a Slack probe that outlives a short bound on a loaded host is detached and the wait returns TIMEOUT before the message it would read; the wait returns once the message is read, so the bound costs nothing where reads are quick.
rigWait slack-1 --wait-default --wait-session-id "$rigSession" --wait-source slack:CRIGXXX01 --wait-since-utime "$(( rigNow - 120 ))" --wait-timeout 60
rigAssert "the wait returned the arrivals" "$( awk 'NR == 1 { print ; exit ; }' "$rigOut" )" "WAIT-RESULT: RECEIVED"
rigAssert "the line carries the Wait's own epoch" "$( rigEpochOk )" "yes"
rigAssert "the owed store holds the person's message once, by address, account and text" \
	"$( LC_ALL=C grep -c -E "^[0-9]+$( printf '\t' )slack:CRIGXXX01:$(( rigNow - 90 )).000001$( printf '\t' )URIGOTHER$( printf '\t' )@rig-member RIG-N-ONE where does the variable go\?$" "$rigWs/.local/agents/schedule/owed/$rigMember" 2> /dev/null || : )" 1

echo "-- a line of the tooling is not noted, and a return to another run adds nothing --"
rigAssert "the line of the tooling is not in the store" "$( rigOwedHas 'RIG-N-TOOL' )" 0
rigAssert "and the store holds one line" "$( rigOwedCount )" 1
mkdir -p "$rigWs/.local/agents/sessions/$rigSession-other" || rigRefuse "could not make the folder of the other run"
rigDutyRun "$rigSession-other"
rigWait slack-2 --wait-default --wait-session-id "$rigSession-other" --wait-source slack:CRIGXXX01 --wait-since-utime "$(( rigNow - 120 ))" --wait-timeout 60
rigAssert "the same message returned to another run" "$( awk 'NR == 1 { print ; exit ; }' "$rigOut" )" "WAIT-RESULT: RECEIVED"
rigAssert "adds no second line" "$( rigOwedCount )" 1

echo "-- an inbox item with a thread address in its header is noted by it --"
rigScene inbox
rigEA="$(( rigNow - 100 ))" rigEB="$(( rigNow - 90 ))" rigEC="$(( rigNow - 60 ))"
rigItem "note-20261101T0101Z-slack-$rigEA.000300.md" "$rigEA.000200" "$rigEA.000300" URIGPERSON1 "RIG-W-A please look at the deploy"
rigItem "note-20261101T0102Z-slack-$rigEB.000400.md" "$rigEB.000400" "$rigEB.000400" URIGPERSON2 "RIG-W-B a top-level question"
rigWait inbox-1 --wait-default --wait-session-id "$rigSession" --wait-source "inbox:$rigMember" --wait-timeout 5 --wait-since-utime 1
rigAssert "the wait returned the items" "$( awk 'NR == 1 { print ; exit ; }' "$rigOut" )" "WAIT-RESULT: RECEIVED"
rigAssert "the reply is noted by the thread root, with its author and text" \
	"$( rigOwedHas "$( printf 'slack:CRIGXXX01:%s.000200\tURIGPERSON1\tRIG-W-A please look at the deploy\town' "$rigEA" )" )" 1
rigAssert "the top-level item is noted by its own ts" \
	"$( rigOwedHas "$( printf 'slack:CRIGXXX01:%s.000400\tURIGPERSON2\tRIG-W-B a top-level question\town' "$rigEB" )" )" 1

echo "-- the wait shows the address under the item's name --"
rigAssert "the reply's address stands under its name" \
	"$( awk -v wantName="note-20261101T0101Z-slack-$rigEA.000300.md" '$0 == wantName { getline nextLine ; print nextLine ; exit ; }' "$rigOut" )" "# reply-to: slack:CRIGXXX01:$rigEA.000200"
rigAssert "the top-level item's address stands under its name" \
	"$( awk -v wantName="note-20261101T0102Z-slack-$rigEB.000400.md" '$0 == wantName { getline nextLine ; print nextLine ; exit ; }' "$rigOut" )" "# reply-to: slack:CRIGXXX01:$rigEB.000400"
rigAssert "and each name stays on a line of its own" "$( LC_ALL=C grep -c -x -e "note-20261101T0101Z-slack-$rigEA.000300.md" -e "note-20261101T0102Z-slack-$rigEB.000400.md" "$rigOut" )" 2

echo "-- only what is new is noted by a later return --"
: > "$rigWs/.local/agents/schedule/owed/$rigMember"
rigItem "note-20261101T0103Z-slack-$rigEC.000500.md" "$rigEC.000500" "$rigEC.000500" URIGPERSON3 "RIG-W-C the item that arrived last"
rigWait inbox-2 --wait-continue --wait-session-id "$rigSession" --wait-timeout 5
rigAssert "the later return came with the new item" "$( awk 'NR == 1 { print ; exit ; }' "$rigOut" )" "WAIT-RESULT: RECEIVED"
rigAssert "the store holds the new item" "$( rigOwedHas "slack:CRIGXXX01:$rigEC.000500" )" 1
rigAssert "and holds neither item of the first return" "$( rigOwedHas "slack:CRIGXXX01:$rigEA.000200" ):$( rigOwedHas "slack:CRIGXXX01:$rigEB.000400" )" "0:0"

echo "-- with no baseline, an old item is not noted and a young one is --"
rigScene oldinbox
rigEOld="$(( rigNow - 90000 ))" rigEYoung="$(( rigNow - 70 ))"
rigItem "note-20261101T0104Z-slack-$rigEOld.000600.md" "$rigEOld.000600" "$rigEOld.000600" URIGPERSON4 "RIG-W-OLD a question from a day ago"
rigItem "note-20261101T0105Z-slack-$rigEYoung.000700.md" "$rigEYoung.000700" "$rigEYoung.000700" URIGPERSON5 "RIG-W-YOUNG a question just now"
rigWait inbox-3 --wait-default --wait-session-id "$rigSession" --wait-source "inbox:$rigMember" --wait-timeout 5 --wait-since-utime 1
rigAssert "the first wait returned the items" "$( awk 'NR == 1 { print ; exit ; }' "$rigOut" )" "WAIT-RESULT: RECEIVED"
rigAssert "the young item is noted, and the old one is not" "$( rigOwedHas "slack:CRIGXXX01:$rigEYoung.000700" ):$( rigOwedHas "slack:CRIGXXX01:$rigEOld.000600" )" "1:0"
rigAssert "the old item is still listed, with no address line under it" \
	"$( awk -v wantName="note-20261101T0104Z-slack-$rigEOld.000600.md" '$0 == wantName { getline nextLine ; print nextLine ; exit ; }' "$rigOut" | grep -c '^# reply-to:' || : )" "0"

echo "-- one note for a Wait, from a Slack hit and an inbox hit together --"
rigScene both
rigHistory
rigEBoth="$(( rigNow - 50 ))"
rigItem "note-20261101T0106Z-slack-$rigEBoth.000800.md" "$rigEBoth.000800" "$rigEBoth.000800" URIGPERSON6 "RIG-W-BOTH an inbox question"
## A bound of its own: the round reads both sources, and a probe that outlives the bound is detached and read by the next call, so a short bound on a loaded host returns the inbox hit alone; the wait returns once both are read, so the bound costs nothing where reads are quick.
rigWait both-1 --wait-default --wait-session-id "$rigSession" --wait-source slack:CRIGXXX01 --wait-source "inbox:$rigMember" --wait-timeout 60 --wait-since-utime "$(( rigNow - 120 ))"
rigAssert "the wait returned both hits" "$( awk 'NR == 1 { print ; exit ; }' "$rigOut" )" "WAIT-RESULT: RECEIVED"
rigAssert "each address is in the store once" "$( rigOwedHas "slack:CRIGXXX01:$(( rigNow - 90 )).000001" ):$( rigOwedHas "slack:CRIGXXX01:$rigEBoth.000800" ):$( rigOwedCount )" "1:1:2"
rigAssert "the lines carry the Wait's own epoch" "$( rigEpochOk )" "yes"

echo "-- a collect notes a message the same way --"
rigScene collect
rigHistory
## The collect names the member's mentions, as the duty's own collect does: a collect owes a reply only where it reads the member's conversations.
rigWait collect-1 --wait-collect 8 --wait-session-id "$rigSession" --wait-source slack:CRIGXXX01 --wait-source "mentions:$rigMember" --wait-since-utime "$(( rigNow - 120 ))"
rigAssert "the collect returned the arrivals" "$( awk 'NR == 1 { print ; exit ; }' "$rigOut" )" "WAIT-RESULT: RECEIVED"
rigAssert "the collect noted the person's message once and not the line of the tooling" "$( rigOwedHas "slack:CRIGXXX01:$(( rigNow - 90 )).000001" ):$( rigOwedHas 'RIG-N-TOOL' ):$( rigOwedCount )" "1:0:1"

echo "-- the owed block lists only the conversations the wait reads --"
rigScene noroutine
( rigOwnerStore AgentsSpawnRecordRemove "$rigSession" ) || rigRefuse "the spawn record of $rigSession could not be removed"
mkdir -p "$rigWs/.local/agents/schedule/owed" || rigRefuse "could not make the owed store's folder"
printf '%s\tslack:CRIGXXX01:1700000001.000001\tURIGOTHER\t@rig-member RIG-OWED-HERE a question in the conversation it reads\n%s\tslack:CRIGELSE1:1700000002.000001\tURIGOTHER\t@rig-member RIG-OWED-ELSEWHERE a question in another\n' "$(( rigNow - 7200 ))" "$(( rigNow - 7100 ))" > "$rigWs/.local/agents/schedule/owed/$rigMember"
rigWait noroutine-1 --wait-default --wait-session-id "$rigSession" --wait-source slack:CRIGXXX01 --wait-since-utime "$(( rigNow - 120 ))" --wait-timeout 3
rigAssert "control: both replies are owed in the store" "$( rigOwedHas 'RIG-OWED-HERE' ):$( rigOwedHas 'RIG-OWED-ELSEWHERE' )" "1:1"
rigAssert "the block lists the reply owed in the conversation the wait reads, and not the other" \
	"$( grep -c 'RIG-OWED-HERE' "$rigOut" | LC_ALL=C tr -d ' ' ):$( grep -c 'RIG-OWED-ELSEWHERE' "$rigOut" | LC_ALL=C tr -d ' ' )" "1:0"

rigOwedTwo(){ ## -- one reply owed in a direct conversation and one in a channel, both past the bound
	mkdir -p "$rigWs/.local/agents/schedule/owed" || rigRefuse "could not make the owed store's folder"
	printf '%s\tslack:DRIGDM001:1700000003.000001\tURIGOTHER\tRIG-OWED-DM a direct question\n%s\tslack:CRIGCHAN1:1700000004.000001\tURIGOTHER\t@rig-member RIG-OWED-CHANNEL a channel question\n' "$(( rigNow - 7200 ))" "$(( rigNow - 7100 ))" > "$rigWs/.local/agents/schedule/owed/$rigMember"
}
rigOwedShown(){ ## -- DM and channel row counts in the last output, as d:c
	printf '%s:%s' "$( grep -c 'RIG-OWED-DM' "$rigOut" | LC_ALL=C tr -d ' ' )" "$( grep -c 'RIG-OWED-CHANNEL' "$rigOut" | LC_ALL=C tr -d ' ' )"
}
echo "-- a session that reads no conversation prints no owed block --"
rigScene noconv
( rigOwnerStore AgentsSpawnRecordRemove "$rigSession" ) || rigRefuse "the spawn record of $rigSession could not be removed"
rigOwedTwo
: > "$rigDir/quiet.txt"
rigWait noconv-1 --wait-default --wait-session-id "$rigSession" --wait-source "file:$rigDir/quiet.txt" --wait-timeout 2
rigAssert "no owed block, though two replies are owed" "$( grep -c '^OWED REPLIES:' "$rigOut" | LC_ALL=C tr -d ' ' ):$( rigOwedShown )" "0:0:0"
echo "-- a floor of dms: alone lists the direct conversation's owed reply, not the channel's --"
rigScene dmsonly
printf -- '---\ntype: routine\nexecutors: %s\nwait-sources: dms:{{team-member}}\n---\n\n# rig dms-only duty\n' "$rigMember" > "$rigSkills/$rigMember/$rigMember.dmsonly.routine.md"
printf -- '---\nspawn-id: %s\nsession-id: %s\nowner: %s\nroutine: %s.dmsonly.routine.md\nstatus: spawn-started\n---\n' "$rigSession" "$rigSession" "$rigMember" "$rigMember" | rigOwnerSpawnPut "$rigSession" || rigRefuse "the spawn record of $rigSession could not be written"
rigOwedTwo
: > "$rigDir/quiet.txt"
rigWait dmsonly-1 --wait-default --wait-session-id "$rigSession" --wait-source "file:$rigDir/quiet.txt" --wait-timeout 2
rigAssert "the direct conversation's reply is listed, the channel's is not" "$( rigOwedShown )" "1:0"
echo "-- a floor with mentions: lists both --"
rigScene duty
rigOwedTwo
: > "$rigDir/quiet.txt"
rigWait duty-1 --wait-default --wait-session-id "$rigSession" --wait-source "file:$rigDir/quiet.txt" --wait-timeout 2
rigAssert "both owed replies are listed" "$( rigOwedShown )" "1:1"

echo "-- what arrived is printed before the owed backlog --"
rigScene backlog
rigHistory
mkdir -p "$rigWs/.local/agents/schedule/owed" || rigRefuse "could not make the owed store's folder"
awk -v nowEpoch="$rigNow" 'BEGIN { for ( rowAt = 0 ; rowAt < 200 ; rowAt++ ) { printf "%d\tslack:CRIGOLD01:%d.000100\tURIGOLDER\t@rig-member RIG-OWED-OLD question %d\n", nowEpoch - 90000 + rowAt, nowEpoch - 90000 + rowAt, rowAt ; } ; }' > "$rigWs/.local/agents/schedule/owed/$rigMember"
rigWait backlog-1 --wait-default --wait-session-id "$rigSession" --wait-source slack:CRIGXXX01 --wait-since-utime "$(( rigNow - 120 ))" --wait-timeout 60
rigAssert "control: the wait returned the new message, and the owed block is printed" \
	"$( awk 'NR == 1 { print ; exit ; }' "$rigOut" ):$( grep -c '^OWED REPLIES: ' "$rigOut" | LC_ALL=C tr -d ' ' )" "WAIT-RESULT: RECEIVED:1"
rigAssert "the new message stands before the first line of the owed block" \
	"$( awk '/RIG-N-ONE/ && ! messageAt { messageAt = NR ; } /^OWED REPLIES: / && ! owedAt { owedAt = NR ; } END { print ( messageAt && owedAt && messageAt < owedAt ) ? "first" : "after" ; }' "$rigOut" )" "first"

echo "-- the human-owner's message is printed before another person's earlier one --"
rigScene ownerfirst
mkdir -p "$rigWs/.local/agents/cache" || rigRefuse "could not make the identity cache's folder"
printf 'generation 1\nhuman-owner=URIGOWNER=owner=-=-=-\n' > "$rigWs/.local/agents/cache/slack-identities.cache"
printf '{"ok":true,"messages":[{"ts":"%s.000001","user":"URIGOTHER","text":"RIG-P-EARLIER a person asks first"},{"ts":"%s.000001","user":"URIGOWNER","text":"RIG-P-OWNER the owner asks later"}],"has_more":false}\n' \
	"$(( rigNow - 90 ))" "$(( rigNow - 60 ))" > "$rigDir/history.CRIGXXX01.json"
rigWait ownerfirst-1 --wait-default --wait-session-id "$rigSession" --wait-source slack:CRIGXXX01 --wait-since-utime "$(( rigNow - 120 ))" --wait-timeout 60
rigAssert "control: the wait returned both messages" \
	"$( awk 'NR == 1 { print ; exit ; }' "$rigOut" ):$( grep -c -e 'RIG-P-EARLIER' -e 'RIG-P-OWNER' "$rigOut" | LC_ALL=C tr -d ' ' )" "WAIT-RESULT: RECEIVED:2"
rigAssert "the owner's message stands first" \
	"$( awk '/RIG-P-OWNER/ && ! ownerAt { ownerAt = NR ; } /RIG-P-EARLIER/ && ! otherAt { otherAt = NR ; } END { print ( ownerAt && otherAt && ownerAt < otherAt ) ? "owner" : "other" ; }' "$rigOut" )" "owner"

echo "-- a newer message in a dismissed thread is delivered for the member to judge, and is not owed --"
for rigThreadCase in open dismissed ; do
	rigScene "thread$rigThreadCase"
	rigThread="slack:CRIGXXX01:$(( rigNow - 3600 )).000001"
	printf '{"ok":true,"messages":{"total":1,"paging":{"count":100,"total":1,"page":1,"pages":1},"matches":[{"ts":"%s.000001","user":"URIGOTHER","text":"@rig-member RIG-D-NEWER one more question","permalink":"https://rig.slack.com/archives/CRIGXXX01/p1?thread_ts=%s.000001&cid=CRIGXXX01","channel":{"id":"CRIGXXX01"}}]}}\n' "$(( rigNow - 60 ))" "$(( rigNow - 3600 ))" > "$rigDir/search.json"
	[ "$rigThreadCase" = open ] || { mkdir -p "$rigWs/.local/agents/schedule/owed" && printf '%s\t%s\tanswered in its thread\n' "$(( rigNow - 1800 ))" "$rigThread" > "$rigWs/.local/agents/schedule/owed/$rigMember.dismissed" ; } || rigRefuse "the dismissal could not be written"
	rigWait thread-1 --wait-default --wait-session-id "$rigSession" --wait-source "mentions:$rigMember" --wait-since-utime "$(( rigNow - 120 ))" --wait-timeout 60
	rigAssert "$rigThreadCase thread: the wait hands the newer message over, at the thread's address" \
		"$( awk 'NR == 1 { print ; exit ; }' "$rigOut" ):$( grep -F 'RIG-D-NEWER' "$rigOut" | grep -c -F "[reply-to: $rigThread]" )" "WAIT-RESULT: RECEIVED:1"
	if [ "$rigThreadCase" = open ] ; then
		rigAssert "control: in a thread not dismissed it is owed" "$( rigOwedHas "$rigThread" ):$( rigOwedCount )" "1:1"
	else
		rigAssert "in a dismissed thread it is not owed by itself" "$( rigOwedCount )" 0
	fi
done

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ OWED REPLIES WAIT NOTE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'OWED_REPLIES_WAIT_NOTE: OK (%d assertions, offline)\n' "$rigPassCount"
