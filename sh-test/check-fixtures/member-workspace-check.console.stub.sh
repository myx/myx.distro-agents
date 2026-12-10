#!/usr/bin/env bash
## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records where it was started.
## AgentsMemberWorkspaceCheck installs it once per workspace, __LABEL__ replaced by that workspace's label.
printf '%s\n' "$MMDAPP" > "$RIG_SCENARIO/launched.__LABEL__"
printf '%s=%s\n' "${MDAT_SPAWN_AGENT:-none}" "${MDAT_SKILLSET_ROOT:-unset}" >> "$RIG_SCENARIO/roots.__LABEL__"
cat > "$RIG_SCENARIO/brief.__LABEL__"
printf "📦 SubagentHandback\n"
printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"
