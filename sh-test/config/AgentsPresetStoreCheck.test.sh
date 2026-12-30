#!/usr/bin/env bash
## Behavioural check on the preset mechanism: a preset is one settings block of its own, `preset-<name>`, a sibling of the scopes of the members and of magic-team, which the same tools dump (the digest) and edit (--agents-config-option), the one writer with the write check of AgentsTools.Preset.decl.include before it. Every call runs against a rig workspace with MMDAPP at the rig, so the settings of the real workspace are never read or written (the last section asserts it), and no whole credential value of the rig may appear on either stream.
## Held: A the block form, the digest and the reader; B the CLI services and no other; C lower-case names; D extend (present, not itself, no loop; an extending preset's CLI service is not editable); E what an extending preset inherits; F model or macro, effort, input cache time, restart threshold, endpoint, extra spawn line; G the credentials of the selected CLI service and no other, each service reading the leg it names (a leg's file name taken plain and with its camel-case words split by a hyphen: `standard-v1` is AgentsStandardV1Harness.sh); H a preset key stands in a preset and in no other scope; I a value from stdin is checked as one in argv and written whole; J the catalogue describes each key.
## Offline: the rig workspace alone.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the dispatcher is not at the origin this workspace resolves: $rigTool"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPresetStoreCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigTmp/home" "$rigTmp/skills" "$rigTmp/bin"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl" ; chmod +x "$rigTmp/bin/curl"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## Every output of every call, kept to look for a whole secret in at the end.
: > "$rigTmp/all.out"
rigRc=0
rigRun(){ ## arguments of the dispatcher -- output on stdout, rc in rigRc (a call made in this shell, not in a substitution)
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" ${rigAs:+MDAT_SPAWN_AGENT="$rigAs"} bash "$rigTool" "$@" ) > "$rigTmp/run.out" 2> "$rigTmp/run.err" < /dev/null
	rigRc=$?
	cat "$rigTmp/run.out" "$rigTmp/run.err" >> "$rigTmp/all.out"
}
rigRunStdin(){ ## value, arguments -- the value on stdin
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" bash "$rigTool" "${@:2}" ) > "$rigTmp/run.out" 2> "$rigTmp/run.err" <<< "$1"
	rigRc=$?
	cat "$rigTmp/run.out" "$rigTmp/run.err" >> "$rigTmp/all.out"
}
rigSet(){ ## preset, key, value -- the rc of the write
	rigRun --agents-config-option "preset-$1" --upsert "$2" "$3" ; printf '%s' "$rigRc"
}
rigGet(){ ## preset, key -- what the tooling's own reader gives, from the file only (no file made)
	[ -f "$rigWs/.local/.agents/preset-$1.agent.env" ] || return 0
	rigRun --agents-config-option "preset-$1" --select "$2" ; cat "$rigTmp/run.out"
}
rigHas(){ ## preset, key -- `yes` where the block holds a line of that key
	LC_ALL=C grep -q -e "^$2=" "$rigWs/.local/.agents/preset-$1.agent.env" 2> /dev/null && printf yes || printf no
}
rigEffective(){ ## preset, key -- AgentsToolsPresetEffective, called as a function of the include; its text and ` rc=<rc>`
	local effOut effRc
	effOut="$( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDSC_CMD=rig-check bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.Preset.decl.include" && AgentsToolsPresetEffective "$MMDAPP" "$1" "$2"
	' rig "$1" "$2" 2>&1 )"
	effRc=$?
	printf '%s rc=%s' "$effOut" "$effRc"
}
rigCredKeys(){ ## cli service -- AgentsToolsPresetCredentialKeys, called as a function of the include; its words and ` rc=<rc>`
	local credOut credRc
	credOut="$( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDSC_CMD=rig-check bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/settings/AgentsTools.Preset.decl.include" && AgentsToolsPresetCredentialKeys "$1"
	' rig "$1" 2>&1 )"
	credRc=$?
	printf '%s rc=%s' "$credOut" "$credRc"
}
rigSecretA="sk-RIGantCRED-Qw7ZpL3xV9tR2mBk4Hs8NfD1"
rigSecretB="oauth-RIGtokenCRED-5yTgHn0LcX6aVu3PqZ8w"
rigSecretC="scwRIGdeepseekCRED-9aB3cD5eF7gH1jK"

