#!/usr/bin/env bash
## Behavioural check, member workspace: the spawn proxy and the harness tools start an invited member in the workspace it was called from.
## Offline: stub curl and console over a fixture machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.include.sh" || exit 1

echo "-- 9. the spawn proxy starts an invited member's session in the workspace it was called from --"
rigWorld
rigSumThere="$( rigTreeSum ws-there )"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "the session is launched by the console of the workspace it was called from, with MMDAPP that workspace" "$rigRc $( rigLaunched )" "0 HERE=ws-here"
rigAssert "and is given no member set root: the console resolves it at its entry" "$( rigRoots HERE )" "keeper-there=unset"
rigBorrowedLine="# DistroAgentsTools --intern-op-agent-spawn-proxy: member 'keeper-there' holds no settings of its own in $rigTmp/work/ws-here for SLACK_* -- each is read from $rigTmp/work/ws-there, the workspace it is set up in"
rigAssert "the start says which of the member's settings are read from the workspace it is set up in, once" "$( rigHolding "$rigTmp/err" "$rigBorrowedLine" )" 1
rigAssert "the task text reaches that console"                              "$( grep -c -x 'RIG-TASK-TEXT' "$rigTmp/brief.HERE" 2> /dev/null || : )" 1
rigAssert "the spawn record is in the workspace it was called from, none in the member's" "$( rigSpawnedCount ws-here ) $( rigSpawnedCount ws-there )" "1 0"
rigAssert "its session thread is opened in the Slack of the workspace it was called from, by that team's bot" "$( rigTokens )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'token-THERE' )" "rig-bot-token-HERE CHERE0001 0"
rigAssert "the member's own workspace is left as it was: no record, no sandbox, no registry, no send log, no temp" "$( rigTreeSum ws-there )" "$rigSumThere"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-there )" )
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigPre=()
rigAssert "a start made inside that member's own session does not say it again" "$rigRc $( rigHolding "$rigTmp/err" "$rigBorrowedLine" )" "0 0"
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "control: a member set up here is launched here, given no member set root, as before" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-here=unset"
rigSpawnIn ws-here keeper-unknown ; rigRc=$?
rigAssert "a member the index does not know is launched here, given no member set root, as before" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-unknown=unset"
rigSpawnIn ws-rig keeper-there ; rigRc=$?
rigAssert "from a workspace the index has no row for: launched there, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots RIG )" "0 RIG=ws-rig keeper-there=unset"
rigSpawnIn ws-here keeper-multi ; rigRc=$?
rigAssert "a member set up in two others: launched here, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-multi=unset"
rigSpawnIn ws-there keeper-here ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here is launched in ws-there, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots THERE )" "0 THERE=ws-there keeper-here=unset"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSpawnIn ws-here keeper-nowhere ; rigRc=$?
rigAssert "(a) a known member in no tracked workspace: rc 1, nothing launched, no record, named error" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-agent-spawn-proxy: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done." )" "1 [] 0 1"
mkdir -p "$rigTmp/work/ws-nolist" ; rigListAdd "$rigTmp/work/ws-nolist"
rigSpawnIn ws-here keeper-nowhere ; rigRc=$?
rigAssert "(c) its workspace tracked and on the machine, but the member not set up in it: rc 1, nothing launched, no record, the error names what is missing and where it was looked for" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-agent-spawn-proxy: member 'keeper-nowhere' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: its skillset cannot be read -- nothing was done. Looked for its member directory at $( rigView ws-nolist )/keeper-nowhere, in $rigTmp/work/ws-nolist, the workspace" )" "1 [] 0 1"
rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere
rigSpawnIn ws-here keeper-nowhere ; rigRc=$?
rigAssert "(a) (c) accepted sibling: tracked, on the machine and set up there, the same member is launched here, given no member set root, which needs no console of its own" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-nowhere=unset"
rigSpawnIn ws-here keeper-gone ; rigRc=$?
rigAssert "(b) its workspace missing on the machine: rc 1, nothing launched, named error" "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-agent-spawn-proxy: the workspace of member 'keeper-gone' is not present on this machine: $rigTmp/work/gone/ws-gone -- nothing was done." )" "1 [] 1"
rigMemberAt gone/ws-gone magic-team ; rigMemberAt gone/ws-gone keeper-gone
rigSpawnIn ws-here keeper-gone ; rigRc=$?
rigAssert "(b) accepted sibling: with its workspace there and the member set up in it, the same member is launched here" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-gone=unset"
rm -f "$( rigView ws-there )/magic-team"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "(d) the view of its workspace lacks the team's own folder: rc 1, nothing launched, no record, the error names what is missing and where it was looked for" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-agent-spawn-proxy: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: the team's own folder cannot be read where its skillset is -- nothing was done. Looked for the team's directory at $( rigView ws-there )/magic-team, in $rigTmp/work/ws-there, the workspace" )" "1 [] 0 1"
rigMemberAt ws-there magic-team
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "(d) accepted sibling: with the team's folder there again, the same spawn is launched" "$rigRc $( rigLaunched )" "0 HERE=ws-here"
chmod -x "$rigTmp/work/ws-here/DistroAgentsConsole.sh"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "the console check is made at the workspace it was called from: not executable there is refused, naming that path" "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" "DistroAgentsConsole.sh is not executable at $rigTmp/work/ws-here" )" "1 [] 1"
chmod +x "$rigTmp/work/ws-here/DistroAgentsConsole.sh"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "accepted sibling: executable again, the same spawn is launched"  "$rigRc $( rigLaunched )" "0 HERE=ws-here"
rm -f "$rigTmp/work/ws-there/DistroAgentsConsole.sh"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "the console of the workspace the member is set up in is not needed: nothing is started there" "$rigRc $( rigLaunched )" "0 HERE=ws-here"
rigConsole ws-there THERE
rigSpawnedBefore="$( rigSpawnedCount ws-here )" ; rigSpawnedBeforeThere="$( rigSpawnedCount ws-there )"
rigSpawnIn ws-here client-nrt ; rigRc=$?
rigAssert "a client-* member is invited like any other: launched by the console of the workspace it was called from, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here client-nrt=unset"
rigAssert "its session thread is opened in the Slack of the workspace it was called from, by that team's bot" "$( rigTokens )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'token-THERE' )" "rig-bot-token-HERE CHERE0001 0"
rigAssert "and its record is in the workspace it was called from, none in the workspace it is set up in" "$(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $(( $( rigSpawnedCount ws-there ) - rigSpawnedBeforeThere ))" "1 0"

