#!/usr/bin/env bash
## Behavioural check that the client's own WebFetch, refused in a native session, is refused with a route every caller can take
## (sh-lib/client-hooks/deny-native-tool-reroute.sh). Held:
##   1. THE REFUSAL NAMES THE ESTATE'S FETCH TOOL, for a caller that holds it.
##   2. AND A ROUTE FOR A CALLER THAT DOES NOT, such as a client fetch subagent: it hands the URL back to the caller that started it.
##   3. control: a spawned session of the estate keeps its own WebFetch, so the refusal is the native session's alone.
## Red before the change: the refusal named a tool a fetch subagent does not hold, so every fetch it made was refused and it read nothing.
## Offline: the hook is run as the client runs it, its tool name as the argument and a payload on stdin.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHook="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client-hooks/deny-native-tool-reroute.sh"
[ -f "$rigHook" ] || { echo "⛔ ERROR: the reroute hook is not in the package: $rigHook -- refusing to report a result" >&2 ; exit 1 ; }
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigPayload='{"tool_name":"WebFetch","tool_input":{"url":"https://example.org/","prompt":"what is it"}}'
rigNative="$( printf '%s\n' "$rigPayload" | env -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT bash "$rigHook" WebFetch 2> /dev/null )"
rigSpawned="$( printf '%s\n' "$rigPayload" | env MDAT_SPAWN_SESSION_ID=rig-spawn bash "$rigHook" WebFetch 2> /dev/null )"

echo "-- 1. the refusal names the estate's fetch tool --"
rigAssert "it is a deny" "$( case "$rigNative" in (*'"deny"'*) printf deny ;; (*) printf other ;; esac )" deny
rigAssert "naming mcp__myx_distro__WebFetch" "$( case "$rigNative" in (*mcp__myx_distro__WebFetch*) printf named ;; (*) printf none ;; esac )" named

echo "-- 2. and a route for a caller that does not hold it --"
rigAssert "the URL goes back to the caller that started it" "$( case "$rigNative" in (*'hands the URL and its question back to the caller'*) printf route ;; (*) printf none ;; esac )" route

echo "-- 3. control: a spawned session keeps its own WebFetch --"
rigAssert "nothing is said, which the client reads as allow" "[$rigSpawned]" "[]"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ CLIENT HOOK FETCH ROUTE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'CLIENT_HOOK_FETCH_ROUTE: OK (%d assertions, offline)\n' "$rigPass"
