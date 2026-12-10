#!/bin/sh
## AgentsAdvanceInputScanStatesCheck's ps, installed as <rig>/ps-bin/ps beside ps.real. A whole-host listing answers
## from <rig>/ps.list (`<pid> <command line>`), a start time of a listed pid from <rig>/ps.started, the rest goes to
## the real ps.
case " $* " in
	*" -A "*)
		case "$*" in
			*pid=*) cat "${0%/*}/../ps.list" 2> /dev/null ;;
			*) sed 's/^[^ ]* //' "${0%/*}/../ps.list" 2> /dev/null ;;
		esac
		exit 0
	;;
	*" lstart= "*)
		rigPsPid=""
		for rigPsWord in "$@" ; do
			case "$rigPsWord" in ''|*[!0-9]*) ;; *) rigPsPid="$rigPsWord" ;; esac
		done
		rigPsLine="$( grep "^$rigPsPid " "${0%/*}/../ps.started" 2> /dev/null )" || :
		[ -z "$rigPsLine" ] || { printf '%s\n' "${rigPsLine#* }" ; exit 0 ; }
	;;
esac
exec "${0%/*}/ps.real" "$@"
