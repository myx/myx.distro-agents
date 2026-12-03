#!/usr/bin/env bash
## Behavioural check on the session address that names a session by its id, `<session>:<member>` (S12.15): the
## resolver reads the session store, the send reaches that session's own thread, and its copy lands in that
## session's chat file addressed to the member the address names, so that session's run reads its dismissal from it.
## Held through the real resolver, the real SendMessage and the real Wait of the harness, over a Slack-shaped fake
## curl, as a run that cannot read its DM thread:
##   1. THE ADDRESS RESOLVES BY ITS SESSION ID. A first word the store holds gives that session's thread, and a
##      first word the store does not hold is refused with one line saying why and what to pass instead.
##   2. THE WATCH IS OVER THE STORE, NOT OVER A WORD. `session-current` and `magic-team` are no session address,
##      so the new reading never takes an address the grammar already answers.
##   3. THE COPY IS ADDRESSED TO THE MEMBER THE ADDRESS NAMES. A send to `<session>:<member>` posts once and writes
##      that session's chat file as a delivered block whose header names the member.
##   4. THAT SESSION'S RUN READS ITS DISMISSAL FROM THE COPY, from that file alone while its read of the thread from
##      Slack fails.
##   5. THE CONTROL. The same message sent to the bare thread `<channel>:<ts>` with no addressee is a block addressed
##      to nobody, and that run's Wait returns no dismissal. Red on the tree before this change: the copy of a session
##      address is addressed to nobody too, so 3 and 4 fail and 5 passes.
## Offline: a Slack-shaped fake curl is first on PATH, every workspace and HOME are folders of the rig's own, no model
## CLI is started.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigFixtures="$rigPackage/sh-test/check-fixtures"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "the harness is not at the origin this workspace resolves: $rigHarness"
[ -f "$rigHere/comms/AgentsTools.CommsResolveTarget.include" ] || rigRefuse "the resolver is not at the origin this workspace resolves"
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionAddressByIdCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp" 2> /dev/null' EXIT
rigBin="$rigTmp/bin" rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigScn="$rigTmp/scn" rigSkills="$rigTmp/skills"
rigLead="rig-lead" rigHelper="rig-helper" rigChannel="CRIGSES01"
mkdir -p "$rigBin" "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigHome/.agents/magic-team" "$rigScn" \
	"$rigSkills/$rigLead" "$rigSkills/$rigHelper"
for rigName in "$rigLead" "$rigHelper" ; do printf '%s\n' "$rigName" > "$rigSkills/$rigName/$rigName.basic.md" ; done
printf 'SLACK_CHANNEL_MAGIC_TEAM=%s\nSLACK_CHANNEL_HUMAN_OWNER=DRIGOWN01\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' "$rigChannel" > "$rigWs/.local/.agents/magic-team.agent.env"
cp "$rigFixtures/session-comms.curl.stub.sh" "$rigBin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigBin/curl"
for rigModel in claude codex ; do
	printf '#!/bin/sh\necho "%s $*" >> "%s/model-calls"\nexit 1\n' "$rigModel" "$rigTmp" > "$rigBin/$rigModel"
	chmod +x "$rigBin/$rigModel"
