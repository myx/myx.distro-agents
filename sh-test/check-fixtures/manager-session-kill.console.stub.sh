#!/usr/bin/env bash
## The proxy's stand-in console of AgentsManagerSessionKillCheck: `with-word` lists it by --session-id, `with-tree`
## starts children; a resume ends at once. Takes: RIG_TMP, RIG_SCENARIO, and the console.pid it writes there.
## The next line is what the proxy scans a console for.
## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli) -- the stand-in of a console and its CLI
cat > /dev/null
printf '%s\n' "${MDAT_SPAWN_RESUME:-first}" >> "$RIG_SCENARIO/launches"
[ -z "${MDAT_SPAWN_RESUME:-}" ] || exit 0
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
rigBegan="$( LC_ALL=C "$RIG_TMP/bin/ps.real" -o lstart= -p $$ | LC_ALL=C awk 'NF { $1 = $1 ; gsub( / /, "_" ) ; print ; exit ; }' )"
[ ! -e "$RIG_SCENARIO/with-word" ] || printf '%s %s rig-cli --session-id %s\n' "$$" "$rigBegan" "$MDAT_SPAWN_SESSION_ID" >> "$RIG_TMP/ps.list"
if [ -e "$RIG_SCENARIO/with-tree" ] ; then
	sleep "${rigStandSeconds:-14400}" > /dev/null 2>&1 < /dev/null &
	echo "$!" > "$RIG_SCENARIO/server.raw"
	bash -c 'sleep "${rigStandSeconds:-14400}" > /dev/null 2>&1 < /dev/null & echo $! > "$1" ; wait' rig-tool "$RIG_SCENARIO/hung.raw" > /dev/null 2>&1 < /dev/null &
	echo "$!" > "$RIG_SCENARIO/tool.raw"
	while [ ! -s "$RIG_SCENARIO/hung.raw" ] ; do sleep 1 ; done
fi
printf '%s %s\n' "$$" "$rigBegan" > "$RIG_SCENARIO/console.pid"
rigLeft=120
while [ "$rigLeft" -gt 0 ] && [ ! -e "$RIG_SCENARIO/release" ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
echo finished > "$RIG_SCENARIO/console.done"
