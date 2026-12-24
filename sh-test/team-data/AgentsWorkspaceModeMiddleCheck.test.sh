#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on the settings of the `rig-client` mode: a rig URL and the key of the workspace, asked by the configuration check (`--config-check`) in that mode and in no other. A client proves itself by a key
## pair and holds no token, so no token is asked or known. Held:
##   1. in `rig-client` mode with no URL set, the check fails and names the URL once, and names no token
##   2. in `just-agents` mode and in `team-rig` mode with no URL set, the check names no URL
##   3. in `rig-client` mode with a URL of a known scheme, the check names no URL and passes
##   4. a URL with no carrier scheme, or with clear text (`http://` or `ws://`) off loopback, is named as a fault, and one on loopback is not
##   5. the option catalogue knows the URL and not a token
##   6. the URL is no setting of a system whose settings a workspace may borrow from another: a Slack key is (the control), the URL is not
##   7. in `rig-client` mode with no key of the workspace, or with its private or its public file alone, the check fails, names the key once and says which operation makes it; with the key
##      made by that operation it passes; in the other two modes no key is named
## Offline: a rig of this check's own, a `curl` that refuses to run, no network. Every call is an `env -i` child that refuses to run outside this rig's tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
[ -x "$rigFn" ] || { echo "⛔ ERROR: dispatcher not found: $rigFn -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWorkspaceModeMiddleCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## A workspace of its own: the tier of the agent CLI set, so nothing but the keys under test can fail the check; the settings the caller adds follow.
PATH=/usr/bin:/bin command -v ssh-keygen > /dev/null 2>&1 || { echo "⛔ ERROR: this machine has no ssh-keygen -- refusing to report a result" >&2 ; exit 1 ; }
rigWorkspace(){ ## name, the settings lines to add (optional)
	rigDir="$rigTmp/$1"
	mkdir -p "$rigDir/ws/.local/.agents" "$rigDir/data" "$rigDir/bin" "$rigDir/home/.claude/skills/magic-coordinator" "$rigDir/home/.claude/skills/magic-team"
	printf '# magic-coordinator\n' > "$rigDir/home/.claude/skills/magic-coordinator/SKILL.md"
	printf 'SPAWN_TIER_NORMAL=rig-cli\n%s' "${2:+$2
}" > "$rigDir/ws/.local/.agents/magic-team.agent.env"
	printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigDir/ws/.local/.agents/preset-rig-cli.agent.env"
	printf '#!/bin/sh\necho "RIG: curl refused" >&2\nexit 7\n' > "$rigDir/bin/curl"
	chmod +x "$rigDir/bin/curl"
}
## One `--config-check` in the mode given: its output, and its status on the line after.
rigCheck(){ ## mode
	env -i MDAT_WORKSPACE_MODE="$1" HOME="$rigDir/home" PATH="$rigDir/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigDir/ws" MDAT_DATA_ROOT="$rigDir/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigDir/home/.claude/skills" RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree: $MMDAPP" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && bash "$RIG_FN" --config-check' < /dev/null 2>&1
	printf 'rc=%s\n' "$?"
}
## The key of the workspace in rigDir, made by the key operation of the tooling, as an owner makes it.
rigGenerate(){
	env -i MDAT_WORKSPACE_MODE=rig-client HOME="$rigDir/home" PATH="$rigDir/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigDir/ws" MDAT_DATA_ROOT="$rigDir/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigDir/home/.claude/skills" RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree: $MMDAPP" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && bash "$RIG_FN" --manager-keys-generate rig-client' < /dev/null > /dev/null 2>&1
}
rigNamed(){ ## output, the key -- how many lines name that key as failed
	printf '%s\n' "$1" | grep -c -E "^$2: FAIL" || :
}
rigWarned(){ ## output, the key -- how many lines name that key as a warning
	printf '%s\n' "$1" | grep -c -E "^$2: WARN" || :
}

echo "-- 1. a rig client with no URL --"
rigWorkspace nokeys
rigOut="$( rigCheck rig-client )"
rigAssert "the check fails, names the URL once, and names no token" "$( printf '%s\n' "$rigOut" | tail -n 1 ):$( rigNamed "$rigOut" MDAT_RIG_URL ):$( rigNamed "$rigOut" MDAT_RIG_TOKEN )" "rc=1:1:0"

echo "-- 2. the other modes, with no URL, name none --"
rigOut="$( rigCheck just-agents )"
rigAssert "just-agents: no URL is named, and the check passes" "$( printf '%s\n' "$rigOut" | tail -n 1 ):$( rigNamed "$rigOut" MDAT_RIG_URL )" "rc=0:0"
rigOut="$( rigCheck team-rig )"
rigAssert "team-rig: no URL is named, and a missing team key is (the control: the probe sees a failed line)" "$( rigNamed "$rigOut" MDAT_RIG_URL ):$( rigNamed "$rigOut" SLACK_CHANNEL_MAGIC_TEAM )" "0:1"

echo "-- 3. a rig client with a URL --"
rigWorkspace https 'MDAT_RIG_URL=https://rig.invalid'
rigGenerate
rigOut="$( rigCheck rig-client )"
rigAssert "https: no URL is named, and the check passes" "$( printf '%s\n' "$rigOut" | tail -n 1 ):$( rigNamed "$rigOut" MDAT_RIG_URL )" "rc=0:0"
rigWorkspace wss 'MDAT_RIG_URL=wss://rig.invalid'
rigOut="$( rigCheck rig-client )"
rigAssert "wss: no URL is named" "$( rigNamed "$rigOut" MDAT_RIG_URL )" 0
rigWorkspace ssh 'MDAT_RIG_URL=ssh://rig-client@rig.invalid:24022'
rigOut="$( rigCheck rig-client )"
rigAssert "ssh with a user and a port: no URL is named" "$( rigNamed "$rigOut" MDAT_RIG_URL )" 0