echo "-- A. a preset is a block of its own, listed and read by the tools that already are the family's --"
rigAssert "the write into preset-lab-claude is accepted"                         "$( rigSet lab-claude PRESET_CLI_SERVICE claude )" 0
rigAssert "the block is a file of its own, among the scopes"                      "$( [ -f "$rigWs/.local/.agents/preset-lab-claude.agent.env" ] && printf yes )" yes
rigAssert "in the mode of a scope (660)"                                          "$( LC_ALL=C ls -l "$rigWs/.local/.agents/preset-lab-claude.agent.env" | LC_ALL=C cut -c1-10 )" "-rw-rw----"
rigAssert "the reader of the scopes reads its key"                                "$( rigGet lab-claude PRESET_CLI_SERVICE )" claude
rigRun --manager-config-digest scopes
rigAssert "the digest lists it as a scope of its own, with its key and value"      "$( awk -F'\t' '$1 == "line" && $2 == "scopes" && $3 == "preset-lab-claude" && $4 == "PRESET_CLI_SERVICE" { print $5, $6 ; }' "$rigTmp/run.out" )" "set claude"

echo "-- B. the CLI services, and no other --"
rigOk=0
for rigService in claude copilot grok gemini scaleway standard-v1 deepseek local claude-native copilot-native grok-native ; do
	[ "$( rigSet "svc-$rigService" PRESET_CLI_SERVICE "$rigService" )" = 0 ] && [ "$( rigGet "svc-$rigService" PRESET_CLI_SERVICE )" = "$rigService" ] && rigOk=$(( rigOk + 1 ))
done
rigAssert "each CLI service is accepted and stored"                             "$rigOk" 11
rigAssert "a word that is none of them is refused"                                "$( rigSet sou-bad PRESET_CLI_SERVICE chatgpt )" 1
rigAssert "and nothing was written"                                               "$( rigHas sou-bad PRESET_CLI_SERVICE )" no
rigSet sou-bad PRESET_CLI_SERVICE "RIGBOGUS-pasted-secret-Zq81" > /dev/null
rigAssert "a refusal repeats nothing that was given"                              "$( cat "$rigTmp/run.out" "$rigTmp/run.err" | grep -c -F -e 'RIGBOGUS-pasted-secret-Zq81' )" 0

echo "-- C. a preset's name is lower-case --"
rigAssert "a name with an upper-case letter is refused"                           "$( rigSet Sou-Upper PRESET_CLI_SERVICE claude )" 1
rigAssert "and no block was made for it"                                          "$( ls "$rigWs/.local/.agents" | LC_ALL=C grep -c -i -e 'upper' )" 0

echo "-- D. extend: a preset that is there, not itself, no loop; the CLI service of an extending preset is not editable --"
rigAssert "a preset extends a preset that is there"                               "$( rigSet lab-claude-haiku PRESET_EXTEND lab-claude )" 0
rigAssert "the extension is stored"                                               "$( rigGet lab-claude-haiku PRESET_EXTEND )" lab-claude
rigAssert "a preset that is not there is refused"                                 "$( rigSet sou-orphan PRESET_EXTEND sou-nothing )" 1
rigAssert "a preset extending itself is refused"                                  "$( rigSet lab-claude PRESET_EXTEND lab-claude )" 1
rigAssert "a loop (the parent extending its child) is refused"                    "$( rigSet lab-claude PRESET_EXTEND lab-claude-haiku )" 1
rigAssert "a name with an upper-case letter is refused as a parent"               "$( rigSet lab-claude-opus PRESET_EXTEND Sou-Claude )" 1
rigAssert "where a preset extends, its CLI service is not editable"               "$( rigSet lab-claude-haiku PRESET_CLI_SERVICE grok )" 1
rigAssert "and the extending preset holds none of its own"                        "$( rigHas lab-claude-haiku PRESET_CLI_SERVICE )" no
rigAssert "a preset with a CLI service of its own cannot start to extend"          "$( rigSet svc-grok PRESET_EXTEND lab-claude )" 1
rigRun --agents-config-option preset-lab-claude-haiku --delete PRESET_EXTEND
rigAssert "the extension is taken off by a delete"                                "$( rigHas lab-claude-haiku PRESET_EXTEND )$rigRc" no0
rigAssert "then its CLI service is editable again"                                "$( rigSet lab-claude-haiku PRESET_CLI_SERVICE grok )" 0
rigRun --agents-config-option preset-lab-claude-haiku --delete PRESET_CLI_SERVICE
rigSet lab-claude-haiku PRESET_EXTEND lab-claude > /dev/null

