#!/usr/bin/env bash
## --cli-configured and --cli) stand-in: writes MDAT_SPAWN_LAUNCH_MARKER, hands back only when resumed.
printf "%s|%s|%s|%s|%s\n" "$MMDAPP" "$MDAT_SESSION_ID" "$MDAT_SESSION_THREAD" "$*" "${MDAT_SKILLSET_ROOT:-unset}" > "$RIG_SCENARIO/start.${MDAT_SPAWN_RESUME:-launch}"
cat > /dev/null
[ "${MDAT_SPAWN_RESUME:-}" != true ] || printf "📦 SubagentHandback\n"
printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"
