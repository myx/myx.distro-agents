#!/usr/bin/env bash
## Behavioural check on the Manager screen's own spawn entry points (--manager-spawn-member and
## --manager-spawn-agent) paying from another workspace. The generated console is real, the harness leg is a
## stub, and the two entry points are the ones the Manager screen's Launchpad calls. Held: the paying workspace's
## team tier pays the Manager member and bare-agent starts; a member tier set through --manager-scope-set makes
## the next Manager member start use the payer-only member preset; --manager-scope-unset removes it there and
## the paying team tier is chosen again. Each start succeeds, the member record names the paying workspace and
## preset, and the child harness's endpoint, model and credential are that preset's, never the executing
## workspace's. Offline: the console template is real, the harness leg is a stub, and a fake curl answers Slack.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigFixtures="$rigPackage/sh-test/check-fixtures"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the agents tools are not at the origin: $rigTool"
. "$rigFixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigFixtures/rig-temp.include.sh" || exit 1
. "$rigFixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnManagerPayerConsoleCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigPayer="$rigTmp/payer" ; rigData="$rigTmp/data" ; rigHome="$rigTmp/home" ; rigBin="$rigTmp/bin"
rigSkills="$rigWs/.local/agents/members" ; rigHarness="$rigTmp/stub-harness.sh" ; rigHarnessDir="$rigTmp/harness"
rigStandardHarness="$rigTmp/stub-standard-v1.sh" ; rigDeepseekHarness="$rigTmp/stub-deepseek.sh"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigWs/.local/.agents" "$rigPayer/.local/.agents" "$rigTmp/bin" "$rigHome/.agents/magic-team" \
	"$rigSkills/magic-team" "$rigSkills/magic-coordinator" "$rigData/board" "$rigHarnessDir"
cp "$rigFixtures/slack-send-identity-check.curl.stub.sh" "$rigBin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigBin/curl"
PATH="$rigBin:/usr/bin:/bin:/usr/sbin:/sbin"
[ "$( command -v curl )" = "$rigBin/curl" ] || rigRefuse "the fake curl is not first on PATH"
export PATH

printf 'MDLT_CONSOLE_ORIGIN=%s\n' "$rigOrigin" > "$rigWs/.local/MDLT.settings.env"
( cd "$rigWs" && env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
	MDLT_OPTION="--run-from-path $rigOrigin" bash "$rigTool" --make-console-command --quiet ) \
	> /dev/null 2> "$rigTmp/make-console.err" \
	|| rigRefuse "the console generator failed: $( tail -2 "$rigTmp/make-console.err" 2> /dev/null | tr '\n' ' ' )"
[ -x "$rigWs/DistroAgentsConsole.sh" ] || rigRefuse "no console was generated: $( tail -2 "$rigTmp/make-console.err" 2> /dev/null )"

cat > "$rigHarness" <<'RIGHARNESS'
#!/usr/bin/env bash
## Stub harness leg: records the settings the console exported and exits 0, launching nothing.
{
	printf 'argv=%s\n' "$*"
	printf 'MDAT_SESSION_UNATTENDED=%s\n' "${MDAT_SESSION_UNATTENDED-}"
 	printf 'MDAT_SPAWN_AGENT=%s\n' "${MDAT_SPAWN_AGENT-}"
 	printf 'MDAT_SPAWN_BARE=%s\n' "${MDAT_SPAWN_BARE-}"
	printf 'HARNESS_ENDPOINT_URL=%s\n' "${HARNESS_ENDPOINT_URL-}"
	printf 'HARNESS_MODEL_MAIN=%s\n' "${HARNESS_MODEL_MAIN-}"
	printf 'HARNESS_MODEL_LIGHT=%s\n' "${HARNESS_MODEL_LIGHT-}"
	printf 'OPENAI_API_KEY=%s\n' "${OPENAI_API_KEY-}"
	printf 'ANTHROPIC_API_KEY=%s\n' "${ANTHROPIC_API_KEY-}"
	printf 'DEEPSEEK_API_KEY=%s\n' "${DEEPSEEK_API_KEY-}"
} > "$RIG_HARNESS_DIR/${MDAT_SPAWN_SESSION_ID:-bare}.log"
RIGHARNESS
chmod +x "$rigHarness"
cp "$rigHarness" "$rigStandardHarness" && printf '\nHARNESS_CREDENTIAL_NAMES="ANTHROPIC_API_KEY OPENAI_API_KEY"\n' >> "$rigStandardHarness" \
	|| rigRefuse "the standard-v1 stub harness could not be made"