echo "-- 4. a URL that is no carrier --"
rigWorkspace ftp 'MDAT_RIG_URL=ftp://rig.invalid'
rigOut="$( rigCheck rig-client )"
rigAssert "a scheme that names no carrier is a fault of the URL" "$( rigNamed "$rigOut" MDAT_RIG_URL )" 1
rigWorkspace clear 'MDAT_RIG_URL=http://rig.invalid'
rigOut="$( rigCheck rig-client )"
rigAssert "clear text off loopback is a fault of the URL" "$( rigNamed "$rigOut" MDAT_RIG_URL )" 1
rigWorkspace loop 'MDAT_RIG_URL=http://127.0.0.1:8080'
rigOut="$( rigCheck rig-client )"
rigAssert "clear text on loopback is not" "$( rigNamed "$rigOut" MDAT_RIG_URL )" 0
rigGenerate
rigOut="$( rigCheck rig-client )"
rigAssert "clear text on loopback is a warning, once, that says so, and the check still passes" "$( rigWarned "$rigOut" MDAT_RIG_URL ):$( printf '%s\n' "$rigOut" | grep -c 'clear text' ):$( printf '%s\n' "$rigOut" | tail -n 1 )" "1:1:rc=0"
rigWorkspace wsloop 'MDAT_RIG_URL=ws://localhost:8081/rig/link'
rigOut="$( rigCheck rig-client )"
rigAssert "ws:// on loopback is a warning too" "$( rigWarned "$rigOut" MDAT_RIG_URL )" 1
for rigSafe in https wss ssh ; do
	rigWorkspace "safe-$rigSafe" "MDAT_RIG_URL=$rigSafe://rig.invalid"
	rigOut="$( rigCheck rig-client )"
	rigAssert "$rigSafe: no warning about the carrier" "$( rigWarned "$rigOut" MDAT_RIG_URL )" 0
done

echo "-- 5. the option catalogue --"
rigSpec(){ ## key -- the catalogue's line of a key, or nothing
	( . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.OwnerSetupOptionSpec.decl.include" && AgentsToolsOwnerSetupOptionSpec "$1" ) 2> /dev/null
}
rigAssert "it knows the URL as a plain setting and a Slack token as a secret (the controls), and no rig token" "$( rigSpec MDAT_RIG_URL | cut -d'|' -f3 ):$( rigSpec SLACK_BOT_TOKEN | cut -d'|' -f3 ):$( rigSpec MDAT_RIG_TOKEN | wc -c | tr -d ' ' )" "plain:secret:0"

echo "-- 6. no borrowing --"
rigSystemOf(){ ## key
	( MDLT_ORIGIN="$MDLT_ORIGIN" . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.MemberWorkspace.Settings.decl.include" && AgentsToolsMemberWorkspaceSettingsSettingSystemOf "$1" ) 2> /dev/null
}
rigAssert "a Slack key belongs to a system (the control), and the URL does not" "$( rigSystemOf SLACK_USER_TOKEN ):$( rigSystemOf MDAT_RIG_URL ):" "SLACK_::"

echo "-- 7. the key of the workspace --"
rigWorkspace nokey 'MDAT_RIG_URL=https://rig.invalid'
rigOut="$( rigCheck rig-client )"
rigAssert "a URL and no key: the check fails, names the key once, says which operation makes it, and names no URL" "$( printf '%s\n' "$rigOut" | tail -n 1 ):$( rigNamed "$rigOut" RIG_CLIENT_KEY ):$( printf '%s\n' "$rigOut" | grep -c -F -- '--manager-keys-generate rig-client' || : ):$( rigNamed "$rigOut" MDAT_RIG_URL )" "rc=1:1:1:0"
rigGenerate
rigOut="$( rigCheck rig-client )"
rigAssert "the key made by that operation: the check passes and names no key (control: the same workspace failed a step before)" "$( printf '%s\n' "$rigOut" | tail -n 1 ):$( rigNamed "$rigOut" RIG_CLIENT_KEY )" "rc=0:0"
rm -f "$rigDir/ws/.local/agents/rig-client/key.pub"
rigOut="$( rigCheck rig-client )"
rigAssert "a private file alone is no key: named" "$( rigNamed "$rigOut" RIG_CLIENT_KEY )" 1
rigGenerate
rm -f "$rigDir/ws/.local/agents/rig-client/key"
rigOut="$( rigCheck rig-client )"
rigAssert "a public file alone is no key: named" "$( rigNamed "$rigOut" RIG_CLIENT_KEY )" 1
rigWorkspace nokey-other 'MDAT_RIG_URL=https://rig.invalid'
rigAssert "no key is named in just-agents mode or in team-rig mode, where none stands" "$( rigNamed "$( rigCheck just-agents )" RIG_CLIENT_KEY ):$( rigNamed "$( rigCheck team-rig )" RIG_CLIENT_KEY )" "0:0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WORKSPACE MODE MIDDLE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WORKSPACE_MODE_MIDDLE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
