#!/usr/bin/env bash
## Behavioural check on the request thread of a duty start (`AgentsToolsDispatcherScheduleWorkDuty` in AgentsTools.DispatcherSchedule.decl.include), run rather than read: a duty
## started for a person's message opens its thread under that message. The request is the thread the header of the newest Slack message in the member's inbox
## names, so a message written in a thread of the team channel, a direct message and a mention all carry it. The roster, the flags, the pace and the spawner are
## stand-ins, and the spawner records its argument list, so what is measured is the start itself and never the roster. Every row is an assertion. Held:
##   1. The newest Slack message of the inbox gives `--conversation <channel>:<thread root>`, ahead of the member.
##   2. A message the team posted itself (a `[sender: ` line), an email one and one already handled are passed over for the next older person's.
##   3. A start with no Slack message in the inbox passes no flag: the arguments are the old ones, byte for byte.
##   4. A header that names no thread passes no flag and says so on stderr.
##   5. A message older than three owed periods, or not newer than the tag pointer, passes no flag and says so. The start is still made.
##   6. A message in a thread another owns is passed over for the next older one, and said: an open question's own thread, or another session's.
##      A question asked into a person's thread, another thread of the question's conversation and the duty's own kept session still give the request.
##   7. A message written by one of the team's own accounts, the bot's or a member's, is passed over with no `[sender: ` line and no open question.
##      The human-owner's own message still gives the request.
## Offline: no clock is faked, no workspace is read, and the spawner is a recorder.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include" ] || rigRefuse "the schedule's include is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTagAddressCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigData="$rigTmp/data" rigMembers="$rigTmp/members" rigSpawned="$rigTmp/spawned"
## The owner's writers read these: the workspace is the rig's own root, which the stand-in pass below takes as its MMDAPP too.
rigWs="$rigTmp" rigHome="$rigTmp/home"
## The mark runs as the member and finds its folder in the rig's skillset root: the two things it refuses without.
rigSkills="$rigMembers" rigAs=keeper-rig-one
mkdir -p "$rigMembers/keeper-rig-one" "$rigSpawned" "$rigTmp/home" || exit 1
printf "status: active\n" > "$rigMembers/keeper-rig-one/SKILL.md" ; printf '# armed\n' > "$rigMembers/keeper-rig-one/keeper-rig-one.armed.md"
rigBoardStates "$rigData" pending || exit 1
rigInboxReady "$rigData" keeper-rig-one || exit 1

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
rigNote(){ ## item name, header lines (may be empty), body text -- one inbox item, written by the inbox's own writer
	{ printf -- '---\ntype: note\n' ; [ -z "$2" ] || printf '%s\n' "$2" ; printf -- '---\n\n%s\n' "$3" ; } | rigStoreItem "$rigData" inbox keeper-rig-one "$1"
}
rigClear(){ rm -f "$rigData/inboxes/keeper-rig-one/incoming"/*.md "$rigData/inboxes/keeper-rig-one/processed"/*.md 2> /dev/null ; }
rigRun(){ ## -- the spawner's argument list of the one start the pass made, or `none`; stderr in $rigTmp/stderr
	: > "$rigTmp/calls" ; : > "$rigTmp/stderr"
	env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_POINTER="${rigPointer:-0}" RIG_CALLS="$rigTmp/calls" RIG_MEMBERS="$rigMembers" RIG_DATA="$rigData" RIG_SPAWNED="$rigSpawned" \
		bash -c '
			MMDAPP="${RIG_DATA%/data}" ; export MMDAPP
			MDAT_DATA_ROOT="$RIG_DATA" ; export MDAT_DATA_ROOT
			MDAT_WORKSPACE_MODE=team-rig ; export MDAT_WORKSPACE_MODE
			set +e +u
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.ScheduleFlags.decl.include"
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamRegistry.decl.include"
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include" > /dev/null 2>&1
			AgentsToolsScheduleFlagsCurrentFlags(){ printf "worktime: yes\nweekend: no\nholidays: no\nemergency: no\novertime: no\nlearning: no\nsupervised: no\n" ; return 0 ; }
			AgentsToolsScheduleFlagsPaceText(){ printf "pace: 1 of 9 calls in 30 minutes -- under 7000, a duty start is allowed\n" ; return 0 ; }
			AgentsToolsScheduleFlagsPaceAllows(){ return 0 ; }
			AgentsToolsDispatcherScheduleDutyStaleClose(){ return 0 ; }
			AgentsToolsDispatcherScheduleTeamTags(){ return 0 ; }
			AgentsToolsDispatcherScheduleDmTags(){ return 0 ; }
			AgentsToolsDispatcherScheduleTagNews(){ return 1 ; }
			AgentsToolsDispatcherScheduleTagPointer(){ printf "%s\n" "$RIG_POINTER" ; }
			AgentsToolsTeamRegistryDirectoryText(){ printf "keeper-rig-one\t%s/keeper-rig-one\n" "$RIG_MEMBERS" ; }
			AgentsToolsDispatcherScheduleSpawn(){ printf "%s\n" "$*" >> "$RIG_CALLS" ; return 0 ; }
			AgentsToolsDispatcherScheduleTagCarry(){ return 0 ; }
			AgentsToolsDispatcherScheduleDemand(){ return 0 ; }
			AgentsToolsDispatcherScheduleDutyRestartDue(){ return 1 ; }
			AgentsToolsDispatcherScheduleWorkDutyRecord(){ return 1 ; }
			AgentsToolsDispatcherScheduleDutyLifetime(){ return 0 ; }
			AgentsToolsDispatcherScheduleWorkDuty
		' > /dev/null 2>> "$rigTmp/stderr"
	if [ -s "$rigTmp/calls" ] ; then head -1 "$rigTmp/calls" ; else printf 'none' ; fi
}
rigThread(){ ## the argument list -- the word after --conversation, or `-`
	printf '%s\n' "$1" | awk '{ for ( fieldAt = 1 ; fieldAt < NF ; fieldAt++ ) if ( $fieldAt == "--conversation" ) { print $( fieldAt + 1 ) ; foundFlag = 1 ; exit ; } ; } END { if ( ! foundFlag ) print "-" ; }'
}
rigBefore(){ ## the argument list -- the two words just before the member
	printf '%s\n' "$1" | awk '{ print $(NF-2), $(NF-1), $NF ; }'
}
rigOld="work-duty.keeper-rig-one --session-thread:event-track --routine"
rigAsk(){ ## to, channel, question ts, thread ts -- one open question, by the asks concern's own writer
	printf 'Rig question?\n' | ( cd "$rigWs" && env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigHome" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_WORKSPACE_MODE=team-rig MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-pending-reply-open keeper-rig-one --to "$1" --session-id rig-asking-session --channel "$2" --question-ts "$3" --thread-ts "$4" ) > /dev/null 2>&1
	grep -q -x -F "thread-ts: $4" "$rigWs/.local/agents/pending"/*.md 2> /dev/null || rigRefuse "the question record of $2:$4 was not written"
}
rigNowEpoch="$( date +%s )" ; rigEA="$(( rigNowEpoch - 300 ))" ; rigEB="$(( rigNowEpoch - 200 ))" ; rigPointer=0

echo "-- 1. the newest Slack message gives the request --"
rigClear
rigNote "note-20261124T0800Z-slack-$rigEA.000100.md" 'communication-channel-id: slack:CRIGREQ01:1700000000.000100' "an older question"
rigNote "note-20261124T0900Z-slack-$rigEB.000200.md" 'communication-channel-id: slack:CRIGREQ02:1700000000.000050' "a reply in a thread of the team channel"
rigLine="$( rigRun )"
rigAssert "the start is made, and the newest message's thread root is passed, ahead of the member" "$( rigThread "$rigLine" ):$( rigBefore "$rigLine" )" "CRIGREQ02:1700000000.000050:--conversation CRIGREQ02:1700000000.000050 keeper-rig-one"
rigAssert "the start is of the duty, in the event-track mode, as it always was" "$( printf '%s\n' "$rigLine" | LC_ALL=C cut -c1-${#rigOld} )" "$rigOld"

echo "-- 2. what is not a person's Slack message is passed over --"
rigClear
rigNote "note-20261124T0800Z-slack-$rigEA.000100.md" 'communication-channel-id: slack:CRIGREQ01:1700000000.000100' "a person's question"
rigNote "note-20261124T0900Z-slack-$rigEB.000200.md" 'communication-channel-id: slack:CRIGREQ02:1700000000.000200' "[sender: keeper-rig-two] the team's own post"
rigLine="$( rigRun )"
rigAssert "a message the team posted itself is passed over for the person's older one" "$( rigThread "$rigLine" )" "CRIGREQ01:1700000000.000100"
rigClear
rigNote "note-20261124T0800Z-slack-$rigEA.000100.md" 'communication-channel-id: slack:CRIGREQ01:1700000000.000100' "a person's question"
rigNote "note-20261124T0900Z-slack-$rigEB.000200.md" 'communication-channel-id: email:rig@example.invalid' "an email one"
rigLine="$( rigRun )"
rigAssert "an email one is passed over as well" "$( rigThread "$rigLine" )" "CRIGREQ01:1700000000.000100"
rigClear
rigNote "note-20261124T0800Z-slack-$rigEA.000100.md" 'communication-channel-id: slack:CRIGREQ01:1700000000.000100' "a person's question"
printf -- '---\ntype: note\ncommunication-channel-id: slack:CRIGREQ02:1700000000.000200\n---\n\nhandled\n' | rigOwnerInboxPutHandled keeper-rig-one "note-20261124T0900Z-slack-$rigEB.000200.md" 20261124T0910Z
rigAssert "the handled item stands in processed and not in incoming" "$( [ -f "$rigData/inboxes/keeper-rig-one/processed/note-20261124T0900Z-slack-$rigEB.000200.md" ] && [ ! -f "$rigData/inboxes/keeper-rig-one/incoming/note-20261124T0900Z-slack-$rigEB.000200.md" ] && printf yes || printf no )" "yes"
rigLine="$( rigRun )"
rigAssert "a message already handled is not read" "$( rigThread "$rigLine" )" "CRIGREQ01:1700000000.000100"

echo "-- 3. no Slack message: the old arguments --"
rigClear
rigNote note-20261124T0800Z-rig-work.md '' "plain work"
rigLine="$( rigRun )"
rigAssert "the start passes no conversation" "$( rigThread "$rigLine" )" "-"
rigAssert "and its words are the old ones: the key, the thread mode, the routine, the routine's name and the member" "$( printf '%s\n' "$rigLine" | awk '{ print NF, $1, $2, $3, $NF ; }' )" "5 work-duty.keeper-rig-one --session-thread:event-track --routine keeper-rig-one"
rigAssert "and says nothing on stderr about a request" "$( grep -c 'conversation' "$rigTmp/stderr" || : )" "0"

echo "-- 4. a header with no thread --"
rigClear
rigNote "note-20261124T0900Z-slack-$rigEB.000200.md" 'communication-channel-id: slack:CRIGREQ01' "a message with no thread"
rigLine="$( rigRun )"
rigAssert "no conversation is passed" "$( rigThread "$rigLine" )" "-"
rigAssert "and the start says so, naming the member and the place" "$( grep -c 'the newest Slack message of keeper-rig-one names CRIGREQ01, which is no <channel>:<thread ts>' "$rigTmp/stderr" || : )" "1"

echo "-- 5. a message too old, or already handed, gives no request --"
rigClear
rigEOld="$(( rigNowEpoch - 90000 ))"
rigNote "note-20261123T0100Z-slack-$rigEOld.000100.md" 'communication-channel-id: slack:CRIGREQ01:1700000000.000100' "a question from a day ago"
rigLine="$( rigRun )"
rigAssert "an item older than three owed periods: the start is made with no conversation, and says why" \
	"$( rigThread "$rigLine" ):$( [ "$rigLine" != none ] && printf started || printf none ):$( grep -c 'is not newer than the tag pointer or is older than' "$rigTmp/stderr" || : )" "-:started:1"
rigClear
rigNote "note-20261124T0800Z-slack-$rigEA.000100.md" 'communication-channel-id: slack:CRIGREQ01:1700000000.000100' "a question the tag pointer has passed"
rigPointer="$rigEA"
rigLine="$( rigRun )"
rigAssert "an item not newer than the tag pointer: the start is made with no conversation, and says why" \
	"$( rigThread "$rigLine" ):$( [ "$rigLine" != none ] && printf started || printf none ):$( grep -c 'is not newer than the tag pointer or is older than' "$rigTmp/stderr" || : )" "-:started:1"
rigPointer=0

echo "-- 6. a message in a thread another owns gives no request --"
rigClear
rigAsk human-owner DRIGOWN01 1700000000.000300 1700000000.000300
rigNote "note-20261124T0800Z-slack-$rigEA.000100.md" 'communication-channel-id: slack:CRIGREQ01:1700000000.000100' "a person's question"
rigNote "note-20261124T0900Z-slack-$rigEB.000200.md" 'communication-channel-id: slack:DRIGOWN01:1700000000.000300' "an answer in the thread of an open question"
rigLine="$( rigRun )"
rigAssert "a reply in an open question's own thread is passed over for the older person's message" "$( rigThread "$rigLine" )" "CRIGREQ01:1700000000.000100"
rigAssert "and the start says so, naming the thread" "$( awk 'index( $0, "stands in the thread of an open question, DRIGOWN01:1700000000.000300" ) { saidCount++ ; } END { print saidCount + 0 ; }' "$rigTmp/stderr" )" "1"
rigClear
rigNote "note-20261124T0900Z-slack-$rigEB.000200.md" 'communication-channel-id: slack:DRIGOWN01:1700000000.000999' "a new message in the same conversation"
rigLine="$( rigRun )"
rigAssert "another thread of the question's conversation is still the request" "$( rigThread "$rigLine" )" "DRIGOWN01:1700000000.000999"
rigClear
rigAsk CRIGREQ02:1700000000.000050 CRIGREQ02 1700000000.000060 1700000000.000050
rigNote "note-20261124T0900Z-slack-$rigEB.000200.md" 'communication-channel-id: slack:CRIGREQ02:1700000000.000050' "a person's thread a question was asked into"
rigLine="$( rigRun )"
rigAssert "a person's thread a question was asked into is still the request" "$( rigThread "$rigLine" )" "CRIGREQ02:1700000000.000050"
rm -rf "$rigWs/.local/agents/pending"
rigClear
printf '%s\n' '---' 'session-id: rig-other-session' 'spawn-id: rig-other-session' 'parent-spawn-id: none' 'tracking-name: rig-other-session' \
	"host: $( hostname -s )" 'workspace: ws' 'owner: keeper-rig-two' 'status: spawn-failed' 'session-thread: CRIGSES01:1700000000.000400' '---' \
	| rigOwnerSpawnPut rig-other-session || rigRefuse "the record of rig-other-session was not written"
rigNote "note-20261124T0800Z-slack-$rigEA.000100.md" 'communication-channel-id: slack:CRIGREQ01:1700000000.000100' "a person's question"
rigNote "note-20261124T0900Z-slack-$rigEB.000200.md" 'communication-channel-id: slack:CRIGSES01:1700000000.000400' "a reply in another session's thread"
rigLine="$( rigRun )"
rigAssert "a reply in another session's thread is passed over for the older person's message" "$( rigThread "$rigLine" )" "CRIGREQ01:1700000000.000100"
rigAssert "and the start says so, naming the session" "$( awk 'index( $0, "stands in the thread of session rig-other-session, CRIGSES01:1700000000.000400" ) { saidCount++ ; } END { print saidCount + 0 ; }' "$rigTmp/stderr" )" "1"
mkdir -p "$rigWs/.local/agents/schedule/duty-session"
printf 'rig-other-session\n' > "$rigWs/.local/agents/schedule/duty-session/keeper-rig-one"
rigLine="$( rigRun )"
rigAssert "the thread of the duty's own kept session is still the request" "$( rigThread "$rigLine" )" "CRIGSES01:1700000000.000400"
rm -rf "$rigWs/.local/agents/schedule/duty-session"

echo "-- 7. a message by one of the team's own accounts gives no request --"
mkdir -p "$rigWs/.local/cache/comms/slack" "$rigWs/.local/agents/cache"
printf '%s URIGBOT01\n' "$rigNowEpoch" > "$rigWs/.local/cache/comms/slack/.user-id-magic-team.txt"
printf 'generation 1\nkeeper-rig-two=URIGMEM02=keeper-rig-two=-=-=-\nhuman-owner=URIGOWNER=owner=-=-=-\n' > "$rigWs/.local/agents/cache/slack-identities.cache"
for rigAuthorRow in "URIGBOT01:the bot's own post:CRIGREQ01:1700000000.000100" "URIGMEM02:a member's own post:CRIGREQ01:1700000000.000100" "URIGOWNER:the human-owner's message:CRIGAUT01:1700000000.000500" ; do
	rigClear
	rigNote "note-20261124T0800Z-slack-$rigEA.000100.md" 'communication-channel-id: slack:CRIGREQ01:1700000000.000100' "$( printf 'author: UPERSON01\n\na question from a person' )"
	rigNote "note-20261124T0900Z-slack-$rigEB.000200.md" 'communication-channel-id: slack:CRIGAUT01:1700000000.000500' "$( printf 'author: %s\n\na post with no sender line' "${rigAuthorRow%%:*}" )"
	rigLine="$( rigRun )"
	rigAuthorWant="${rigAuthorRow#*:}" ; rigAuthorWant="${rigAuthorWant#*:}"
	rigAssert "the newest message is $( printf '%s' "${rigAuthorRow#*:}" | LC_ALL=C cut -d: -f1 ): the request is the right one" "$( rigThread "$rigLine" )" "$rigAuthorWant"
done
rm -f "$rigWs/.local/cache/comms/slack/.user-id-magic-team.txt" "$rigWs/.local/agents/cache/slack-identities.cache"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ TAG ADDRESS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'TAG_ADDRESS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
