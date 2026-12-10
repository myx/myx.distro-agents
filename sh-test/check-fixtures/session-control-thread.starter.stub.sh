#!/usr/bin/env bash
## A starter that waits to be let go: in $RIG_STARTER_DIR it starts a thread of $RIG_SESSION, or a bare job ($RIG_STARTS),
## writes that pid to $RIG_TMP/starter.<which>, and ends once the .release file beside it stands.
cd "$RIG_STARTER_DIR" || exit 97
exec 5>&1
if [ "$RIG_STARTS" = "thread" ] ; then
	python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --default-signals HUP,INT,QUIT,PIPE,TERM,USR1,USR2 -- bash "$RIG_TOOL" --intern-session-control --run --session-id "$RIG_SESSION" &
else
	sleep 600 &
fi
echo "$!" > "$RIG_TMP/starter.$RIG_STARTS"
while [ ! -e "$RIG_TMP/starter.$RIG_STARTS.release" ] ; do sleep 0.2 ; done
echo "the starter ends"
