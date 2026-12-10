#!/bin/sh
## The ps of AgentsPermissionHoldsCheck: the whole-host listing is $RIG_PS_LIST (id, then command line); every other call goes to $RIG_PS_REAL.
case " $* " in
	*" -A "*)
		case "$*" in
			*pid=*) cat "$RIG_PS_LIST" 2> /dev/null ;;
			*) sed 's/^[^ ]* //' "$RIG_PS_LIST" 2> /dev/null ;;
		esac
		exit 0
	;;
esac
exec "$RIG_PS_REAL" "$@"
