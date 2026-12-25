#!/usr/bin/env bash
## Behavioural check on the test runner's name check: a name that matches no test is refused at once,
## before the machine's queue line is joined. Offline: an isolated HOME and a refused name only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigRunner="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/AgentsRunTests.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigRunner" ] || rigRefuse "the runner is not at the origin this workspace resolves: $rigRunner"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigWork="$( rigTempDir AgentsRunTestsBadNameCheck )" || exit 1
rigWork="$( cd "$rigWork" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigWork"' EXIT
rigHome="$rigWork/home" ; mkdir -p "$rigHome" || exit 1
rigOut="$rigWork/out"
rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

( cd "$MMDAPP" && env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SUITE_QUEUE_LIMIT=1 \
	timeout 120 bash "$rigRunner" --wait RigNoSuchTestNameAtAll ) > "$rigOut" 2>&1
rigRc=$?

echo "-- a name matching no test is refused before the queue --"
rigAssert "the run exits non-zero"                       "$rigRc" "1"
rigAssert "the refusal names the bad name"               "$( grep -c 'no test matches' "$rigOut" || : )" "1"
rigAssert "it names both accepted forms, test names and --all" "$( grep -c -e 'test name' -e '\-\-all' "$rigOut" || : )" "1"
rigAssert "no queue line was joined"                     "$( [ -e "$rigHome/.agents/magic-team/suite-queue" ] && printf yes || printf no )" "no"
rigAssert "and the run folder was not made either"      "$( ls "$rigHome/.agents/magic-team/suite-results" 2> /dev/null | wc -l | tr -d ' ' )" "0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ RUNNER BAD NAME CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'RUNNER_BAD_NAME: OK (%d assertions, offline)\n' "$rigPassCount"
