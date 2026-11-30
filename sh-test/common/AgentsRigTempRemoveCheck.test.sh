#!/usr/bin/env bash
## Behavioural check on the rig removal of the check fixtures (sh-test/check-fixtures/rig-temp.include.sh, rigTempRemove). Tooling
## work a check started detached can still write into its rig while the check's trap removes it, and one rm then leaves the rig behind.
## Run, not read, over folders of this check's own rig, each with a writer that makes its folder again and again until told to stop:
##   1. control: one rm, read a moment later, finds the folder made again.
##   2. rigTempRemove, with a writer that stops within a second, leaves nothing, and says nothing.
##   3. with a writer that never stops, rigTempRemove gives up within a few seconds and says that the folder is left for the sweep.
##   4. rigCommsThreadEnd returns only once a thread that takes half a second to end after TERM has ended.
## Red recipe: a rigTempRemove that runs rm once fails row 2.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
type rigTempRemove > /dev/null 2>&1 || rigRefuse "the fixture defines no rigTempRemove"
rigTmp="$( rigTempDir AgentsRigTempRemoveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWriters=""
trap 'for rigOne in $rigWriters ; do kill "$rigOne" 2> /dev/null || : ; done ; : > "$rigTmp/stop.all" ; sleep 0.3 ; rm -rf -- "$rigTmp"' EXIT

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWriter(){ ## folder, stop file -- a background writer that makes the folder's ws/.local/temp again, twenty times a second, until the stop file stands
	mkdir -p "$1/ws/.local/temp" || exit 1
	## It ends by itself after two hundred makes, ten seconds, so a check that is killed before its trap leaves no writer behind.
	( writerLeft=200 ; while [ ! -e "$2" ] && [ ! -e "$rigTmp/stop.all" ] && [ "$writerLeft" -gt 0 ] ; do mkdir -p "$1/ws/.local/temp" 2> /dev/null || : ; sleep 0.05 ; writerLeft=$(( writerLeft - 1 )) ; done ) < /dev/null > /dev/null 2>&1 &
	rigWriters="$rigWriters $!"
}

echo "-- 1. control: one rm loses to a writer --"
rigWriter "$rigTmp/plain" "$rigTmp/stop.plain"
sleep 0.2
rm -rf -- "$rigTmp/plain" 2> /dev/null || :
sleep 0.2
rigAssert "control: the folder stands again a moment after one rm" "$( [ -e "$rigTmp/plain" ] && printf there || printf gone )" there
: > "$rigTmp/stop.plain"

echo "-- 2. a writer that stops within a second: nothing is left --"
rigWriter "$rigTmp/brief" "$rigTmp/stop.brief"
( sleep 1 ; : > "$rigTmp/stop.brief" ) < /dev/null > /dev/null 2>&1 &
rigWriters="$rigWriters $!"
sleep 0.2
rigTempRemove "$rigTmp/brief" 2> "$rigTmp/brief.err"
sleep 0.3
rigAssert "rigTempRemove leaves nothing once the writer stops, and says nothing" "$( [ -e "$rigTmp/brief" ] && printf there || printf gone ) $( LC_ALL=C grep -c WARNING "$rigTmp/brief.err" || : )" "gone 0"

echo "-- 3. a writer that never stops: the removal gives up, and says so --"
rigWriter "$rigTmp/endless" "$rigTmp/stop.endless"
sleep 0.2
rigBegan=$SECONDS
rigTempRemove "$rigTmp/endless" 2> "$rigTmp/endless.err"
rigTook=$(( SECONDS - rigBegan ))
rigAssert "it returns within five seconds, naming the folder it leaves for the sweep" "$( [ "$rigTook" -le 5 ] && printf bounded || printf "took-$rigTook" ) $( LC_ALL=C grep -c -F "$rigTmp/endless is still written into" "$rigTmp/endless.err" || : )" "bounded 1"
: > "$rigTmp/stop.endless"

echo "-- 4. the comms thread's end waits for the thread --"
## A stand-in for the rig's comms thread: on TERM it finishes its pass, half a second, then ends.
( trap 'sleep 0.5 ; exit 0' TERM ; rigLeft=100 ; while [ "$rigLeft" -gt 0 ] ; do sleep 0.1 ; rigLeft=$(( rigLeft - 1 )) ; done ) < /dev/null > /dev/null 2>&1 &
rigStandIn=$!
rigWriters="$rigWriters $rigStandIn"
rigCommsThreadPids=" $rigStandIn"
sleep 0.2
rigCommsThreadEnd
rigAssert "the thread has ended when rigCommsThreadEnd returns" "$( kill -0 "$rigStandIn" 2> /dev/null && printf running || printf ended )" ended

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ RIG TEMP REMOVE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2
	echo "  fix:  rigTempRemove in sh-test/check-fixtures/rig-temp.include.sh -- never the assertion" >&2
	exit 1
fi
printf 'RIG_TEMP_REMOVE: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
