#!/bin/sh
## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli) -- the stand-in of a console and its CLI
## The stand-in console keeps its brief in $RIG_TMP, adds its run to $RIG_TMP/launches and waits until $RIG_TMP/release.
cat > "$RIG_TMP/brief.$MDAT_SPAWN_SESSION_ID"
printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"
rigHow=brief ; [ -z "${MDAT_HARNESS_RESUME_CONTEXT:-}" ] || { rigHow="context:$MDAT_HARNESS_RESUME_CONTEXT" ; : > "$MDAT_HARNESS_RESUME_MARKER" ; }
printf "%s %s %s\n" "$MDAT_SPAWN_SESSION_ID" "${MDAT_SESSION_ID:-none}" "$rigHow" >> "$RIG_TMP/launches"
rigLeft=3600
while [ "$rigLeft" -gt 0 ] && [ ! -e "$RIG_TMP/release" ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
exit 0