echo "-- 9b. a handback retry is resumed exactly as the launch was: the workspace it was called from, its session, its CLI, its member set root --"
rigWorld
## Records each start; hands back only on the proxy's retry, and mentions --cli) so a CLI service is accepted.
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.console-resumed.stub.sh" "$rigTmp/work/ws-here/DistroAgentsConsole.sh" || rigRefuse "could not install the resumed-only console"
rm -f "$rigTmp"/start.*
## Without --wait, since only that form keeps the output file the retry reads.
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-there --spawn-cli-service rig-service --dispatch-doc:none --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigRetryLeft=30
while [ ! -s "$rigTmp/start.true" ] && [ "$rigRetryLeft" -gt 0 ] ; do sleep 1 ; rigRetryLeft=$(( rigRetryLeft - 1 )) ; done
rigAssert "a launch with no handback is retried once"                     "$rigRc $( ls "$rigTmp" | grep -c '^start\.' || : )" "0 2"
rigAssert "the retry gets the launch's own workspace, session id, session thread, CLI args and member set root" "$(< "$rigTmp/start.true" )" "$(< "$rigTmp/start.launch" )"
rigAssert "which are the workspace it was called from, the asked-for CLI and no member set root" "$( LC_ALL=C cut -d'|' -f1,4,5 "$rigTmp/start.true" 2> /dev/null | LC_ALL=C sed "s|$rigTmp/work/||g" )" "ws-here|--cli rig-service --non-interactive|unset"
rigAssert "with a session id and a session thread carried, not empty"   "$( awk -F'|' '{ print ( $2 != "" && $3 != "" ) ? "carried" : "empty" ; }' "$rigTmp/start.true" 2> /dev/null )" carried
rm -f "$rigTmp"/start.*
rigConsole ws-here HERE