cp "$rigHarness" "$rigDeepseekHarness" && printf '\nHARNESS_CREDENTIAL_NAMES="DEEPSEEK_API_KEY"\n' >> "$rigDeepseekHarness" \
	|| rigRefuse "the deepseek stub harness could not be made"
chmod +x "$rigStandardHarness" "$rigDeepseekHarness"
printf '%s\n' "$rigPayer" > "$rigHome/.agents/magic-team/known-workspaces.registry"

## The executing workspace: its own member tier names a preset that only this workspace holds; its team scope
## also carries spawn settings of its own, so any one of them read here would be visible in the answers below.
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK1\nSLACK_CHANNEL_EVENT_ALERT=CRIGALERT\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_SETTINGS_WORKSPACE=payer\nSPAWN_TIER_NORMAL=rig-exec-team\nHARNESS_ENDPOINT_URL=https://exec-workspace.invalid/v1\nHARNESS_MODEL_MAIN=rig-exec-workspace-model\nOPENAI_API_KEY=rig-exec-workspace-openai\nANTHROPIC_API_KEY=rig-exec-workspace-anthropic\nDEEPSEEK_API_KEY=rig-exec-workspace-deepseek\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-exec-member\n' > "$rigWs/.local/.agents/magic-coordinator.agent.env"
printf 'PRESET_CLI_SERVICE=deepseek\nPRESET_ENDPOINT_URL=https://exec-member.invalid/v1\nPRESET_MODEL_OR_MACRO=rig-exec-member-model\nDEEPSEEK_API_KEY=rig-exec-member-key\n' > "$rigWs/.local/.agents/preset-rig-exec-member.agent.env"
printf 'PRESET_CLI_SERVICE=deepseek\nPRESET_ENDPOINT_URL=https://exec-team.invalid/v1\nPRESET_MODEL_OR_MACRO=rig-exec-team-model\nDEEPSEEK_API_KEY=rig-exec-team-key\n' > "$rigWs/.local/.agents/preset-rig-exec-team.agent.env"
## Same-named presets here hold a spawn line of their own: reading the paying preset's extra line from here would leak it.
printf 'PRESET_EXTRA_SPAWN_LINE=rig-exec-workspace-extra-line\n' > "$rigWs/.local/.agents/preset-rig-paid-team.agent.env"
printf 'PRESET_EXTRA_SPAWN_LINE=rig-exec-workspace-extra-line\n' > "$rigWs/.local/.agents/preset-rig-paid-member.agent.env"
## The paying workspace: a team tier, and two presets only it holds. Its member tier is absent until the
## console's own --manager-scope-set writes it.
printf 'SPAWN_TIER_NORMAL=rig-paid-team\n' > "$rigPayer/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=standard-v1\nPRESET_ENDPOINT_URL=https://payer-member.invalid/v1\nPRESET_MODEL_OR_MACRO=rig-paid-member-model\nOPENAI_API_KEY=rig-paid-member-key\n' > "$rigPayer/.local/.agents/preset-rig-paid-member.agent.env"
printf 'PRESET_CLI_SERVICE=deepseek\nPRESET_ENDPOINT_URL=https://payer-team.invalid/v1\nPRESET_MODEL_OR_MACRO=rig-paid-team-model\nDEEPSEEK_API_KEY=rig-paid-team-key\n' > "$rigPayer/.local/.agents/preset-rig-paid-team.agent.env"
chmod 770 "$rigWs/.local/.agents" "$rigPayer/.local/.agents"
chmod 660 "$rigWs/.local/.agents"/*.agent.env "$rigPayer/.local/.agents"/*.agent.env

printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
printf '# rig armed\n' > "$rigSkills/magic-coordinator/magic-coordinator.armed.md"
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig standalone routine fixture\n' > "$rigSkills/magic-team/magic-team.rigpayer.routine.md"
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig standalone routine fixture\n' > "$rigSkills/magic-team/magic-team.standalone.routine.md"
rigBoardStates "$rigData" running || rigRefuse "the board states could not be made in the rig data root"
rigInboxReady "$rigData" magic-coordinator || rigRefuse "the inbox of the rig member could not be made"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigAssert "fixture control: the paying member preset's CLI service exists only in the paying workspace" \
	"$( grep -c '^PRESET_CLI_SERVICE=' "$rigWs/.local/.agents/preset-rig-paid-member.agent.env" 2> /dev/null || : )" 0
rigAssert "fixture control: the executing member preset exists only in the executing workspace" \
	"$( find "$rigPayer/.local/.agents" -name 'preset-rig-exec-member.agent.env' | wc -l | LC_ALL=C tr -d ' ' )" 0
rigAssert "fixture control: the same-named executing presets hold a spawn line the paying ones do not" \
	"$( grep -l '^PRESET_EXTRA_SPAWN_LINE=rig-exec-workspace-extra-line$' "$rigWs"/.local/.agents/preset-rig-paid-*.agent.env | wc -l | LC_ALL=C tr -d ' ' ) $( grep -c '^PRESET_EXTRA_SPAWN_LINE=' "$rigPayer"/.local/.agents/preset-rig-paid-*.agent.env 2> /dev/null | awk -F: '{ held += $2 } END { print held + 0 }' )" "2 0"
rigHeader(){ ## record path, key -- its frontmatter value, or `-`
	LC_ALL=C awk -v wantField="$2" '
		NR == 1 && $0 != "---" { exit ; }
		$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { exit ; } ; next ; }
		index( $0, wantField ": " ) == 1 { print substr( $0, length( wantField ) + 3 ) ; fieldFound = 1 ; exit ; }
		END { if ( ! fieldFound ) { print "-" ; } ; }
	' "$1"
}
rigHarnessValue(){ ## session, key -- what the stub harness recorded for that spawn, or `-`
	LC_ALL=C sed -n "s/^$2=//p" "$rigHarnessDir/$1.log" 2> /dev/null | sed -n 1p
}
rigScopeRun(){ ## the console's scope arguments -- its stdin is rigScopeInput; rc in rigScopeRc
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
		MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_WORKSPACE_MODE=team-rig \
		bash "$rigTool" "$@" ) > "$rigTmp/scope.out" 2> "$rigTmp/scope.err" <<< "$rigScopeInput"
	rigScopeRc=$?
}
rigWaitSettled(){ ## session -- waits for its record to settle; prints its status, or `none`
	local waitLeft=240 waitRecord="$rigWs/.local/agents/spawned/$1/$1.spawn.md" waitStatus=""
	while [ "$waitLeft" -gt 0 ] ; do
		waitStatus="$( [ -f "$waitRecord" ] && rigHeader "$waitRecord" status || printf none )"
		case "$waitStatus" in spawn-succeeded|spawn-failed|spawn-ended-without-close) break ;; esac
		sleep 0.5 ; waitLeft=$(( waitLeft - 1 ))
	done
	printf '%s' "$waitStatus"
}
rigManagerEnv(){ ## the environment a Manager screen start has: no session of its own, the generated console's stub legs
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		RIG_HARNESS_DIR="$rigHarnessDir" MDAT_STANDARDV1_HARNESS="$rigStandardHarness" MDAT_DEEPSEEK_HARNESS="$rigDeepseekHarness" \
		"$@"
}
rigMemberSpawn(){ ## one --manager-spawn-member from the Manager screen's Launchpad form
	rigMemberRc=0 ; rigMemberSession="" ; rigMemberOut=""
	( cd "$rigWs" && rigManagerEnv bash "$rigTool" --manager-spawn-member magic-coordinator --kind standalone --goal "RIG-TASK-TEXT" ) \
		> "$rigTmp/member.out" 2> "$rigTmp/member.err"
	rigMemberRc=$?
	rigMemberOut="$( cat "$rigTmp/member.out" 2> /dev/null )"
	rigMemberSession="$( printf '%s\n' "$rigMemberOut" | awk -F'\t' '$1 == "spawn" { print $2 ; exit ; }' )"
}
rigBareSpawn(){ ## one --manager-spawn-agent from the Manager screen's Launchpad form
	rigBareRc=0 ; rigBareRow="" ; rigBareEndsBefore="$( grep -c 'bare-spawn ended' "$rigWs/.local/agents/bare-spawn.log" 2> /dev/null || : )"
	rm -f -- "$rigHarnessDir/bare.log"
	( cd "$rigWs" && rigManagerEnv bash "$rigTool" --manager-spawn-agent --goal "RIG-TASK-TEXT" ) \
		> "$rigTmp/bare.out" 2> "$rigTmp/bare.err"
	rigBareRc=$?
	rigBareRow="$( cat "$rigTmp/bare.out" 2> /dev/null )"
	rigBareLeft=240
	while [ "$rigBareLeft" -gt 0 ] ; do
		if [ -s "$rigHarnessDir/bare.log" ] && [ "$( grep -c 'bare-spawn ended' "$rigWs/.local/agents/bare-spawn.log" 2> /dev/null || : )" -gt "$rigBareEndsBefore" ] ; then break ; fi
		sleep 0.5 ; rigBareLeft=$(( rigBareLeft - 1 ))
	done
}
rigMemberScenario(){ ## label, expected preset, expected cli, expected credential holder/key, endpoint, model, key name, key value, other key
	rigMemberSpawn
	rigAssert "$1: the Manager member start succeeds and reports a session" "$rigMemberRc:$([ -n "$rigMemberSession" ] && printf session || printf none)" "0:session"
	[ -n "$rigMemberSession" ] || rigRefuse "$1: the Manager member start reported no session (rc=$rigMemberRc): $( tail -3 "$rigTmp/member.err" 2> /dev/null | tr '\n' ' ' )"
	rigRecord="$rigWs/.local/agents/spawned/$rigMemberSession/$rigMemberSession.spawn.md"
	rigStatus="$( rigWaitSettled "$rigMemberSession" )"
	[ "$rigStatus" = "spawn-succeeded" ] || rigRefuse "$1: the Manager member record settled as '$rigStatus', not spawn-succeeded: $( tail -3 "$rigTmp/member.err" 2> /dev/null | tr '\n' ' ' )"
	sleep 1
	rigAssert "$1: the record names the paying workspace" "$( rigHeader "$rigRecord" paying-workspace )" "payer"
	rigAssert "$1: the record names the paying preset" "$( rigHeader "$rigRecord" preset )" "$2"
	rigAssert "$1: the record names the paying service" "$( rigHeader "$rigRecord" cli )" "$3"
	rigAssert "$1: the record names the paying credential" "$( rigHeader "$rigRecord" credential )" "$4"
	rigAssert "$1: the console exported the paying endpoint" "$( rigHarnessValue "$rigMemberSession" HARNESS_ENDPOINT_URL )" "$5"
	rigAssert "$1: the console exported the paying model" "$( rigHarnessValue "$rigMemberSession" HARNESS_MODEL_MAIN )" "$6"
	rigAssert "$1: the console exported the paying credential" "$( rigHarnessValue "$rigMemberSession" "$7" )" "$8"
	rigAssert "$1: no other credential key was exported" "$( rigHarnessValue "$rigMemberSession" "$9" )" ""
	rigAssert "$1: the real console ran the harness unattended, as the member" \
		"$( rigHarnessValue "$rigMemberSession" MDAT_SESSION_UNATTENDED ):$( rigHarnessValue "$rigMemberSession" MDAT_SPAWN_AGENT )" "true:magic-coordinator"
	rigAssert "$1: no executing-workspace setting reached the console's harness" \
		"$( grep -c 'rig-exec' "$rigHarnessDir/$rigMemberSession.log" 2> /dev/null || : )" 0
	rigAssert "$1: the credential value is not in the record" "$( grep -c -F -- "$8" "$rigRecord" 2> /dev/null || : )" 0
}
rigBareScenario(){ ## label, expected endpoint, expected model, expected key name, expected key value, other key
	rigBareSpawn
	rigAssert "$1: the Manager bare-agent start succeeds and reports one spawned agent" \
		"$rigBareRc $( printf '%s\n' "$rigBareRow" | awk -F'\t' '{ print $1, ($2 ~ /^[0-9]+$/ ? "pid" : "nopid"), $3 ; }' )" "0 spawn-agent pid configured"
	rigAssert "$1: the Manager bare-agent start ran the console harness" "$( [ -s "$rigHarnessDir/bare.log" ] && echo yes || echo no )" "yes"
	rigAssert "$1: the console exported the paying endpoint" "$( rigHarnessValue bare HARNESS_ENDPOINT_URL )" "$2"
	rigAssert "$1: the console exported the paying model" "$( rigHarnessValue bare HARNESS_MODEL_MAIN )" "$3"
	rigAssert "$1: the console exported the paying credential" "$( rigHarnessValue bare "$4" )" "$5"
	rigAssert "$1: no other credential key was exported" "$( rigHarnessValue bare "$6" )" ""
	rigAssert "$1: the real console ran the harness unattended and bare, as no member" \
		"$( rigHarnessValue bare MDAT_SESSION_UNATTENDED ):$( rigHarnessValue bare MDAT_SPAWN_BARE ):$( rigHarnessValue bare MDAT_SPAWN_AGENT )" "true:true:"
	rigAssert "$1: no executing-workspace setting reached the console's harness" \
		"$( grep -c 'rig-exec' "$rigHarnessDir/bare.log" 2> /dev/null || : )" 0
}

echo "-- 1. before any member tier: the Manager entry points use the paying workspace's team tier --"
rigMemberScenario "Manager member, team tier" "rig-paid-team" "deepseek" "preset-rig-paid-team/DEEPSEEK_API_KEY" \
	"https://payer-team.invalid/v1" "rig-paid-team-model" "DEEPSEEK_API_KEY" "rig-paid-team-key" "OPENAI_API_KEY"
rigBareScenario "Manager bare agent, team tier" "https://payer-team.invalid/v1" "rig-paid-team-model" \
	"DEEPSEEK_API_KEY" "rig-paid-team-key" "OPENAI_API_KEY"

echo "-- 2. the paying member tier is set through the console's scope operation, and the Manager member start uses its preset --"
rigExecMemberBefore="$( cksum < "$rigWs/.local/.agents/magic-coordinator.agent.env" )"
rigScopeInput="rig-paid-member" ; rigScopeRun --manager-scope-set agents:magic-coordinator SPAWN_TIER_NORMAL
rigAssert "the console saves the member tier in the paying workspace" \
	"$rigScopeRc $( grep -c '^SPAWN_TIER_NORMAL=rig-paid-member$' "$rigPayer/.local/.agents/magic-coordinator.agent.env" 2> /dev/null || : )" "0 1"
rigAssert "the save reports the saved row" "$( grep -c '^saved' "$rigTmp/scope.out" || : )" 1
rigAssert "the save does not change the executing workspace's member tier" \
	"$( cksum < "$rigWs/.local/.agents/magic-coordinator.agent.env" )" "$rigExecMemberBefore"
rigMemberScenario "Manager member, member tier" "rig-paid-member" "standard-v1" "preset-rig-paid-member/OPENAI_API_KEY" \
	"https://payer-member.invalid/v1" "rig-paid-member-model" "OPENAI_API_KEY" "rig-paid-member-key" "ANTHROPIC_API_KEY"
rigBareScenario "Manager bare agent, paying member tier set: its team tier still pays" "https://payer-team.invalid/v1" "rig-paid-team-model" \
	"DEEPSEEK_API_KEY" "rig-paid-team-key" "OPENAI_API_KEY"

echo "-- 3. the console unsets the paying member tier and the Manager entry points use the paying team tier again --"
## Clear the executing member tier it had for the D17 case, so the old unset's wrong-file check cannot find it.
printf 'HARNESS_STREAM_ATTEMPTS=3\n' > "$rigWs/.local/.agents/magic-coordinator.agent.env"
rigExecMemberBefore="$( cksum < "$rigWs/.local/.agents/magic-coordinator.agent.env" )"
rigScopeInput="" ; rigScopeRun --manager-scope-unset agents:magic-coordinator SPAWN_TIER_NORMAL
rigAssert "the console removes the member tier from the paying workspace" \
	"$rigScopeRc $( grep -c '^SPAWN_TIER_NORMAL=' "$rigPayer/.local/.agents/magic-coordinator.agent.env" 2> /dev/null || : )" "0 0"
rigAssert "the unset reports the removal of the tier" "$( LC_ALL=C tr '\t' ' ' < "$rigTmp/scope.out" )" "removed agents:magic-coordinator SPAWN_TIER_NORMAL"
rigAssert "the unset does not change the executing workspace's member tier" \
	"$( cksum < "$rigWs/.local/.agents/magic-coordinator.agent.env" )" "$rigExecMemberBefore"
rigMemberScenario "Manager member, team tier after unset" "rig-paid-team" "deepseek" "preset-rig-paid-team/DEEPSEEK_API_KEY" \
	"https://payer-team.invalid/v1" "rig-paid-team-model" "DEEPSEEK_API_KEY" "rig-paid-team-key" "OPENAI_API_KEY"
rigBareScenario "Manager bare agent, team tier after unset" "https://payer-team.invalid/v1" "rig-paid-team-model" \
	"DEEPSEEK_API_KEY" "rig-paid-team-key" "OPENAI_API_KEY"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN MANAGER PAYER CONSOLE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'SPAWN_MANAGER_PAYER_CONSOLE: OK (%d assertions, offline, real console + stub harness)\n' "$rigPassCount"