echo "-- E. what an extending preset inherits --"
rigSet lab-claude PRESET_EXTRA_SPAWN_LINE "Answer in short sentences; the tools are named as they are." > /dev/null
rigSet lab-claude PRESET_INPUT_CACHE_TIME 1h > /dev/null
rigSet lab-claude PRESET_MODEL_OR_MACRO normal > /dev/null
rigSet lab-claude-haiku PRESET_MODEL_OR_MACRO low > /dev/null
rigSet lab-claude-micro PRESET_EXTEND lab-claude-haiku > /dev/null
rigAssert "the CLI service is the parent's"                                       "$( rigEffective lab-claude-haiku PRESET_CLI_SERVICE )" "claude rc=0"
rigAssert "a key the preset does not hold is the parent's"                        "$( rigEffective lab-claude-haiku PRESET_INPUT_CACHE_TIME )" "1h rc=0"
rigAssert "the extra spawn line is inherited too"                                 "$( rigEffective lab-claude-haiku PRESET_EXTRA_SPAWN_LINE )" "Answer in short sentences; the tools are named as they are. rc=0"
rigAssert "a key the preset holds stands ahead of the parent's"                   "$( rigEffective lab-claude-haiku PRESET_MODEL_OR_MACRO )" "low rc=0"
rigAssert "and the parent keeps its own"                                          "$( rigEffective lab-claude PRESET_MODEL_OR_MACRO )" "normal rc=0"
rigAssert "two steps up: the grandparent's CLI service and cache time"            "$( rigEffective lab-claude-micro PRESET_CLI_SERVICE ) $( rigEffective lab-claude-micro PRESET_INPUT_CACHE_TIME )" "claude rc=0 1h rc=0"
rigAssert "the extension itself is never inherited"                               "$( rigEffective lab-claude-micro PRESET_EXTEND ) $( rigEffective lab-claude PRESET_EXTEND )" "lab-claude-haiku rc=0  rc=0"
printf 'PRESET_EXTEND=lab-claude\nPRESET_CLI_SERVICE=grok\n' > "$rigWs/.local/.agents/preset-sou-hand.agent.env"
rigAssert "a CLI service planted in an extending preset is ignored: the parent's is the value" "$( rigEffective sou-hand PRESET_CLI_SERVICE )" "claude rc=0"
printf 'PRESET_EXTEND=sou-loop-b\n' > "$rigWs/.local/.agents/preset-sou-loop-a.agent.env" ; printf 'PRESET_EXTEND=sou-loop-a\n' > "$rigWs/.local/.agents/preset-sou-loop-b.agent.env"
rigAssert "a loop planted by hand ends, with the reason, and not at the end of time" "$( rigEffective sou-loop-a PRESET_MODEL_OR_MACRO | LC_ALL=C sed -e 's/.*longer than [0-9]*: .*loops/LOOP/' )" "LOOP rc=1"
rigAssert "a parent that is not there is said"                                    "$( printf 'PRESET_EXTEND=sou-gone\n' > "$rigWs/.local/.agents/preset-sou-lost.agent.env" ; rigEffective sou-lost PRESET_EFFORT | grep -c -e 'preset sou-gone is not configured' )" 1

