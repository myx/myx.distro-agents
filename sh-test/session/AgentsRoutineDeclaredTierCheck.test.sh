#!/usr/bin/env bash
## Behavioural check on what a start does with a tier and an effort it is told to take: a routine's own declaration in its
## `executors:` entry (`executors: rig-keeper (light)`, `(effort:high)`), an item's `model-tier:` and an item's `thinking:`.
## A routine names a tier and an effort only, never a model or a preset: the tier picks the workspace's tier key
## (SPAWN_TIER_LOW, _NORMAL, _HIGH, the member's ahead of the team's), and a declared effort stands in place of the key's own.
## Held, against the spawn proxy with a console stand-in that records what its environment says, the prepare-brief op, and
## the one reader of a declaration (AgentsToolsPresetDeclaredSpec):
##   1. a routine with no declaration starts on the member's tier key, with no effort asked (the control every other row is read against)
##   2. `(light)`, `(low)` and `(heavy)` start on the key of that tier
##   3. `(effort:high)` leaves the member's tier key as it is and asks the effort; `(light,effort:none)` does both; magic-team's reaches the member
##   4. the reader takes a tier word and an effort, leaves out any other word (a preset, a model, a misspelt effort) and says so once
##   5. an item's `model-tier: low|high` picks the light or heavy key, and stands ahead of the routine's tier
##   6. an item's `thinking: off` asks no effort (none) and `on` leaves it, as `--thinking` does for a plain agent
##   7. a service the start names stands ahead of the routine's tier, and an item's effort ahead of the routine's
##   8. the brief of a start is made for the CLI of the tier the routine declares, so it and the spawn read one CLI
## Offline: a fake console, a fake curl; every start an `env -i` child, in this rig's own tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigTest/check-fixtures/rig-temp.include.sh" || rigRefuse "the rig's temp fixture is missing from the package"
rigTmp="$( rigTempDir AgentsRoutineDeclaredTierCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2>/dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigSkills="$rigTmp/skills" ; rigData="$rigTmp/data" ; rigAgents="$rigWs/.local/.agents"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigAgents" "$rigTmp/bin" "$rigTmp/home" "$rigSkills/magic-team" "$rigSkills/rig-keeper" "$rigSkills/magic-coordinator"
rigBoardStates "$rigData" backlog
cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

## The console the proxy launches: records the preset and the effort its environment carries, then hands back.
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli) arm and --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records what its environment says.' \
	'cat > "$RIG_SCENARIO/brief"' \
	'{ printf "preset=%s\n" "${MDAT_SPAWN_PRESET-unset}" ; printf "effort=%s\n" "${MDAT_SPAWN_EFFORT-unset}" ; } > "$RIG_SCENARIO/seen"' \
	'printf "📦 PostHandback\n"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"
for rigMember in magic-coordinator rig-keeper ; do
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
	printf '# rig armed\n' > "$rigSkills/$rigMember/$rigMember.armed.md"
