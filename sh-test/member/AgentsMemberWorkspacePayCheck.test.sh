#!/usr/bin/env bash
## Behavioural check, member workspace: which workspace pays for a spawn, and a task's own spawn settings.
## Offline: stub curl and console over a fixture machine.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.include.sh" || exit 1

echo "-- 9e. the workspace that pays: spawn settings are the calling workspace's, unless another known one is named for every spawn, for one member, or for one task --"
rigPayWorld
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "nothing named: the console's own reads answer from the workspace we run from, and the record says it pays" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-here )" )" "0 here/here/here/here ws-here/ws-here/ws-here 1/1/1"
rigAssert "and its start post names no paying workspace" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date>"
rigPayWorld
rigSumThere="$( rigTreeSum ws-there )"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "one task (--spawn-settings-workspace): its CLI service, tier and credential are read from the workspace named, and a setting that is no spawn setting still from the one we run from" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigAssert "the session is still started here, on this workspace's view, by this workspace's console" "$( rigLaunched ) $( sed -n 's/^owner: //p' "$( rigRecordOf ws-here keeper-here )" )" "HERE=ws-here keeper-here"
rigAssert "its record is kept here and says which workspace pays, and the CLI resolved there" "$( rigSpawnedCount ws-here ) $( rigSpawnedCount ws-there ) $( rigThree "$( rigRecordOf ws-here keeper-here )" ) $( sed -n 's/^cli: //p' "$( rigRecordOf ws-here keeper-here )" )" "1 0 ws-here/ws-there/ws-here 1/1/1 grok"
rigAssert "its session thread and its tracking posts are this workspace's own Slack, by this team's bot" "$( awk '$1 == "chat.postMessage" { print $2 ; }' "$rigTmp/calls" | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'token-THERE' )" "rig-bot-token-HERE CHERE0001 0"
rigAssert "its start post says the paying workspace, after where it runs" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date> · paying: ws-there"
rigAssert "the workspace that pays is only read: nothing is written under its .local" "$( rigTreeSum ws-there )" "$rigSumThere"
rigSpawnIn ws-here keeper-there --spawn-settings-workspace ws-third ; rigRc=$?
rigAssert "an invited member paid from a third workspace: three workspaces, three names" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-there )" )" "0 third/third/third/here ws-here/ws-third/ws-there 1/1/1"
rigAssert "and its start post says both" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date> · member's: ws-there · paying: ws-third"
rigPayWorld
rigScopeOf ws-here keeper-here 'WHERE=ws-here' 'SLACK_USER_TOKEN=rig-user-token-KHERE' 'SPAWN_SETTINGS_WORKSPACE=ws-third'
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "one member (SPAWN_SETTINGS_WORKSPACE in its own scope here): its spawns are paid from the workspace named" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-here )" )" "0 third/third/third/here ws-here/ws-third/ws-here 1/1/1"
rigSpawnIn ws-here keeper-both ; rigRc=$?
rigAssert "control: another member's spawn is not" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-both )" )" "0 here/here/here/here ws-here/ws-here/ws-here 1/1/1"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "the task's own naming goes before the member's" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigPayTeam ws-here ws-there
rigSpawnIn ws-here keeper-both ; rigRc=$?
rigAssert "every spawn (SPAWN_SETTINGS_WORKSPACE in the magic-team scope here): a member with no naming of its own is paid from the workspace named" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-both )" )" "0 there/there/there/here ws-here/ws-there/ws-here 1/1/1"
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "the member's own naming goes before the workspace's" "$rigRc $( rigPaid )" "0 third/third/third/here"
rigSpawnIn ws-here keeper-both --spawn-settings-workspace ws-here ; rigRc=$?
rigAssert "and a task naming the workspace we run from is paid by it, whatever is named for every spawn" "$rigRc $( rigPaid ) $( rigStartContext )" "0 here/here/here/here 🖥 <host> / ws-here · started: <date>"
rigRunIn ws-here --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; rigRc=$?
rigAssert "named for every spawn, any read of a spawn setting here follows, not a spawn's alone: the CLI service" "$rigRc $(< "$rigTmp/out" )" "0 grok"
rigRunIn ws-here --agents-config-option magic-team --select-default HARNESS_MODEL_MAIN rig-default ; rigRc=$?
rigAssert "a read with a default follows too" "$rigRc $(< "$rigTmp/out" )" "0 tier-there"
rigRunIn ws-here --agents-config-option magic-team --select SPAWN_SETTINGS_WORKSPACE
rigAssert "the naming itself is this workspace's own, and so is every setting that is no spawn setting: the team's bot token, a web prefix" "$(< "$rigTmp/out" ) $( rigRunIn ws-here --agents-config-option magic-team --select SLACK_BOT_TOKEN ; cat "$rigTmp/out" ) $( rigRunIn ws-here --agents-config-option magic-team --select WEB_ALLOW_PREFIXES ; cat "$rigTmp/out" )" "ws-there rig-bot-token-HERE https://here.invalid/"
rigRunIn ws-here --agents-config-option keeper-here --select SPAWN_CLI_SERVICE ; rigRc=$?
rigAssert "and a member's scope is never read from the workspace that pays" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigPayTeam ws-there ws-third
rigSpawnIn ws-here keeper-both ; rigRc=$?
rigAssert "the workspace named is read itself, never the one it names in turn" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigPayWorld
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-nowhere ; rigRc=$?
rigAssert "a task naming a workspace this machine does not know: rc 1, nothing launched, no record, the name and where it was given said" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "⛔ ERROR: 'ws-nowhere' is named to pay for this spawn of keeper-here (--spawn-settings-workspace), and no workspace this machine knows has that name ($rigTmp/home/.agents/magic-team) -- nothing was started." )" "1 [] 0 1"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace "$rigTmp/work/ws-there" ; rigRc=$?
rigAssert "a path is no name: refused the same way" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "that is no workspace name, which is the last segment of its path -- nothing was started." )" "1 [] 0 1"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-gone ; rigRc=$?
rigAssert "a known workspace that is not on this machine: refused, its path said" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "the workspace of that name is not present on this machine ($rigTmp/work/gone/ws-gone) -- nothing was started." )" "1 [] 0 1"
mkdir -p "$rigTmp/work/decoy/ws-third" ; rigListAdd "$rigTmp/work/decoy/ws-third"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-third ; rigRc=$?
rigAssert "a name two known workspaces have: refused, both said" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "several workspaces this machine knows have that name ($rigTmp/work/ws-third, $rigTmp/work/decoy/ws-third) -- nothing was started." )" "1 [] 0 1"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "accepted sibling: a name one known workspace has, on this machine, is paid from" "$rigRc $( rigPaid )" "0 there/there/there/here"
## The places list and the known-workspaces registry both name a tracked workspace, which is no ambiguity.
printf 'ws-there\t%s\n' "$rigTmp/work/ws-there" >> "$rigTmp/home/.agents/magic-team/directories.registry"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "the same path named by both lists: one workspace, and it is paid from" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigScopeOf ws-here keeper-both 'WHERE=ws-here' 'SPAWN_SETTINGS_WORKSPACE=ws-nowhere'
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSpawnIn ws-here keeper-both ; rigRc=$?
rigAssert "a member's own naming of an unknown workspace: refused, the member's scope said" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "'ws-nowhere' is named to pay for this spawn of keeper-both (SPAWN_SETTINGS_WORKSPACE in the keeper-both scope), and no workspace this machine knows has that name" )" "1 [] 0 1"
rigPayTeam ws-here ws-nowhere
rigSpawnIn ws-here keeper-multi ; rigRc=$?
rigAssert "the workspace's own naming of an unknown workspace: refused, the magic-team scope said, and never paid here in silence" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools: 'ws-nowhere' is named to pay for every spawn of $rigTmp/work/ws-here (SPAWN_SETTINGS_WORKSPACE in its magic-team scope), and no workspace this machine knows has that name" ) $( rigHolding "$rigTmp/err" "the workspace that pays for this spawn of keeper-multi could not be settled -- nothing was started" )" "1 [] 0 1 1"
rigRunIn ws-here --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; rigRc=$?
rigAssert "and a plain read of a spawn setting fails by the same message rather than answer this workspace's" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/err" "'ws-nowhere' is named to pay for every spawn of $rigTmp/work/ws-here" )" "1 [] 1"
rigSpawnIn ws-here keeper-multi --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "accepted sibling: a task that names a known workspace is paid from it, the workspace's own naming not looked at" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigPayTeamOff ws-here
## A spawn from inside a session paid elsewhere inherits that payer until one names its own.
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" MDAT_SPAWN_SETTINGS_WORKSPACE="$rigTmp/work/ws-third" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-multi --dispatch-doc:none --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigAssert "a spawn made from a session paid from elsewhere inherits that payer: nothing named for it, so the workspace that paid its session pays" "$rigRc $( rigPaid )" "0 third/third/third/here"
rigAssert "and the child carries that payer, because it is another workspace than the one spawning" "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceCarriedPayer.awk" "$rigTmp/payer.HERE" )" 1
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" MDAT_SPAWN_SETTINGS_WORKSPACE="$rigTmp/work/ws-third" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-multi --spawn-settings-workspace ws-there --dispatch-doc:none --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigAssert "the flag wins over the payer the session inherited" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" MDAT_SPAWN_SETTINGS_WORKSPACE="$rigTmp/work/ws-here" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-multi --dispatch-doc:none --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigAssert "inheriting this workspace's own path pays here and writes nothing into the child, so a spawn of it into another workspace pays there" "$rigRc $( rigPaid ) $( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceCarriedPayer.awk" "$rigTmp/payer.HERE" )" "0 here/here/here/here 0"
## A refused spawn starts no console: what an earlier one left is cleared, or it reads as this one's.
rm -f "$rigTmp"/launched.*
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" MDAT_SPAWN_SETTINGS_WORKSPACE="$rigTmp/work/gone/ws-gone" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-multi --dispatch-doc:none --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigAssert "a payer inherited that is no directory refuses the spawn, as every other rung refuses a payer it cannot resolve" "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" "$rigTmp/work/gone/ws-gone' is the payer this spawn of keeper-multi inherited (MDAT_SPAWN_SETTINGS_WORKSPACE), and it is no directory on this machine -- nothing was started." )" "1 [] 1"
rigPayWorld
rm -f "$rigTmp"/paid.*
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_HANDBACK=resume-only \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-here --spawn-settings-workspace ws-there --dispatch-doc:none --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigRetryLeft=30
while [ ! -s "$rigTmp/paid.HERE.true" ] && [ "$rigRetryLeft" -gt 0 ] ; do sleep 1 ; rigRetryLeft=$(( rigRetryLeft - 1 )) ; done
rigAssert "a launch with no handback is retried once, paid from the same workspace as the launch" "$rigRc $( rigPaid launch ) $( rigPaid true )" "0 there/there/there/here there/there/there/here"
sleep 3
rm -f "$rigTmp"/paid.*
rigConsole ws-here HERE

