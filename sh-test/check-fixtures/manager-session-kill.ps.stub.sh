#!/bin/sh
## AgentsManagerSessionKillCheck's ps, installed as <rig>/bin/ps beside ps.real and ps-list.awk. A whole-host listing
## (-A without ppid) answers from <rig>/ps.list alone, a line only while its pid is still the process that began
## then; every other call goes to the real ps.
case " $* " in
	*" -A "*)
		case "$*" in *ppid=*) exec "${0%/*}/ps.real" "$@" ;; esac
		rigPsList="${0%/*}/../ps.list"
		rigPsPids="$( awk '{ printf "%s%s", ( NR > 1 ? "," : "" ), $1 ; }' "$rigPsList" 2> /dev/null )"
		[ -n "$rigPsPids" ] || exit 0
		rigPsWith=no ; case "$*" in *pid=*) rigPsWith=yes ;; esac
		LC_ALL=C "${0%/*}/ps.real" -o pid=,lstart= -p "$rigPsPids" 2> /dev/null | awk -v withPid="$rigPsWith" -f "${0%/*}/ps-list.awk" - "$rigPsList"
		exit 0
	;;
esac
exec "${0%/*}/ps.real" "$@"
