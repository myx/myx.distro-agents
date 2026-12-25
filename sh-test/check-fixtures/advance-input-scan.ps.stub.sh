#!/bin/sh
## AgentsAdvanceInputScanStatesCheck's ps, installed as <rig>/ps-bin/ps beside ps.real. A whole-host listing answers
## from <rig>/ps.list (`<pid> <command line>`), a start time of a listed pid from <rig>/ps.started (one `-p` pid, or
## a comma list with `-o pid=` and an optional `-o stat=`), the rest goes to the real ps.
case " $* " in
	*" -A "*)
		case "$*" in
			*pid=*) cat "${0%/*}/../ps.list" 2> /dev/null ;;
			*) sed 's/^[^ ]* //' "${0%/*}/../ps.list" 2> /dev/null ;;
		esac
		exit 0
	;;
	*" lstart= "*)
		rigPsList=""
		for rigPsWord in "$@" ; do rigPsList="$rigPsWord" ; done
		case " $* " in
			*" pid= "*)
				rigPsStat=""
				case " $* " in *" stat= "*) rigPsStat=" S" ;; esac
				for rigPsPid in $( printf '%s' "$rigPsList" | tr ',' ' ' ) ; do
					rigPsLine="$( grep "^$rigPsPid " "${0%/*}/../ps.started" 2> /dev/null )" || :
					if [ -n "$rigPsLine" ] ; then
						printf '%s%s %s\n' "${rigPsLine%% *}" "$rigPsStat" "${rigPsLine#* }"
					elif [ -n "$rigPsStat" ] ; then
						"${0%/*}/ps.real" -o pid= -o stat= -o lstart= -p "$rigPsPid" 2> /dev/null || :
					else
						"${0%/*}/ps.real" -o pid= -o lstart= -p "$rigPsPid" 2> /dev/null || :
					fi
				done
				exit 0
			;;
		esac
		rigPsPid=""
		for rigPsWord in "$@" ; do
			case "$rigPsWord" in ''|*[!0-9]*) ;; *) rigPsPid="$rigPsWord" ;; esac
		done
		rigPsLine="$( grep "^$rigPsPid " "${0%/*}/../ps.started" 2> /dev/null )" || :
		[ -z "$rigPsLine" ] || { printf '%s\n' "${rigPsLine#* }" ; exit 0 ; }
	;;
esac
exec "${0%/*}/ps.real" "$@"
