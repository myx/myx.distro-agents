#!/usr/bin/env bash
## Behavioural check of the root post of a coworking session's thread (sh-lib/templates/session-thread.root.format.md, filled by
## session/AgentsSessionThreadRootFill.awk through the shared template filler). Several rigs post to one team channel, so the root names the
## server the session runs on. Held, run rather than read, with the real template and filler of the package under test:
##   1. THE ROOT NAMES THE SERVER on a line of its own, between the session line and the routines line.
##   2. NO SERVER KNOWN leaves that line out whole: nothing reads `Server:` with no name, and the routines line is still there.
##   3. THE SESSION LINE and the routines line are as they were, so the server is the only thing added.
## Offline: the template and the filler only; nothing is requested.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigRoot(){ ## the server, or empty
	env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" MDLT_ORIGIN="$MDLT_ORIGIN" \
		STR_SESSION_NAME="rig session" STR_STARTED_BY="rig-member" STR_ROUTINES="rig.routine" STR_SERVER="$1" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.ToolingTemplate.decl.include" || exit 9
			AgentsToolsToolingTemplateFill session-thread.root.format.md session/AgentsSessionThreadRootFill.awk'
}

echo "-- 1. the root names the server --"
rigAssert "the second line names the server" "$( rigRoot rig.example.net | sed -n 2p )" "Server: rig.example.net"
rigAssert "the routines line follows it" "$( rigRoot rig.example.net | sed -n 3p )" "Routines: rig.routine"

echo "-- 2. no server known --"
rigAssert "the routines line is still there" "$( rigRoot "" | LC_ALL=C grep -c '^Routines: rig.routine$' || : )" 1
rigAssert "and no line reads Server" "$( rigRoot "" | LC_ALL=C grep -c '^Server:' || : )" 0

echo "-- 3. the rest of the root is as it was --"
rigAssert "the session line" "$( rigRoot rig.example.net | sed -n 1p )" "🧵 Session *rig session*, started by rig-member"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION THREAD ROOT CHECK FAILED: $rigFail of $(( rigPass + rigFail ))" >&2 ; exit 1
fi
printf 'SESSION_THREAD_ROOT: OK (%d assertions, offline)\n' "$rigPass"
