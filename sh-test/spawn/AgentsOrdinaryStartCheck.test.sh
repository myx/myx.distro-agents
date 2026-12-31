#!/usr/bin/env bash
## Behavioural check on the ordinary starts: every start works with nothing named on the call, through one shared dummy
## agent CLI that needs no model and no network. It reads the dispatch, checks member, tier, preset, workspace, task text
## and run environment, and replies TEST-OK or names what is wrong (check-fixtures/ordinary-start-console.stub.sh). Held:
##   1. a task with a member (--spawn-prompt) starts the member's own console, with the member, its preset, the workspace,
##      the task text and the origin all present.
##   2. a routine with a member (--spawn-session) starts it the same way.
##   3. a plain agent (--spawn-plain-agent) starts the console bare, with no member, the tier preset and the task text.
##   4. a task for a member whose duty is idle-waiting (--send-duty-dispatch) is sent and recorded, nothing else started.
##   5. the tier settings: normal only; high and low asked; a member's tier over the team's; no tier at all, where the
##      refusal names the key to set.
## Offline: a fake curl, a dummy console, every run an `env -i` child whose MMDAPP and data root sit under this rig's tree.
## Guards: sh-lib/settings/AgentsTools.PresetPlainAgentChosen.decl.include sh-lib/spawn/AgentsTools.OpSpawnPlainAgent.exec.include
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTest="$rigPackage/sh-test"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigDispatcher="$rigPackage/sh-scripts/DistroAgentsDispatcher.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] && [ -f "$rigDispatcher" ] || rigRefuse "the tools are not at the origin this workspace resolves: $rigPackage"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOrdinaryStartCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigSkills="$rigTmp/skills" rigData="$rigTmp/data" rigAgents="$rigWs/.local/.agents" rigScenario="$rigTmp/scenario" rigHome="$rigTmp/home"
mkdir -p "$rigAgents" "$rigTmp/bin" "$rigHome" "$rigScenario" "$rigSkills/magic-team" "$rigSkills/keeper-myx" "$rigSkills/magic-coordinator"
rigBoardStates "$rigData" running
rigInboxReady "$rigData" keeper-myx magic-coordinator
( rigOwnerSessionFolder rig-sess ) || rigRefuse "the plain agent's session folder could not be made"
cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

## The shared dummy agent CLI of the ordinary-start tests: the console the proxy and the plain agent launch.
cp "$rigTest/check-fixtures/ordinary-start-console.stub.sh" "$rigWs/DistroAgentsConsole.sh" && chmod +x "$rigWs/DistroAgentsConsole.sh" \
	|| rigRefuse "the dummy agent CLI fixture is missing"

## Each member's basic and armed file: what a send validates and the brief preparer requires.
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/keeper-myx/keeper-myx.basic.md"
printf '# rig armed\n' > "$rigSkills/keeper-myx/keeper-myx.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
printf '# rig armed\n' > "$rigSkills/magic-coordinator/magic-coordinator.armed.md"
## The default routine has real executors, so the routine start resolves its contract.
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\ninvitees: magic-team\nrequires-session-kind: coworking\n---\n# rig coworking routine fixture\n' \
	> "$rigSkills/magic-team/magic-team.coworking.routine.md"

## Team settings: the Slack the posts need, and the normal tier's preset.
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_NORMAL=tier-normal\n' > "$rigAgents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\nPRESET_CONTEXT_MAX_SIZE=200000\n' > "$rigAgents/preset-tier-normal.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigAgents/preset-tier-low.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigAgents/preset-tier-high.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigAgents/preset-tier-member.agent.env"
printf '%s\n' 'magic-coordinator 🐭 Magic Vane dispatchr' 'keeper-myx 🧬 Lex Rig lexr' > "$rigWs/.local/agents/team-members-names.registry"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigEnv(){ ## command... -- one tooling call in the rig workspace, offline
	( cd "$rigWs" && env -i MDAT_SPAWN_AGENT=magic-coordinator MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigScenario" RIG_TMP="$rigTmp" MDAT_SESSION_ID=rig-sess \
		"$@" ) < /dev/null
}
rigClear(){ : > "$rigScenario/start-results" ; : > "$rigScenario/start-env" ; }
rigResult(){ ## -- the last TEST-* line of the dummy CLI
	tail -1 "$rigScenario/start-results" 2> /dev/null
}
rigEnvLine(){ ## key -- the value of that key in the dummy CLI's own record
	LC_ALL=C sed -n "s/^$1=//p" "$rigScenario/start-env" 2> /dev/null | tail -1
}
rigTaskText(){ ## -- present where the recorded task text is non-empty
	local taskValue
	taskValue="$( rigEnvLine task )"
	case "$taskValue" in *[![:space:]]*) printf present ;; *) printf empty ;; esac
}

echo "-- 1. a task with a member --"
rigClear
env -i MDAT_SPAWN_AGENT=magic-coordinator MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigScenario" RIG_TMP="$rigTmp" \
	bash "$rigTool" --intern-op-agent-spawn-proxy keeper-myx --dispatch-doc:none --wait --context rig-ordinary-start > "$rigTmp/task.out" 2> "$rigTmp/task.err" <<< "build the count"