echo "-- F. the model or macro, the effort, the cache time and the context size, the endpoint, the extra spawn line --"
rigOk=0
for rigMacro in low easy normal default high hard claude-sonnet-5-5 ; do [ "$( rigSet lab-model PRESET_MODEL_OR_MACRO "$rigMacro" )" = 0 ] && rigOk=$(( rigOk + 1 )) ; done
rigAssert "every macro and a model name are accepted"                          "$rigOk" 7
rigAssert "a value with a space is refused"                                       "$( rigSet lab-model PRESET_MODEL_OR_MACRO 'claude sonnet' )" 1
rigAssert "an empty macro is refused (taking it off is a delete)"                 "$( rigSet lab-model PRESET_MODEL_OR_MACRO '' )" 1
rigOk=0
for rigEffort in low default normal high hard none ; do [ "$( rigSet lab-model PRESET_EFFORT "$rigEffort" )" = 0 ] && rigOk=$(( rigOk + 1 )) ; done
rigAssert "every effort is accepted"                                         "$rigOk" 6
rigAssert "any other is refused"                                                  "$( rigSet lab-model PRESET_EFFORT max )" 1
rigAssert "the input cache time takes 5m and 1h"                              "$( rigSet lab-model PRESET_INPUT_CACHE_TIME 5m )$( rigSet lab-model PRESET_INPUT_CACHE_TIME 1h )" 00
rigAssert "and nothing else: 1H, 2h, 30m, a number of seconds, a word, a unit alone"   "$( for rigTime in 1H 2h 30m 300 3600 abc h m 5m1h ; do rigSet lab-model PRESET_INPUT_CACHE_TIME "$rigTime" ; done )" 111111111
rigSet lab-model PRESET_INPUT_CACHE_TIME 2h > /dev/null
rigAssert "a refusal names the values it takes and repeats nothing it was given"          "$( grep -c -e 'is one of: 5m, 1h' "$rigTmp/run.err" )$( grep -c -F -e '2h' "$rigTmp/run.err" )" 10
rigAssert "the stored value is still the last good one"                              "$( rigGet lab-model PRESET_INPUT_CACHE_TIME )" 1h
rigAssert "the context size takes a whole number of tokens"                       "$( rigSet lab-model PRESET_CONTEXT_MAX_SIZE 200000 )" 0
rigAssert "a number written otherwise is refused (word, zero, sign, fraction)"     "$( rigSet lab-model PRESET_CONTEXT_MAX_SIZE abc )$( rigSet lab-model PRESET_CONTEXT_MAX_SIZE 0 )$( rigSet lab-model PRESET_CONTEXT_MAX_SIZE -5 )$( rigSet lab-model PRESET_CONTEXT_MAX_SIZE 1.5 )" 1111
rigAssert "both keys are named in the preset code, the catalogue, the console, its scope reader and wizard, the harness reader, its model table, the plain agent's start and the legs that point at it" "$( cd "$rigOrigin/myx/myx.distro-agents" && grep -rl --exclude='*.keep' -e PRESET_INPUT_CACHE_TIME -e PRESET_CONTEXT_MAX_SIZE sh-lib sh-scripts | sed 's|.*/||' | LC_ALL=C sort | tr '\n' ' ' )" "AgentsConsoleShellScript.template.sh AgentsCopilotHarness.sh AgentsHarnessLimits.decl.include AgentsHarnessModelTable.decl.include AgentsManagerScreen.Wizards.py AgentsStandardV1Harness.sh AgentsTools.ManagerScopeAgents.decl.include AgentsTools.ManagerWizard.decl.include AgentsTools.MemberWorkspace.Settings.decl.include AgentsTools.OpSpawnPlainAgent.exec.include AgentsTools.OwnerSetupOptionSpec.decl.include AgentsTools.Preset.decl.include AgentsTools.PresetErrCache.exec.include AgentsTools.PresetListRows.decl.include AgentsTools.PresetOverlayBody.exec.include AgentsTools.PresetPlainAgentChosen.decl.include AgentsTools.PresetWriteCheck.decl.include AgentsTools.SpawnEntry.prelude AgentsUniversalHarness.sh "
rigAssert "the endpoint: https is taken"                                          "$( rigSet lab-model PRESET_ENDPOINT_URL https://api.example.com/v1 )" 0
rigOk=0
for rigUrl in http://127.0.0.1 http://127.0.0.1:8181/v1 http://localhost:8181/v1 'http://[::1]:8181/v1' ; do [ "$( rigSet lab-model PRESET_ENDPOINT_URL "$rigUrl" )" = 0 ] && rigOk=$(( rigOk + 1 )) ; done
rigAssert "and http for the loopback server alone, in each of its forms"      "$rigOk" 4
rigAssert "http to another host, another scheme and a space are refused"           "$( rigSet lab-model PRESET_ENDPOINT_URL http://example.com/v1 )$( rigSet lab-model PRESET_ENDPOINT_URL ftp://example.com/v1 )$( rigSet lab-model PRESET_ENDPOINT_URL 'https://example.com/a b' )" 111
rigAssert "an empty endpoint is refused (taking it off is a delete)"               "$( rigSet lab-model PRESET_ENDPOINT_URL '' )" 1
rigAssert "the stored endpoint is still the last one taken"                        "$( rigGet lab-model PRESET_ENDPOINT_URL )" 'http://[::1]:8181/v1'
rigAssert "the extra spawn line, one line with spaces and an = in it, is accepted"  "$( rigSet lab-model PRESET_EXTRA_SPAWN_LINE 'Think step by step; prefer a=b over c.' )" 0
rigAssert "and is stored whole"                                                   "$( rigGet lab-model PRESET_EXTRA_SPAWN_LINE )" "Think step by step; prefer a=b over c."
rigAssert "two lines are refused"                                                 "$( rigSet lab-model PRESET_EXTRA_SPAWN_LINE "$( printf 'one\ntwo' )" )" 1
rigAs=keeper-rig
rigAssert "a member's session cannot write it"                                    "$( rigSet lab-model PRESET_EXTRA_SPAWN_LINE 'a member wrote this' )" 1
rigRun --agents-config-option preset-lab-model --delete PRESET_EXTRA_SPAWN_LINE
rigAssert "nor delete it"                                                         "$rigRc $( rigHas lab-model PRESET_EXTRA_SPAWN_LINE )" "1 yes"
rigAs=""
rigAssert "the other keys a member's session writes by the same operation are checked as any other" "$( rigAs=keeper-rig ; rigSet lab-model PRESET_EFFORT low )" 0
rigAssert "the owner (no member's session) can write it"                          "$( rigSet lab-model PRESET_EXTRA_SPAWN_LINE 'the owner wrote this' )" 0