done
printf 'PRESET_CLI_SERVICE=claude-native\n' > "$rigAgents/preset-rig-low.agent.env"
printf 'PRESET_CLI_SERVICE=claude\nANTHROPIC_API_KEY=rig-not-a-credential\n' > "$rigAgents/preset-rig-norm.agent.env"
printf 'PRESET_CLI_SERVICE=grok\nXAI_API_KEY=rig-not-a-credential\n' > "$rigAgents/preset-rig-high.agent.env"
## No event-track channel: a start that has one leaves its batch poster running after the check, which the runner counts as a leak.
## The team's three tier keys, and the member's own normal key with an effort: the tier a routine declares is read against these.
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_LOW=rig-low\nSPAWN_TIER_NORMAL=rig-norm\nSPAWN_TIER_HIGH=rig-high:low\n' > "$rigAgents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-norm:low\n' > "$rigAgents/rig-keeper.agent.env"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRoutine(){ ## the executors value of the rig routine
	{
		printf -- '---\ntype: routine\nexecutors: %s\nmaintainers: rig-keeper\nrequires-session-kind: standalone\nruns-at: none\n---\n' "$1"
		printf '# rig-keeper.tierdecl.routine -- the actual procedure\n\n# Summary\n\nA rig routine.\n\n# Opening steps\n\n1. **open**: open.\n\n# Steps\n\n1. **work**: work.\n\n# Closure steps\n\n1. **close**: close.\n\n'
		printf "# Routine's local procedures\n\nNone.\n\n# Routine's local rules\n\nNone.\n\n# Routine-specific tooling\n\nNone.\n\n# Maintainer Notes\n\nNone.\n"
	} > "$rigSkills/rig-keeper/rig-keeper.tierdecl.routine.md"
}
rigItem(){ ## item name, frontmatter lines -- one board item of backlog, by the board's own writer
	printf -- '---\ntype: task\n%s\n---\n\nRIG-ITEM-TEXT\n' "$2" | rigStoreItem "$rigData" board backlog "$1.md"
}
rigSpawn(){ ## the start's own arguments; what the console recorded is read by rigLine
	: > "$rigTmp/brief" ; rm -f "$rigTmp/seen"
	chmod -R u+w -- "$rigWs/.local/agents" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TMP="$rigTmp" RIG_FN="$rigTool" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy rig-keeper --session-new --dispatch-doc:none --wait --context rig-declared-tier "$@"
		' rig-spawn "$@" <<< "RIG-TASK-TEXT" > "$rigTmp/spawn.out" 2>&1
}
rigSeen(){ ## key -- a line of what the console recorded; a variable that was not there reads as an empty one
	LC_ALL=C sed -n "s/^$1=//p" "$rigTmp/seen" 2> /dev/null | head -1 | sed 's/^unset$//'
}
rigLine(){ ## the preset and the effort the console recorded, or `refused`
	[ -s "$rigTmp/seen" ] || { printf 'refused'; return 0; }
	printf '%s|%s' "$( rigSeen preset )" "$( rigSeen effort )"
}
rigDecl(){ ## executors value, member -- what the reader takes of it as `<tier>|<effort>`, then the words it said, in rigDeclOut
	rigDeclOut="$( env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.PresetDeclaredSpec.decl.include" || exit 1
		declTier="" declEffort=""
		AgentsToolsPresetDeclaredSpec declTier declEffort "$1" "$2" || exit 1
		printf "%s|%s" "$declTier" "$declEffort"' rig "$1" "$2" 2>&1 )"
}
rigDeclTaken(){ ## the `<tier>|<effort>` the last rigDecl took: its last line
	printf '%s' "${rigDeclOut##*$'\n'}"
}
rigDeclSaid(){ ## how many words the last rigDecl said of a declaration it left out
	printf '%s\n' "$rigDeclOut" | grep -c "WARNING: the routine's declaration names" || :
}

echo "-- 1. no declaration: the control --"
rigRoutine "rig-keeper"
rigSpawn --routine tierdecl
rigAssert "the member's own normal key, no effort asked" "$( rigLine )" "rig-norm:low|"

echo "-- 2. a declared tier --"
rigRoutine "rig-keeper (light)"
rigSpawn --routine tierdecl
rigAssert "(light) starts on the light key, the team's, the member having none" "$( rigLine )" "rig-low|"
rigRoutine "rig-keeper (low)"
rigSpawn --routine tierdecl
rigAssert "(low) is the light tier" "$( rigLine )" "rig-low|"
rigRoutine "rig-keeper (heavy)"
rigSpawn --routine tierdecl
rigAssert "(heavy) starts on the heavy key, with the effort the key carries" "$( rigLine )" "rig-high:low|"

echo "-- 3. a declared effort --"
rigRoutine "rig-keeper (effort:high)"
rigSpawn --routine tierdecl
rigAssert "(effort:high) asks the effort, and the member's tier key is the one it was" "$( rigLine )" "rig-norm:low|high"
rigRoutine "rig-keeper (light,effort:none)"
rigSpawn --routine tierdecl
rigAssert "a tier and an effort together" "$( rigLine )" "rig-low|none"
rigRoutine "magic-team (effort:high)"
rigSpawn --routine tierdecl
rigAssert "the declaration of magic-team reaches the member" "$( rigLine )" "rig-norm:low|high"