done
[ "$( PATH="$rigBin:$PATH" command -v curl )" = "$rigBin/curl" ] || rigRefuse "the fake curl is not first on its PATH"
rigPath="$rigBin:$PATH"
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
		printf '  PASS  %s\n' "$1"
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
## A session of the workspace: its folder, its thread, and the registry row a send looks the session up by.
rigSession(){ ## session, thread ts
	mkdir -p "$rigWs/.local/agents/sessions/$1"
	printf '%s:%s\n' "$rigChannel" "$2" > "$rigWs/.local/agents/sessions/$1/session.thread"
	printf '%s %s - rig-rig %s spawn-started 0 %s - %s:%s rig-rig\n' "$1" "$1" "$rigHelper" "$1" "$rigChannel" "$2" >> "$rigWs/.local/agents/spawned-sessions.registry"
}
## A run of a member that has been reading its session: its pointer at the start of the file.
rigReading(){ ## session, member
	( cd "$rigWs" && env -u MDAT_SESSION_THREAD -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID "MMDAPP=$rigWs" "MDLT_ORIGIN=$MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.include" || exit 9 ; AgentsToolsSessionChatPointerSet "$1" "read:$2" 0' _ "$1" "$2" ) 2> /dev/null || :
}
## One served call of a harness tool, as a run of a member in a session of the rig's workspace.
rigTool(){ ## output basename, tool, member, run id, session, thread ts, arguments json
	printf '%s' "$7" | ( cd "$rigWs" && env -u MDAT_SESSION_THREAD -u MDAT_CONVERSATION_THREADS -u MDAT_SESSION_ID -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT \
		"HOME=$rigHome" "PATH=$rigPath" "RIG_SCENARIO=$rigScn" "MMDAPP=$rigWs" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigSkills" "MDAT_DATA_ROOT=$rigTmp/data" \
		MDAT_SPAWN_SESSION_ID="$4" MDAT_SPAWN_AGENT="$3" MDAT_SESSION_ID="$5" MDAT_SESSION_THREAD="$rigChannel:$6" \
		MDAT_WAIT_REMIND=off MDAT_COMMS_READER=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 MDAT_HARNESS_WAIT_TIMEOUT=6 MDAT_WAIT_POLL_SECONDS=1 \
		bash "$rigHarness" --intern-tool "$2" ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err"
}
rigFirstLine(){ ## output basename
	LC_ALL=C awk 'NR == 1 { print ; exit ; }' "$rigTmp/$1.out" 2> /dev/null
}
## The header lines of a session's chat file: the block's, from the sender to its addressees.
rigHeaders(){ ## session
	LC_ALL=C awk '/ -> .*:$/ { print ; }' "$rigWs/.local/agents/sessions/$1/session.chat" 2> /dev/null
}
## One line of the resolver's own answer, as the send reads it: `rc=<n> <the line>`, or the whole answer joined.
rigResolve(){ ## address
	( cd "$rigWs" && env -u MDAT_SESSION_THREAD -u MDAT_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u CLAUDE_CODE_SESSION_ID \
		"HOME=$rigHome" "MDLT_ORIGIN=$MDLT_ORIGIN" "MMDAPP=$rigWs" MDAT_SPAWN_SESSION_ID=rig-lead-run \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsResolveTarget.include" || exit 9 ;
			rc=0 ; out="$( DistroAgentsToolsResolveTarget "$1" rig-lead )" || rc=$? ;
			printf "rc=%s %s" "$rc" "$( printf "%s" "$out" | LC_ALL=C tr "\n" "|" )"' _ "$1" ) 2> /dev/null
}
rigNow="$( date +%s )"
rigRootTs="$(( rigNow - 900 )).000100"
rigDutyTs="$(( rigNow - 800 )).000200"
rigPlainTs="$(( rigNow - 700 )).000300"
rigSession rig-root-sess "$rigRootTs"
rigSession rig-duty-sess "$rigDutyTs"
rigSession rig-plain-sess "$rigPlainTs"

## A send's own record is its own session's; the session it names is a different one, so the block a run there reads is the copy alone.
rigSend(){ ## output basename, target, session, thread ts
	rigTool "$1" SendMessage "$rigLead" rig-lead-run rig-root-sess "$rigRootTs" "{\"to\":\"$2\",\"message\":\"DISMISSED\"}"
}

echo "-- 1. the address resolves by its session id --"
rigAssert "a session the store holds gives its thread" "$( rigResolve "rig-duty-sess:$rigHelper" )" "rc=0 CHANNEL=$rigChannel|THREAD_TS=$rigDutyTs|SESSION_ID=rig-duty-sess"
rigAssert "a session the store does not hold names nowhere, and says what to pass instead" \
	"$( rigResolve "rig-nosuch-sess:$rigHelper" | LC_ALL=C grep -c "^rc=3 .*is not a Slack id" )" "1"

echo "-- 2. the watch is over the store, not over a word --"
rigAssert "control: the team's own name is no session address" "$( rigResolve "magic-team:$rigDutyTs" | LC_ALL=C grep -c '^rc=0 CHANNEL=' )" "1"
rigAssert "control: a session id that names nothing is read as the channel grammar, which refuses it" "$( rigResolve "rig-nosuch-sess" | LC_ALL=C grep -c '^rc=[23] ' )" "1"

echo "-- 3. the copy is addressed to the member the address names --"
rigReading rig-duty-sess "$rigHelper"
rigSend send-duty "rig-duty-sess:$rigHelper"
rigAssert "the send posts once" "$( cat "$rigScn/posts" 2> /dev/null || printf 0 )" "1"
rigAssert "the session's chat file holds the block, from the sender to the member the address named" \
	"$( rigHeaders rig-duty-sess | LC_ALL=C grep -c "^[^ ]* $rigLead -> $rigHelper:$" )" "1"
rigAssert "and it is a delivered block" \
	"$( LC_ALL=C awk -F'\t' '$4 == "delivered" { c++ ; } END { print c + 0 ; }' "$rigWs/.local/agents/sessions/rig-duty-sess/session.chat.index" 2> /dev/null )" "1"

echo "-- 4. that session's run reads its dismissal from the copy --"
rigTool wait-duty Wait "$rigHelper" rig-duty-run rig-duty-sess "$rigDutyTs" "{\"timeout\":\"6\",\"mode\":\"default\",\"sources\":\"slack:$rigChannel:$rigDutyTs:conversation\"}"
rigAssert "the Wait returns DISMISSED" "$( rigFirstLine wait-duty )" "WAIT-RESULT: DISMISSED"
rigAssert "control: Slack holds that thread for no reader, so the file alone carried it" "$( [ -f "$rigScn/replies.$rigChannel.$rigDutyTs.json" ] && printf held || printf none )" "none"

echo "-- 5. the control: the bare thread, with no addressee, dismisses nobody --"
rigReading rig-plain-sess "$rigHelper"
rigSend send-plain "$rigChannel:$rigPlainTs"
rigAssert "the block of a bare thread addresses nobody" \
	"$( rigHeaders rig-plain-sess | LC_ALL=C grep -c "^[^ ]* $rigLead -> all:$" )" "1"
rigTool wait-plain Wait "$rigHelper" rig-plain-run rig-plain-sess "$rigPlainTs" "{\"timeout\":\"5\",\"mode\":\"default\",\"sources\":\"slack:$rigChannel:$rigPlainTs:conversation\"}"
rigAssert "so its Wait returns no dismissal, as it always did" "$( rigFirstLine wait-plain | LC_ALL=C grep -c '^WAIT-RESULT: DISMISSED' )" "0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION ADDRESS BY ID CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_ADDRESS_BY_ID: OK (%d assertions, offline)\n' "$rigPassCount"