echo "-- G. the credentials of the selected CLI service, and no other; never printed --"
rigAssert "claude: its two credentials are accepted"                              "$( rigSet lab-claude ANTHROPIC_API_KEY "$rigSecretA" )$( rigSet lab-claude CLAUDE_CODE_OAUTH_TOKEN "$rigSecretB" )" 00
rigAssert "the credential is stored whole"                                        "$( grep -c -x -F -e "ANTHROPIC_API_KEY=$rigSecretA" "$rigWs/.local/.agents/preset-lab-claude.agent.env" )" 1
rigAssert "scaleway: its one credential is accepted"                              "$( rigSet sou-scaleway PRESET_CLI_SERVICE scaleway )$( rigSet sou-scaleway SCALEWAY_API_KEY "$rigSecretC" )" 00
rigAssert "a credential of another CLI service is refused"                        "$( rigSet sou-scaleway ANTHROPIC_API_KEY "$rigSecretA" )" 1
rigAssert "and is not stored"                                                     "$( rigHas sou-scaleway ANTHROPIC_API_KEY )" no
rigAssert "a preset with no CLI service takes no credential"                      "$( rigSet sou-none ANTHROPIC_API_KEY "$rigSecretA" )" 1
rigAssert "a native service has the credentials of its leg"                       "$( rigSet sou-native PRESET_CLI_SERVICE claude-native )$( rigSet sou-native ANTHROPIC_API_KEY "$rigSecretA" )" 00
rigAssert "gemini has no leg, so no credential is taken yet"                      "$( rigSet lab-gemini PRESET_CLI_SERVICE gemini )$( rigSet lab-gemini ANTHROPIC_API_KEY "$rigSecretA" )" 01
rigAssert "standard-v1 reads its leg: the two names AgentsStandardV1Harness.sh declares"  "$( rigCredKeys standard-v1 )" "ANTHROPIC_API_KEY OPENAI_API_KEY rc=0"
rigOk=0
for rigLeg in claude:ANTHROPIC_API_KEY\ CLAUDE_CODE_OAUTH_TOKEN copilot:COPILOT_GITHUB_TOKEN grok:XAI_API_KEY gemini: scaleway:SCALEWAY_API_KEY deepseek:DEEPSEEK_API_KEY local:LOCAL_AI_API_KEY claude-native:ANTHROPIC_API_KEY\ CLAUDE_CODE_OAUTH_TOKEN copilot-native:COPILOT_GITHUB_TOKEN grok-native:XAI_API_KEY ; do
	[ "$( rigCredKeys "${rigLeg%%:*}" )" = "${rigLeg#*:} rc=0" ] && rigOk=$(( rigOk + 1 ))