echo "-- 4. the reader of a declaration --"
rigDecl "rig-keeper" rig-keeper
rigAssert "no parenthesis declares nothing, and says nothing" "$( rigDeclTaken ) $( rigDeclSaid )" "| 0"
rigDecl "rig-keeper (high)" rig-keeper
rigAssert "(high) is a tier word" "$( rigDeclTaken ) $( rigDeclSaid )" "high| 0"
rigDecl "rig-keeper (normal)" rig-keeper
rigAssert "(normal) is a tier word" "$( rigDeclTaken ) $( rigDeclSaid )" "normal| 0"
rigDecl "rig-keeper ( light , effort:low )" rig-keeper
rigAssert "the spaces about a word are not part of it" "$( rigDeclTaken ) $( rigDeclSaid )" "light|low 0"
rigDecl "magic-coordinator (light)" rig-keeper
rigAssert "an entry of another member declares nothing for this one" "$( rigDeclTaken ) $( rigDeclSaid )" "| 0"
rigDecl "rig-keeper (effort:hihg)" rig-keeper
rigAssert "a misspelt effort is left out and said once" "$( rigDeclTaken ) $( rigDeclSaid )" "| 1"
rigDecl "rig-keeper (preset:rig-high)" rig-keeper
rigAssert "a preset named by a routine is left out and said once" "$( rigDeclTaken ) $( rigDeclSaid )" "| 1"
rigDecl "rig-keeper (model:opus,light)" rig-keeper
rigAssert "a model is left out and said once, the tier beside it is taken" "$( rigDeclTaken ) $( rigDeclSaid )" "light| 1"

echo "-- 5. an item's model-tier --"
rigItem task-rig-tier-high "model-tier: high"
rigItem task-rig-tier-low "model-tier: low"
rigItem task-rig-tier-none "owner: rig-keeper"
rigSpawn --from-board task-rig-tier-high.md
rigAssert "model-tier: high starts on the heavy key" "$( rigLine )" "rig-high:low|"
rigSpawn --from-board task-rig-tier-low.md
rigAssert "model-tier: low starts on the light key" "$( rigLine )" "rig-low|"
rigSpawn --from-board task-rig-tier-none.md
rigAssert "control: an item with no model-tier starts on the member's key" "$( rigLine )" "rig-norm:low|"
rigRoutine "rig-keeper (light)"
rigSpawn --routine tierdecl --from-board task-rig-tier-high.md
rigAssert "the item's tier stands ahead of the routine's" "$( rigLine )" "rig-high:low|"
rigSpawn --routine tierdecl --from-board task-rig-tier-none.md
rigAssert "an item naming none leaves the routine's tier" "$( rigLine )" "rig-low|"

echo "-- 6. an item's thinking --"
rigItem task-rig-think-off "thinking: off"
rigItem task-rig-think-on "thinking: on"
rigSpawn --from-board task-rig-think-off.md
rigAssert "thinking: off asks no effort" "$( rigLine )" "rig-norm:low|none"
rigSpawn --from-board task-rig-think-on.md
rigAssert "thinking: on leaves the effort to the key" "$( rigLine )" "rig-norm:low|"
rigRoutine "rig-keeper (effort:high)"
rigSpawn --routine tierdecl --from-board task-rig-think-off.md
rigAssert "thinking: off stands ahead of the routine's effort" "$( rigLine )" "rig-norm:low|none"

echo "-- 7. what stands ahead of a declaration --"
rigItem task-rig-effort-low "effort: low"
rigSpawn --routine tierdecl --from-board task-rig-effort-low.md
rigAssert "an item's effort stands ahead of the routine's" "$( rigLine )" "rig-norm:low|low"
rigRoutine "rig-keeper (light,effort:high)"
rigSpawn --routine tierdecl --spawn-cli-service claude
rigAssert "a service the start names stands ahead of the routine's tier, and the routine's effort is asked" "$( rigLine )" "-claude|high"

echo "-- 8. the brief is made for the CLI of the declared tier --"
rigBrief(){ ## routine's executors value -- how many tools lines the brief prints
	rigRoutine "$1"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_FN="$rigTool" bash -c 'cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-spawn-prepare-brief rig-keeper --routine tierdecl' > "$rigTmp/brief.out" 2> "$rigTmp/brief.err"
	grep -c '^tools: ' "$rigTmp/brief.out" || :
}
rigAssert "control: no declaration, the member's key is a harness preset, so no tools line" "$( rigBrief "rig-keeper" )" "0"
rigAssert "(light) names a native preset, so the brief is the native one" "$( rigBrief "rig-keeper (light)" )" "1"
rigAssert "(heavy) names a harness preset, so no tools line" "$( rigBrief "rig-keeper (heavy)" )" "0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ROUTINE DECLARED TIER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ROUTINE_DECLARED_TIER: OK (%d assertions, offline)\n' "$rigPassCount"
