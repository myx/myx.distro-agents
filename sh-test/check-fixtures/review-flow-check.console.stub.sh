#!/bin/sh
## AgentsReviewFlowCheck's console: writes the launch marker the proxy reads as proof, and keeps its stdin per spawn.
## The next line is what the proxy scans a console for.
## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)
[ -z "$MDAT_SPAWN_LAUNCH_MARKER" ] || printf 'claude-native\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
cat >> "$RIG_TMP/console-in.$MDAT_SPAWN_SESSION_ID"
echo rig-child-output
exit 0
