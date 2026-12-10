#!/usr/bin/env bash
## The rig's `awk` and `cat`: a call that names RIG_HOLD_NAME waits until two stand in RIG_HOLD_DIR, never on a clock;
## then the real binary of its own name, RIG_REAL_AWK or RIG_REAL_CAT, runs it.
if [ -n "${RIG_HOLD_NAME:-}" ] ; then
	case " $* " in *"$RIG_HOLD_NAME"*)
		: > "$RIG_HOLD_DIR/arrived.$$"
		holdNo=0
		while [ "$( ls "$RIG_HOLD_DIR" 2> /dev/null | grep -c "^arrived\." )" -lt 2 ] && [ "$holdNo" -lt 150 ] ; do holdNo=$(( holdNo + 1 )) ; sleep 0.2 ; done
	;; esac
fi
case "${0##*/}" in awk) exec "$RIG_REAL_AWK" "$@" ;; cat) exec "$RIG_REAL_CAT" "$@" ;; esac