rigAssert "the dummy CLI answered TEST-OK" "$( rigResult )" "TEST-OK"
rigAssert "it saw the member" "$( rigEnvLine member )" "keeper-myx"
rigAssert "it saw the tier preset" "$( rigEnvLine preset )" "tier-normal"
rigAssert "it saw the workspace" "$( rigEnvLine ws )" "$rigWs"
rigAssert "it saw the task text" "$( rigEnvLine task )" "build the count"

echo "-- 2. a routine with a member --"
rigClear
env -i MDAT_SPAWN_AGENT=magic-coordinator MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigScenario" RIG_TMP="$rigTmp" \
	bash "$rigDispatcher" --spawn-session --routine-default > "$rigTmp/rt.out" 2> "$rigTmp/rt.err" <<< "run the routine"
rigAssert "the dummy CLI answered TEST-OK" "$( rigResult )" "TEST-OK"
rigAssert "it saw the member" "$( rigEnvLine member )" "magic-coordinator"
rigAssert "it saw a task text" "$( rigTaskText )" "present"

echo "-- 3. a plain agent --"
rigClear
env -i MDAT_SPAWN_AGENT=magic-coordinator MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigScenario" RIG_TMP="$rigTmp" MDAT_SESSION_ID=rig-sess \
	bash "$rigDispatcher" --spawn-plain-agent --from-stdin > "$rigTmp/pa.out" 2> "$rigTmp/pa.err" <<< "summarise the brief"
rigAssert "the dummy CLI answered TEST-OK" "$( cat "$rigTmp/pa.out" 2> /dev/null )" "TEST-OK"
rigAssert "it saw no member" "$( rigEnvLine member )" ""
rigAssert "it saw the tier preset" "$( rigEnvLine preset )" "tier-normal"

echo "-- 4. a task for a member whose duty is idle-waiting --"
rigClear
rigEnv bash "$rigDispatcher" --send-duty-dispatch --team-member magic-coordinator keeper-myx "magic-team:1700000000.000900" --goal "G" --act-on "A" --reply "R" > "$rigTmp/dd.out" 2> "$rigTmp/dd.err"
rigAssert "the dispatch is sent and recorded" "$( LC_ALL=C grep -c '^DUTY-DISPATCH-SENT: keeper-myx,' "$rigTmp/dd.out" )" "1"
rigAssert "nothing of the dummy CLI was started for it" "$( [ -s "$rigScenario/start-results" ] && printf started || printf none )" "none"

echo "-- 5. the tier settings --"
rigSpawn(){ ## member, then any tier words the start is asked with
	local spawnMember="$1" ; shift
	rigClear
	env -i MDAT_SPAWN_AGENT=magic-coordinator MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigScenario" RIG_TMP="$rigTmp" RIG_FN="$rigTool" \
		bash -c 'cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy "$1" --dispatch-doc:none --wait --context rig-ordinary-start' rig "$spawnMember" > "$rigTmp/sp.out" 2> "$rigTmp/sp.err" <<< "RIG-TASK-TEXT"
	true
}
rigTeam(){ ## the team's tier lines
	: > "$rigAgents/magic-team.agent.env"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigAgents/magic-team.agent.env"
	[ $# -eq 0 ] || printf '%s\n' "$@" >> "$rigAgents/magic-team.agent.env"
}
rigMember(){ ## the member's tier lines
	: > "$rigAgents/keeper-myx.agent.env"
	[ $# -eq 0 ] || printf '%s\n' "$@" >> "$rigAgents/keeper-myx.agent.env"
}
rigTeam "SPAWN_TIER_NORMAL=tier-normal"
rigMember
rigSpawn keeper-myx
rigAssert "normal tier only: the normal preset is taken" "$( rigEnvLine preset )" "tier-normal"
rigTeam "SPAWN_TIER_NORMAL=tier-normal" "SPAWN_TIER_LOW=tier-low" "SPAWN_TIER_HIGH=tier-high" "SPAWN_HARNESS_TIER=high"
rigMember
rigSpawn keeper-myx
rigAssert "a high ask takes the high preset" "$( rigEnvLine preset )" "tier-high"
rigTeam "SPAWN_TIER_NORMAL=tier-normal" "SPAWN_TIER_HIGH=tier-high"
rigMember "SPAWN_TIER_NORMAL=tier-member"
rigSpawn keeper-myx
rigAssert "a member's tier stands ahead of the team's" "$( rigEnvLine preset )" "tier-member"
rigTeam
rigMember
rigSpawn keeper-myx
rigAssert "no tier at all is refused, naming the key to set" "$( [ -s "$rigScenario/start-results" ] && printf started || printf refused ):$( grep -c -F 'no tier is set in this workspace (SPAWN_TIER_NORMAL)' "$rigTmp/sp.err" )" "refused:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ORDINARY START CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ORDINARY_START: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