echo "-- 11b. a task's own spawn settings reach every way a task is spawned: the Agent tool, --spawn-session, a review return's restart --"
rigPayWorld
printf 'PRESET_CLI_SERVICE=grok-native\nPRESET_MODEL_OR_MACRO=tier-third\nXAI_API_KEY=rig-xai-third\n' > "$rigTmp/work/ws-third/.local/.agents/preset-rig-cli-third.agent.env"
rigAssert "the Agent tool declares the field beside cli_service, once, on the wire, and so in its MCP mirror, which is made from that declaration" "$( LC_ALL=C grep -o '"cli_service":{[^}]*},"settings_workspace":{"type":"string"' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsHarnessTools.json | grep -c . || : ) $( MDLT_ORIGIN="$MDLT_ORIGIN" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsHarnessMcpMirror.sh 2> /dev/null | LC_ALL=C grep -o '"settings_workspace":{"type":"string"' | grep -c . || : )" "1 1"
rigPayClear
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT","settings_workspace":"ws-there","cli_service":"rig-service"}' ; rigSettle HERE
rigAssert "the Agent tool, settings_workspace and cli_service: the helper is started with the spawn settings of the workspace named, on the service named" "$( rigPaid ) [$( rigArgs )]" "-/-/-/here [--cli rig-service --non-interactive]"
rigAssert "and its record says which workspace pays and which service it was started on by name" "$( rigAsked "$( rigRecordOf ws-here keeper-both )" ) $( rigThree "$( rigRecordOf ws-here keeper-both )" )" "ws-there/rig-service ws-here/ws-there/ws-here 1/1/1"
rigPayClear
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT","settings_workspace":"ws-third"}' ; rigSettle HERE
rigAssert "settings_workspace alone: the service is the one configured in the workspace named, and the brief the tool puts ahead of the prompt is built for that service, a native client" "$( rigPaid ) [$( rigArgs )] $( rigBriefReader "$rigTmp/brief.HERE" ) $( rigAsked "$( rigRecordOf ws-here keeper-both )" )" "third-native/third/third/here [--cli-configured --non-interactive] native ws-third/-"
rigPayClear
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT"}' ; rigSettle HERE
rigAssert "control: with neither, the helper is started with this workspace's own, and its brief is built for ours" "$( rigPaid ) [$( rigArgs )] $( rigBriefReader "$rigTmp/brief.HERE" ) $( rigAsked "$( rigRecordOf ws-here keeper-both )" )" "here/here/here/here [--cli-configured --non-interactive] own ws-here/-"
rigPayClear ; rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT","settings_workspace":"../ws-there"}'
rigAssert "a settings_workspace that is no bare name is refused by the tool: nothing spawned, the field named" "$( rigHolding "$rigTmp/out" 'ERROR: settings_workspace must be the bare name of a workspace, the last segment of its path, got: ../ws-there. Nothing was spawned.' ) [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore ))" "1 [] 0"
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT","settings_workspace":"ws-nowhere"}'
rigAssert "one this machine does not know is refused by the spawn, and the tool says no helper is running and why" "$( rigHolding "$rigTmp/out" 'ERROR: the spawn failed (rc=1) and NO helper session is running.' ) $( rigHolding "$rigTmp/out" "'ws-nowhere' is named to pay for this spawn of keeper-both (--spawn-settings-workspace), and no workspace this machine knows has that name" ) [$( rigLaunched )]" "1 1 []"
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-here --routine-default --settings-workspace ws-third --context rig-ws-invited ; rigRc=$?
rigAssert "the brief on its own: built for the service of the workspace named for the one spawn it is for" "$rigRc $( rigBriefReader "$rigTmp/out" )" "0 native"
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-here --routine-default --context rig-ws-invited ; rigRc=$?
rigAssert "control: with none named, for this workspace's own" "$rigRc $( rigBriefReader "$rigTmp/out" )" "0 own"
rigPre=( "MDAT_SPAWN_SETTINGS_WORKSPACE=$rigTmp/work/ws-third" )
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-here --routine-default --context rig-ws-invited ; rigRc=$?
rigAssert "and from the payer the calling session inherited, as its spawn is: a brief asked for from a session paid from elsewhere is built for the workspace that paid it" "$rigRc $( rigBriefReader "$rigTmp/out" )" "0 native"
rigPre=()
rigScopeOf ws-here keeper-multi 'WHERE=ws-here' 'SPAWN_SETTINGS_WORKSPACE=ws-third'
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-multi --routine-default --context rig-ws-invited ; rigRc=$?
rigAssert "the member's own naming is followed by its brief as by its spawn" "$rigRc $( rigBriefReader "$rigTmp/out" )" "0 native"
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-here --routine-default --settings-workspace ws-nowhere --context rig-ws-invited ; rigRc=$?
rigAssert "a name this machine does not know refuses the brief, by the spawn's own message" "$rigRc $( rigLines "$rigTmp/out" ) $( rigHolding "$rigTmp/err" "spawn-prepare-brief: ⛔ ERROR: 'ws-nowhere' is named to pay for this spawn of keeper-here (--spawn-settings-workspace), and no workspace this machine knows has that name" )" "1 0 1"
rm -f "$rigTmp/work/ws-here/.local/.agents/keeper-multi.agent.env"
rigPayClear
rigSessionIn ws-here --routine-default --spawn-settings-workspace ws-there --spawn-cli-service rig-service keeper-both keeper-here ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 4
sleep 3
rigAssert "--spawn-session gives both to every spawn of its call: each of its two members is started with the settings of the workspace named, on the service named" "$rigRc $( rigPaid ) [$( rigArgs )] $( rigRoots HERE | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceRootNames.awk" )" "0 -/-/-/here [--cli rig-service --non-interactive] keeper-both keeper-here magic-coordinator magic-coordinator"
rigAssert "and both records say so" "$( rigAsked "$( rigRecordOf ws-here keeper-both )" ) $( rigAsked "$( rigRecordOf ws-here keeper-here )" )" "ws-there/rig-service ws-there/rig-service"
rigPayClear ; rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSessionIn ws-here --routine-default --spawn-settings-workspace ws-nowhere keeper-both ; rigRc=$?
rigAssert "a workspace this machine does not know stops the call at its first spawn: rc 1, nothing launched, no record" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $(( $( rigHolding "$rigTmp/out" "'ws-nowhere' is named to pay for this spawn of magic-coordinator (--spawn-settings-workspace)" ) + $( rigHolding "$rigTmp/err" "'ws-nowhere' is named to pay for this spawn of magic-coordinator (--spawn-settings-workspace)" ) ))" "1 [] 0 1"
rigSessionIn ws-here --routine-default --spawn-cli-service ; rigRc=$?
rigAssert "an option given no value is refused by name, before any spawn" "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" 'spawn-session: ⛔ ERROR: --spawn-cli-service requires <cli-name>' )" "1 [] 1"
rigPayWorld
rigReturnItem task-rig-paid
rigSpawnDocIn ws-here keeper-here --from-board task-rig-paid.md --board-state running --dispatch-doc:reuse --spawn-settings-workspace ws-there --spawn-cli-service rig-service ; rigRc=$?
rigFirstRecord="$( rigRecordOf ws-here keeper-here )"
rigAssert "control: a task spawned with both of its own ends in review, its record saying which workspace paid and which service it was started on by name" "$rigRc $( rigAsked "$rigFirstRecord" ) $( [ -f "$rigTmp/work/ws-here/.local/agents/team-data-root/board/review/task-rig-paid.md" ] && printf in-review || printf elsewhere )" "0 ws-there/rig-service in-review"
rigReturn task-rig-paid ; rigRc=$?
rigAssert "returned, its ended session is started again, and the return is given neither" "$rigRc $( grep -c '^RETURN: restarted keeper-here on task-rig-paid, ' "$rigTmp/out" || : )" "0 1"
rigAssert "the run that replaces it is paid from the same workspace and started on the same service, both read off the record of the run it replaces" "$( rigPaid ) [$( rigArgs )]" "-/-/-/here [--cli rig-service --non-interactive]"
rigSecondRecord="$( rigRecordOf ws-here keeper-here )"
rigAssert "and its own record says the same, so a second return reads them again" "$( grep -q '^restarted-from: ' "$rigSecondRecord" && printf written-by-the-restart || printf as-the-first-left-it ) $( rigAsked "$rigSecondRecord" )" "written-by-the-restart ws-there/rig-service"
rigReturnItem task-rig-here
rigSpawnDocIn ws-here keeper-both --from-board task-rig-here.md --board-state running --dispatch-doc:reuse ; rigRc=$?
rigAssert "control: a task spawned with neither is paid by this workspace, on its configured service, and its record names no service" "$rigRc $( rigAsked "$( rigRecordOf ws-here keeper-both )" )" "0 ws-here/-"
rigPayTeam ws-here ws-third
rigReturn task-rig-here ; rigRc=$?
rigAssert "its restart is paid from the workspace that paid for it, this one, whatever has been named to pay for every spawn since, and on the service configured there now" "$rigRc $( rigPaid ) [$( rigArgs )] $( rigAsked "$( rigRecordOf ws-here keeper-both )" )" "0 here/here/here/here [--cli-configured --non-interactive] ws-here/-"
rigPayTeamOff ws-here
rigReturnItem task-rig-gone
rigSpawnDocIn ws-here keeper-multi --from-board task-rig-gone.md --board-state running --dispatch-doc:reuse --spawn-settings-workspace ws-there
sed 's/^paying-workspace: ws-there$/paying-workspace: ws-nowhere/' "$( rigRecordOf ws-here keeper-multi )" | ( rigOwnerWs="$rigTmp/work/ws-here" rigOwnerStore AgentsSpawnRecordWrite "$( rigRecordOf ws-here keeper-multi )" ) || rigRefuse "the rig's edit of the spawn record was not written"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigPayClear
rigRunIn ws-here --return-review --team-member magic-coordinator task-rig-gone --message "RIG-CORRECTIONS" ; rigRc=$?
rigAssert "a record naming a workspace this machine no longer knows: the session is not restarted, said with the spawn's own reason, and nothing is started on another workspace's settings in its place" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( grep -c "^RETURN: not restarted: the spawn of keeper-multi for task-rig-gone failed (rc 1): .*'ws-nowhere' is named to pay for this spawn of keeper-multi (--spawn-settings-workspace), and no workspace this machine knows has that name" "$rigTmp/out" || : )" "1 [] 0 1"
rigSettle
rigPayClear
rigConsole ws-here HERE

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MEMBER WORKSPACE PAY CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MEMBER_WORKSPACE_PAY: OK (%d assertions, offline)\n' "$rigPasses"