echo "-- 9c. the handback retry never resumes a closed session: it runs before the close, and not at all once the session is closed --"
rigWorld
## RIG_CLOSE closes the session on its launch: record closed elsewhere, Wait DISMISSED, or an ordered ENDING.
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.console-closing.stub.sh" "$rigTmp/work/ws-here/DistroAgentsConsole.sh" || rigRefuse "could not install the closing console"
chmod +x "$rigTmp/work/ws-here/DistroAgentsConsole.sh"
rigRetrySpawn open ; rigRc=$?
rigAssert "control: an open session with no handback is retried once, and the retry runs while its record still says started" "$rigRc $( rigStarts )" "0 launch=spawn-started true=spawn-started"
rigAssert "control: the close comes after the retry, which handed back, so nothing says a handback is missing: no box, and no message in the session thread" "$( [ ! -s "$rigTmp/record.path" ] || sed -n '/^status: / { s///p ; q ; }' "$(< "$rigTmp/record.path" )" 2> /dev/null ) $( rigHolding "$rigTmp/bodies" 'none posted' ) $( rigHolding "$rigTmp/bodies" 'posted no handback' )" "spawn-succeeded 0 0"
rigAssert "the record it closes is the calling workspace's own"           "$( LC_ALL=C sed "s|$rigTmp/work/||" "$rigTmp/record.path" 2> /dev/null | LC_ALL=C cut -d/ -f1-4 )" "ws-here/.local/agents/spawned"
for rigCloseMode in record dismissed ending ; do
	rigRetrySpawn "$rigCloseMode" ; rigRc=$?
	case "$rigCloseMode" in
		record) rigCloseWhat="its record closed by another closer" rigClosedStatus=spawn-ended-without-close ;;
		dismissed) rigCloseWhat="its Wait returned DISMISSED" rigClosedStatus=spawn-succeeded ;;
		ending) rigCloseWhat="an ordered ENDING recorded" rigClosedStatus=spawn-succeeded ;;
	esac
	[ "$rigCloseMode" = record ] || rigAssert "control ($rigCloseMode): the session had a transcript to record its ending in" "$( cat "$rigTmp/transcript.seen" 2> /dev/null || printf no )" yes
	rigAssert "a closed session ($rigCloseWhat) is not resumed: launched once, never retried" "$rigRc $( rigStarts )" "0 launch=spawn-started true=none"
	## This workspace has no event-track conversation, so no tracking box is made: the session thread is told, in a message.
	rigAssert "instead ($rigCloseMode): the session thread is told the handback is missing, the reason is logged, and the close still runs" "$( [ "$( rigHolding "$rigTmp/bodies" 'posted no handback' )" -gt 0 ] && printf told || printf silent ) $( rigHolding "$rigTmp/bodies" 'none posted' ) $( rigHolding "$( sed -n '/^OUTPUT_FILE=/ { s///p ; q ; }' "$rigTmp/out" )" 'no handback retry for spawn' ) $( [ ! -s "$rigTmp/record.path" ] || sed -n '/^status: / { s///p ; q ; }' "$(< "$rigTmp/record.path" )" 2> /dev/null )" "told 0 1 $rigClosedStatus"
done
rm -f "$rigTmp"/start.* "$rigTmp/record.path" "$rigTmp/transcript.seen"
rigConsole ws-here HERE

echo "-- 9d. the three workspaces of a run are on its record, its dispatch item and its start post --"
rigWorld
## A start post goes out only where the workspace has a tracking conversation: set for this section alone.
printf 'SLACK_CHANNEL_EVENT_TRACK=CTRACK0001\n' >> "$rigTmp/work/ws-here/.local/.agents/magic-team.agent.env"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "an invited member's record: executed and paid by the workspace it was called from, its member's the one it is set up in, each line once" "$rigRc $( rigThree "$( rigRecordOf ws-here keeper-there )" )" "0 ws-here/ws-here/ws-there 1/1/1"
rigAssert "and the record's own workspace is still the one it is kept in" "$( sed -n 's/^workspace: //p' "$( rigRecordOf ws-here keeper-there )" )" "ws-here"
rigAssert "its start post says the member's workspace, after where it runs, and no paying workspace, which is the one it runs from" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date> · member's: ws-there"
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "control: a member set up here has all three one workspace, and they are written all the same" "$rigRc $( rigThree "$( rigRecordOf ws-here keeper-here )" )" "0 ws-here/ws-here/ws-here 1/1/1"
rigAssert "and its start post says its workspace once: neither the member's nor a paying one" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date>"
rigSpawnIn ws-here keeper-multi ; rigRc=$?
rigAssert "a member set up in two others: its member's workspace is the one its skillset is read from" "$rigRc $( rigThree "$( rigRecordOf ws-here keeper-multi )" )" "0 ws-here/ws-here/ws-third 1/1/1"
rigSpawnIn ws-there keeper-here ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here" "$rigRc $( rigThree "$( rigRecordOf ws-there keeper-here )" )" "0 ws-there/ws-there/ws-here 1/1/1"
rigSpawnDocIn ws-here keeper-there --dispatch-doc:create ; rigRc=$?
rigAssert "the dispatch item a spawn creates carries the same three" "$rigRc $( rigThree "$( find "$rigTmp/work/ws-here/.local/agents/team-data-root/board" -name 'dispatch-*.md' 2> /dev/null | tail -n 1 )" )" "0 ws-here/ws-here/ws-there 1/1/1"
printf -- '---\ntype: task\n---\n\nRIG-BOARD-ITEM-TEXT\n' | rigOwnerWs="$rigTmp/work/ws-here" rigOwnerData="$rigTmp/work/ws-here/.local/agents/team-data-root" rigOwnerBoardPut backlog task-rig-three.md
rigSpawnDocIn ws-here keeper-there --from-board task-rig-three.md --dispatch-doc:reuse ; rigRc=$?
rigAssert "a tracking item a spawn reuses is given them at its start mark, its own text kept" "$rigRc $( rigThree "$rigTmp/work/ws-here/.local/agents/team-data-root/board/backlog/task-rig-three.md" ) $( rigHolding "$rigTmp/work/ws-here/.local/agents/team-data-root/board/backlog/task-rig-three.md" 'RIG-BOARD-ITEM-TEXT' )" "0 ws-here/ws-here/ws-there 1/1/1 1"
rigSpawnDocIn ws-here keeper-there --from-board task-rig-three.md --dispatch-doc:reuse ; rigRc=$?
rigAssert "and a second spawn on the same item writes each once more over the first, never a second line" "$rigRc $( rigThree "$rigTmp/work/ws-here/.local/agents/team-data-root/board/backlog/task-rig-three.md" )" "0 ws-here/ws-here/ws-there 1/1/1"
rigAssert "control: a record with none of the three is told apart" "$( printf 'owner: rig\n' > "$rigTmp/three.none" ; rigThree "$rigTmp/three.none" )" "// 0/0/0"

