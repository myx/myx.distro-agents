#!/usr/bin/env bash
## The agents tool of the rig origin of the asking-tools checks: the real one under RIG_REAL_ORIGIN, whose escalation read says the
## verdict word before RETURNED, and whose wait gives an unknown first line where the scenario holds `odd-wait`.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
export MDLT_ORIGIN="$RIG_REAL_ORIGIN"
rigReal="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
if [ "${1:-}" = "--wait-for-input" ] && [ -f "$RIG_SCENARIO/odd-wait" ] ; then "$rigReal" "$@" | sed "1s/.*/WAIT-RESULT: REWOUND/" ; exit 0 ; fi
[ "${1:-}" = "--intern-op-escalation-read" ] || exec "$rigReal" "$@"
rigRc=0
rigOut="$( "$rigReal" "$@" )" || rigRc=$?
case "$rigOut" in *"VERDICT: RETURNED"*) printf '%s\n' "$2" >> "$RIG_SCENARIO/old-word-reads" ;; esac
printf '%s\n' "$rigOut" | sed 's/^VERDICT: RETURNED$/VERDICT: UNCLASSIFIED/'
exit "$rigRc"
