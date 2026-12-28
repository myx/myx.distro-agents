#!/usr/bin/env bash
## Offline check: a console started for a spawn sees none of its caller's client session ids.
## Red: it kept the client's id, so it took on the caller's rules-cut state and marked rule files served for it.
set -u

rigHere="$( cd "$( dirname "$0" )" && pwd -P )" || exit 1
rigInclude="${rigHere%/sh-test}/sh-lib/spawn/AgentsTools.SpawnConsoleLaunch.decl.include"
. "$rigHere/check-fixtures/rig-temp.include.sh" || exit 1
rigWork="$( rigTempDir AgentsSpawnCallerSessionCheck )" || exit 1
trap 'rigTempRemove "$rigWork"' EXIT

[ -f "$rigInclude" ] || { echo "⛔ ERROR: no include at $rigInclude -- refusing to report a result" >&2 ; exit 1 ; }

## The rig's console only reports what it was started with.
printf '%s\n' 'printf "%s\n" "${CLAUDE_CODE_SESSION_ID:-none} ${MDAT_CLIENT_SESSION_ID:-none} ${MDAT_SPAWN_SESSION_ID:-none}"' > "$rigWork/DistroAgentsConsole.sh"

## The launch replaces its process, so it runs in the substitution's own shell.
rigSeen="$(
	MMDAPP="$rigWork"
	export CLAUDE_CODE_SESSION_ID=rig-caller MDAT_CLIENT_SESSION_ID=rig-caller
	. "$rigInclude"
	AgentsToolsSpawnConsoleLaunch MDAT_SPAWN_SESSION_ID=rig-own -- --cli-configured
)"

if [ "$rigSeen" = "none none rig-own" ] ; then
	echo "  PASS  the console sees its own session id and none of its caller's"
	echo "AGENTS_SPAWN_CALLER_SESSION: OK (1 check, offline)"
else
	echo "  FAIL  the console sees its own session id and none of its caller's"
	echo "        actual: $rigSeen"
	echo "AGENTS_SPAWN_CALLER_SESSION: FAILED"
	exit 1
fi
