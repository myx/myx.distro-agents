#!/usr/bin/env bash
## --cli-configured --cli) stand-in: writes MDAT_SPAWN_LAUNCH_MARKER, records where it was started and what the settings it reads answer; hands back, unless RIG_HANDBACK=resume-only and this is the launch.
printf '%s\n' "$MMDAPP" > "$RIG_SCENARIO/launched.HERE"
printf '%s=%s\n' "${MDAT_SPAWN_AGENT:-none}" "${MDAT_SKILLSET_ROOT:-unset}" >> "$RIG_SCENARIO/roots.HERE"
printf "%s\n" "$*" > "$RIG_SCENARIO/args.HERE.${MDAT_SPAWN_RESUME:-launch}"
## The payer this start carries into its session, empty where it carries none: one start per file.
printf '%s\n' "${MDAT_SPAWN_SETTINGS_WORKSPACE:+MDAT_SPAWN_SETTINGS_WORKSPACE=$MDAT_SPAWN_SETTINGS_WORKSPACE}" > "$RIG_SCENARIO/payer.HERE"
rigPaidLine="" ; for rigKey in SPAWN_CLI_SERVICE HARNESS_MODEL_MAIN XAI_API_KEY WEB_ALLOW_PREFIXES ; do rigPaidLine="$rigPaidLine$rigKey=$( "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --agents-config-option magic-team --select "$rigKey" 2> /dev/null ) " ; done
printf "%s\n" "${rigPaidLine% }" > "$RIG_SCENARIO/paid.HERE.${MDAT_SPAWN_RESUME:-launch}"
cat > "$RIG_SCENARIO/brief.HERE"
[ "${RIG_HANDBACK:-}" = resume-only ] && [ "${MDAT_SPAWN_RESUME:-}" != true ] || printf "📦 PostHandback\n"
printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"
