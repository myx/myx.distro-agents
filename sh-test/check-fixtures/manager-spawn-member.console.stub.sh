#!/usr/bin/env bash
## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records what it was given.
## Keeps its brief, place, identity and process in $RIG_SCENARIO by run id, hands back, and stays RIG_RUN s or until `release`.
cat > "$RIG_SCENARIO/brief.$MDAT_SPAWN_SESSION_ID"
printf "%s\n" "$MMDAPP" > "$RIG_SCENARIO/where.$MDAT_SPAWN_SESSION_ID"
printf "%s %s %s\n" "${MDAT_SPAWN_AGENT:-none}" "${MDAT_SESSION_ID:-none}" "${MDAT_SKILLSET_ROOT:-unset}" > "$RIG_SCENARIO/who.$MDAT_SPAWN_SESSION_ID"
printf "📦 SubagentHandback\n"
printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"
ps -o pgid= -p $$ | tr -d " " > "$RIG_SCENARIO/pgid.$MDAT_SPAWN_SESSION_ID"
echo $$ > "$RIG_SCENARIO/pid.$MDAT_SPAWN_SESSION_ID"
. "$RIG_SCENARIO/rig-processes.include.sh" 2> /dev/null && rigProcNoteFile "$RIG_SCENARIO/began.$MDAT_SPAWN_SESSION_ID" $$
rigLeft="${RIG_RUN:-0}"
while [ "$rigLeft" -gt 0 ] && [ ! -e "$RIG_SCENARIO/release" ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
echo finished > "$RIG_SCENARIO/done.$MDAT_SPAWN_SESSION_ID"