done
rigAssert "and every other service still reads its own leg's names, a native service its leg's"  "$rigOk" 10
rigAssert "a service naming no leg returns nothing, and does not fail"              "$( rigCredKeys rig-no-such-service )" " rc=0"
rigAssert "a preset on standard-v1 takes both of its credentials"                  "$( rigSet sou-standard PRESET_CLI_SERVICE standard-v1 )$( rigSet sou-standard ANTHROPIC_API_KEY "$rigSecretA" )$( rigSet sou-standard OPENAI_API_KEY "$rigSecretB" )" 000
rigAssert "and refuses a credential of another CLI service"                        "$( rigSet sou-standard XAI_API_KEY "$rigSecretC" )" 1
rigAssert "an extending preset takes the credentials of the inherited service"    "$( rigSet lab-claude-sonnet PRESET_EXTEND lab-claude )$( rigSet lab-claude-sonnet CLAUDE_CODE_OAUTH_TOKEN "$rigSecretB" )$( rigSet lab-claude-sonnet SCALEWAY_GEMMA "$rigSecretC" )" 001
rigRun --manager-config-digest scopes
rigAssert "the digest shows a credential of a preset in the one form (first quarter, then *)" "$( awk -F'\t' '$1 == "line" && $3 == "preset-lab-claude" && $4 == "ANTHROPIC_API_KEY" { print $5 ; }' "$rigTmp/run.out" )" "secret-set"
rigAssert "the digest does not give the extra spawn line a credential's form"        "$( awk -F'\t' '$1 == "line" && $3 == "preset-lab-model" && $4 == "PRESET_EXTRA_SPAWN_LINE" { print $5 ; }' "$rigTmp/run.out" )" "set"

echo "-- H. a preset key stands in a preset; every other key and scope is written as it was --"
printf 'SPAWN_CLI_SERVICE=claude\n' > "$rigWs/.local/.agents/magic-team.agent.env" ; printf '# member\n' > "$rigWs/.local/.agents/keeper-rig.agent.env"
rigAssert "PRESET_EFFORT in magic-team is refused"                                "$( rigRun --agents-config-option magic-team --upsert PRESET_EFFORT low ; printf '%s' "$rigRc" )" 1
rigAssert "PRESET_EXTRA_SPAWN_LINE in a member's scope is refused"                "$( rigRun --agents-config-option keeper-rig --upsert PRESET_EXTRA_SPAWN_LINE x ; printf '%s' "$rigRc" )" 1
rigAssert "neither scope holds it"                                                "$( grep -c -e '^PRESET_' "$rigWs/.local/.agents/magic-team.agent.env" "$rigWs/.local/.agents/keeper-rig.agent.env" | tr '\n' ' ' )" "$rigWs/.local/.agents/magic-team.agent.env:0 $rigWs/.local/.agents/keeper-rig.agent.env:0 "
rigAssert "an ordinary key is written into magic-team as it was"                  "$( rigRun --agents-config-option magic-team --upsert WAIT_ROUND_SECONDS 120 ; printf '%s' "$rigRc" ; rigRun --agents-config-option magic-team --select WAIT_ROUND_SECONDS ; cat "$rigTmp/run.out" )" 0120
rigAssert "and into a member's scope"                                             "$( rigRun --agents-config-option keeper-rig --upsert SLACK_USER_TOKEN "$rigSecretA" ; printf '%s' "$rigRc" )" 0
rigAssert "SPAWN_CLI_SERVICE is no setting any more: a write is refused, naming SPAWN_TIER_NORMAL, and the old line stands"  "$( rigRun --agents-config-option magic-team --upsert SPAWN_CLI_SERVICE grok ; printf '%s' "$rigRc" ) $( grep -c -x -e 'SPAWN_CLI_SERVICE=claude' "$rigWs/.local/.agents/magic-team.agent.env" ) $( grep -c -F -e 'SPAWN_TIER_NORMAL' "$rigTmp/run.err" )" "1 1 1"
rigAssert "the old line is not read, whatever it says: no CLI service, and the default is the caller's"  "$( rigRun --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; cat "$rigTmp/run.out" )|$( rigRun --agents-config-option magic-team --select-default SPAWN_CLI_SERVICE dflt ; cat "$rigTmp/run.out" )" "|dflt"
rigAssert "and the old line may be deleted"                                       "$( rigRun --agents-config-option magic-team --delete SPAWN_CLI_SERVICE ; printf '%s' "$rigRc" ) $( grep -c -e '^SPAWN_CLI_SERVICE=' "$rigWs/.local/.agents/magic-team.agent.env" )" "0 0"

