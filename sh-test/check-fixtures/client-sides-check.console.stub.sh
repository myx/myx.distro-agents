#!/usr/bin/env bash
## --cli-configured stand-in of a workspace's console: records where it was started and the member set root it was given, under
## $RIG_SCENARIO, by the label in console.label beside it, and writes MDAT_SPAWN_LAUNCH_MARKER.
IFS= read -r consoleLabel < "${0%/*}/console.label"
printf '%s\n' "$MMDAPP" > "$RIG_SCENARIO/launched.$consoleLabel"
printf '%s=%s\n' "${MDAT_SPAWN_AGENT:-none}" "${MDAT_SKILLSET_ROOT:-unset}" >> "$RIG_SCENARIO/roots.$consoleLabel"
cat > /dev/null
printf '📦 SubagentHandback\n'
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
