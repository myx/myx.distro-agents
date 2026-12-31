#!/usr/bin/env bash
## AgentsOrdinaryStartCheck's console: the shared dummy agent CLI of the ordinary-start tests.
## Needs no model and no network. It reads the dispatch on stdin, checks member, tier, preset, workspace, task text
## and run environment, and prints one TEST-OK or TEST-FAIL line on stdout. A member spawn also prints the PostHandback
## marker the proxy reads, so a fresh run is never read as a handback-missing resume.
## The next line is what the proxy scans a console for.
## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)
[ -z "${MDAT_SPAWN_LAUNCH_MARKER:-}" ] || printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
rigTask="$( cat )"
rigWrong=""
case "${MDAT_SPAWN_BARE:-}" in
	true) : ;; ## a plain agent has no member
	*) [ -n "${MDAT_SPAWN_AGENT:-}" ] || rigWrong="${rigWrong:+$rigWrong, }member is empty" ;;
esac
[ -n "${MDAT_SPAWN_PRESET:-}" ] || rigWrong="${rigWrong:+$rigWrong, }tier/preset is empty"
[ -n "${MMDAPP:-}" ] || rigWrong="${rigWrong:+$rigWrong, }workspace is empty"
case "$rigTask" in *[![:space:]]*) ;; *) rigWrong="${rigWrong:+$rigWrong, }task text is empty" ;; esac
[ -n "${MDLT_ORIGIN:-}" ] || rigWrong="${rigWrong:+$rigWrong, }origin is empty"
rigTaskFirst="$( printf '%s\n' "$rigTask" | sed -n 1p )"
if [ -n "${RIG_SCENARIO:-}" ] ; then
	printf 'member=%s\npreset=%s\nbare=%s\nws=%s\ntask=%s\n' "${MDAT_SPAWN_AGENT:-}" "${MDAT_SPAWN_PRESET:-}" "${MDAT_SPAWN_BARE:-}" "${MMDAPP:-}" "$rigTaskFirst" >> "$RIG_SCENARIO/start-env"
	if [ -n "$rigWrong" ] ; then
		printf 'TEST-FAIL: %s\n' "$rigWrong" | tee -a "$RIG_SCENARIO/start-results"
	else
		printf 'TEST-OK\n' | tee -a "$RIG_SCENARIO/start-results"
	fi
else
	[ -z "$rigWrong" ] && printf 'TEST-OK\n' || printf 'TEST-FAIL: %s\n' "$rigWrong"
fi
case "${MDAT_SPAWN_BARE:-}" in true) ;; *) printf '📦 PostHandback\n' ;; esac
exit 0