echo "-- I. a value taken from stdin is checked as one in argv, and written whole --"
rigRunStdin "grok" --agents-config-option preset-lab-grok --upsert-from-stdin PRESET_CLI_SERVICE
rigAssert "a good value from stdin is written"                                    "$rigRc $( rigGet lab-grok PRESET_CLI_SERVICE )" "0 grok"
rigRunStdin "chatgpt" --agents-config-option preset-lab-grok --upsert-from-stdin PRESET_CLI_SERVICE
rigAssert "a bad one is refused, and the stored value stands"                     "$rigRc $( rigGet lab-grok PRESET_CLI_SERVICE )" "1 grok"
rigRunStdin "$rigSecretA" --agents-config-option preset-lab-grok --upsert-from-stdin XAI_API_KEY
rigAssert "a credential from stdin is written whole"                              "$rigRc $( grep -c -x -F -e "XAI_API_KEY=$rigSecretA" "$rigWs/.local/.agents/preset-lab-grok.agent.env" )" "0 1"
rigRunStdin "a line for the model" --agents-config-option preset-lab-grok --upsert-from-stdin PRESET_EXTRA_SPAWN_LINE
rigAssert "the extra spawn line from stdin is written whole"                      "$rigRc $( rigGet lab-grok PRESET_EXTRA_SPAWN_LINE )" "0 a line for the model"

echo "-- J. the catalogue describes each key --"
rigCatalogue(){ ( . "$rigOrigin/myx/myx.distro-agents/sh-lib/config/AgentsTools.OwnerSetupOptionSpec.decl.include" ; AgentsToolsOwnerSetupOptionSpec "$1" ) ; }
rigAssert "each key is in the catalogue, in no one scope, plain"     "$( for rigKey in PRESET_EXTEND PRESET_CLI_SERVICE PRESET_MODEL_OR_MACRO PRESET_EFFORT PRESET_INPUT_CACHE_TIME PRESET_CONTEXT_MAX_SIZE PRESET_EXTRA_SPAWN_LINE ; do rigCatalogue "$rigKey" | LC_ALL=C cut -d'|' -f1,3 ; done | LC_ALL=C sort | uniq -c | tr -s ' ' )" " 7 -|plain"
rigAssert "the model's text says a native CLI is passed no model"                 "$( rigCatalogue PRESET_MODEL_OR_MACRO | grep -c -e 'native CLI is passed no model' )" 1
rigAssert "the extra line's text says the human-owner writes it and nobody else"   "$( rigCatalogue PRESET_EXTRA_SPAWN_LINE | grep -c -e 'human-owner writes it' )" 1
rigAssert "the context size's text says it is the restart threshold, the cache time's says the two lifetimes it takes"  "$( rigCatalogue PRESET_CONTEXT_MAX_SIZE | grep -c -e 'restarts' )$( rigCatalogue PRESET_INPUT_CACHE_TIME | grep -c -e 'Stored only' )$( rigCatalogue PRESET_INPUT_CACHE_TIME | grep -c -e '5m' -e '1h' )" 101

echo "-- guard: no whole secret on any stream; the real workspace untouched --"
rigAssert "no whole credential of the rig appears in any output"                  "$( grep -c -F -e "$rigSecretA" -e "$rigSecretB" -e "$rigSecretC" "$rigTmp/all.out" )" 0
rigAssert "the real workspace holds no block made by this check (none holds a credential of the rig)"  "$( grep -l -F -e "$rigSecretA" -e "$rigSecretB" -e "$rigSecretC" "${MMDAPP%/}/.local/.agents"/*.agent.env 2> /dev/null | wc -l | tr -d ' ' )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PRESET STORE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PRESET_STORE: OK (%d assertions, offline)\n' "$rigPassCount"