echo "-- 11. the harness tools that name a member --"
rigSettle
rigWorld
## An invited member's session runs where it was called from, on the member's own workspace view.
rigToolIn ws-here "$( rigView ws-there )" keeper-there SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "SendMessage as an invited member: its own identity, in the team's channel of the workspace its session runs in, and run there" "$( rigTokens )$( rigChannel ) $( rigEnvOf chat.postMessage MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-user-token-KTHERE CHERE0001 ws-here'
rigToolIn ws-here "$( rigView ws-third )" keeper-multi SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "SendMessage as an invited member with no identity of its own in either workspace: the team bot and channel of the workspace its session runs in" "$( rigTokens )$( rigChannel ) $( rigEnvOf chat.postMessage MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-bot-token-HERE CHERE0001 ws-here'
rigToolIn ws-here "$( rigView ws-here )" keeper-here SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "control: SendMessage as a member set up in the current workspace: its own token and channel" "$( rigTokens )$( rigChannel )" 'rig-user-token-KHERE CHERE0001'
rigToolIn ws-here "$( rigView ws-there )" keeper-there Wait '{"sources":"slack:magic-team","timeout":0}'
rigAssert "Wait as an invited member: the long poll ran under its own identity, and under the root of the workspace its session runs in" "$( awk '$1 ~ /^conversations/ { print $2 ; exit ; }' "$rigTmp/calls" ) $( rigEnvOf conversations.history MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-user-token-KTHERE ws-here'
rigToolIn ws-here "$( rigView ws-here )" keeper-here Wait '{"sources":"slack:magic-team","timeout":0}'
rigAssert "control: Wait as a member set up in the current workspace"     "$( awk '$1 ~ /^conversations/ { print $2 ; exit ; }' "$rigTmp/calls" ) $( rigEnvOf conversations.history MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-user-token-KHERE ws-here'
## Every ask to the human-owner is the calling workspace's bot post, whoever asks.
rigToolIn ws-here "$( rigView ws-there )" keeper-there AskQuestion '{"to":"human-owner","level":"scope","question":"May the rig keep its file?","wait":false}'
rigAssert "AskQuestion as an invited member that has an account of its own: every post goes to the human-owner of the workspace its session runs in, under the team bot of that workspace and none under its own account, and nothing of its own workspace's team is used" "$( rigTokens | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceTokensSeen.awk" )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'bot-token-THERE' )" 'rig-bot-token-HERE UHEREOWNER 0'
rigToolIn ws-here "$( rigView ws-third )" keeper-multi AskQuestion '{"to":"human-owner","level":"scope","question":"May the rig keep its other file?","wait":false}'
rigAssert "AskQuestion as an invited member with no account of its own in either workspace: the same, every post goes to that human-owner under the team bot of the workspace its session runs in" "$( rigTokens | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceTokensSeen.awk" )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'THERE' )" 'rig-bot-token-HERE UHEREOWNER 0'
rigToolIn ws-here "$( rigView ws-there )" keeper-there AskQuestion '{"to":"magic-team","address_to":"magic-coordinator","question":"May the rig go on?","wait":false}'
rigAssert "AskQuestion as an invited member is posted in that workspace's own conversation, under its own identity"  "$( sed -n '1p' "$rigTmp/out" ) $( rigTokens )$( rigChannel )" "ASK-RESULT: POSTED rig-user-token-KTHERE CHERE0001"
rigToolIn ws-here "$( rigView ws-there )" client-nrt SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "SendMessage as a client set up in another workspace: a tool with no marker reaches our own team, the bot and channel of the workspace its session runs in"  "$( rigTokens )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'NRT' )" 'rig-bot-token-HERE CHERE0001 0'
rigToolIn ws-here "$( rigView ws-there )" client-nrt Wait '{"sources":"slack:magic-team","timeout":0}'
rigAssert "Wait as a client set up in another workspace: the long poll ran under the token and the root of the workspace its session runs in" "$( awk '$1 ~ /^conversations/ { print $2 ; exit ; }' "$rigTmp/calls" ) $( rigEnvOf conversations.history MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-bot-token-HERE ws-here'
rigSpawnedBefore="$( rigSpawnedCount ws-here )" ; rigBoardBeforeHere="$( rigBoardItems ws-here )"
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-there","prompt":"RIG-TASK-TEXT"}' ; rigSettle HERE
rigAssert "Agent naming an invited member: its session is launched in the calling workspace, given no member set root"  "$( rigLaunched ) $( rigRoots HERE )" "HERE=ws-here keeper-there=unset"
rigAssert "and the spawn record is the calling workspace's"               "$(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigSpawnedCount ws-there )" "1 0"
rigAssert "and so are its dispatch item and board, none in the member's workspace" "$(( $( rigBoardItems ws-here ) - rigBoardBeforeHere )) $( rigBoardItems ws-there )" "1 0"
rigToolIn ws-here "$( rigView ws-here )" keeper-here ListAgents '{"view":"sessions"}'
rigAssert "ListAgents lists the calling workspace's sessions, the spawn above included, and does not look elsewhere" "$( grep -c -E 'keeper-there|rig-' "$rigTmp/out" || : ) $( rigHolding "$rigTmp/calls" 'http' )" "1 0"
rigToolIn ws-there "$( rigView ws-here )" keeper-here ListAgents '{"view":"sessions"}'
rigAssert "from the other workspace the same call lists that workspace's own, none of the first's" "$( grep -c -E 'keeper-there|rig-' "$rigTmp/out" || : )" 0
rigToolIn ws-here "$( rigView ws-here )" keeper-here Skill '{"name":"keeper-multi"}'
rigAssert "Skill for a member set up only in other workspaces reads that member's own folder where its source is, found through the machine's index, and makes no call"  "$( rigHolding "$rigTmp/out" '# keeper-multi, set up in ws-third' ) $( rigLines "$rigTmp/calls" )" "1 0"
rigToolIn ws-here "$rigTmp/home/elsewhere/members" keeper-nowhere SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "(a) SendMessage as a known member in no tracked workspace: refused with the named error, nothing posted" "$( rigHolding "$rigTmp/out" "⛔ ERROR: DistroAgentsSlack --slack-send-message: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done" ) [$( rigTokens )]" "1 []"
rigListAdd "$rigTmp/work/ws-nolist" ; mkdir -p "$rigTmp/work/ws-nolist/.local/.agents" ; rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere ; rigScopeOf ws-nolist magic-team 'SLACK_CHANNEL_MAGIC_TEAM=CNOLIST01' 'SLACK_BOT_TOKEN=rig-bot-token-NOLIST' ; rigScopeOf ws-nolist keeper-nowhere 'SLACK_USER_TOKEN=rig-user-token-KNOWHERE'
rigToolIn ws-here "$( rigView ws-nolist )" keeper-nowhere SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "(a) accepted sibling: tracked, present and set up there, the same call posts, in the team's channel of the workspace its session runs in, run there, under its own identity as the workspace it is set up in holds it, and nothing of that workspace's team is used" "$( rigTokens )$( rigChannel ) $( rigEnvOf chat.postMessage MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" ) $( rigHolding "$rigTmp/calls" 'NOLIST' )" 'rig-user-token-KNOWHERE CHERE0001 ws-here 0'
rigWorld

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MEMBER WORKSPACE SPAWN CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MEMBER_WORKSPACE_SPAWN: OK (%d assertions, offline)\n' "$rigPasses"
