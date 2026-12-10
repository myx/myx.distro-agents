#!/bin/sh
## The rig's `ps`: a whole-host listing is answered from ps.list beside its folder, each line only while its pid lives; other
## calls go to ps.real. It keeps its environment in ps.env, and fails every call while the file ps.fails stands.
[ ! -e "${0%/*}/../ps.fails" ] || exit 1
env > "${0%/*}/../ps.env" 2> /dev/null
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
