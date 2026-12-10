#!/bin/sh
## AgentsReviewFlowCheck's ps, installed as <rig>/bin/ps beside ps.real. A whole-host listing (-A without ppid)
## answers from <rig>/ps.list, lines of "<pid> <command>" whose pid still lives; every other call goes to the real ps.
case " $* " in
	*" -A "*)
		case "$*" in *ppid=*) exec "${0%/*}/ps.real" "$@" ;; esac
		while read -r rigPsPid rigPsLine ; do
			kill -0 "$rigPsPid" 2> /dev/null || continue
			case "$*" in
				*pid=*) printf '%s %s\n' "$rigPsPid" "$rigPsLine" ;;
				*) printf '%s\n' "$rigPsLine" ;;
			esac
		done < "${0%/*}/../ps.list"
		exit 0
	;;
esac
exec "${0%/*}/ps.real" "$@"
