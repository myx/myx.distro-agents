#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on the settings of the `rig-client` mode: a rig URL, asked by the configuration check (`--config-check`) in that mode and in no other. A client proves itself by a key
## pair and holds no token, so no token is asked or known. Held:
##   1. in `rig-client` mode with no URL set, the check fails and names the URL once, and names no token
##   2. in `just-agents` mode and in `team-rig` mode with no URL set, the check names no URL
##   3. in `rig-client` mode with a URL of a known scheme, the check names no URL and passes
##   4. a URL with no carrier scheme, or with clear text (`http://` or `ws://`) off loopback, is named as a fault, and one on loopback is not
##   5. the option catalogue knows the URL and not a token
##   6. the URL is no setting of a system whose settings a workspace may borrow from another: a Slack key is (the control), the URL is not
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
rigNamed(){ ## output, the key -- how many lines name that key as failed
	printf '%s\n' "$1" | grep -c -E "^$2: FAIL" || :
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

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WORKSPACE MODE MIDDLE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WORKSPACE_MODE_MIDDLE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
