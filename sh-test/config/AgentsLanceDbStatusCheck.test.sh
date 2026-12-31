#!/usr/bin/env bash
## Behavioural check on setup.feature-lancedb's `LanceDbStatus.fn.sh`: it runs the package's own check fragment.
## Takes: nothing. Gives: the status command's help, the not-installed result, the broken result and an argument refusal.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFeature="$MDLT_ORIGIN/myx/mdci-packages-myx/setup.feature-lancedb"
rigCommand="$rigFeature/sh-scripts/LanceDbStatus.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigCommand" ] || rigRefuse "missing command: $rigCommand"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsLanceDbStatusCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

rigOut="$( bash "$rigCommand" --help 2>&1 )" ; rigRc=$?
rigAssert "the command has its syntax help" "$rigRc $( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F '📘 syntax: LanceDbStatus.fn.sh' )" "0 4"

rigOut="$( LANCEDB_HOME="$rigTmp/no-lancedb" bash "$rigCommand" 2>&1 )" ; rigRc=$?
rigAssert "with no LanceDB home the package check says not installed" \
	"$rigRc $( printf '%s\n' "$rigOut" | LC_ALL=C sed -n '1p' )" "1 lancedb: not installed"

mkdir -p "$rigTmp/broken"
: > "$rigTmp/broken/lancedb.env"
rigOut="$( LANCEDB_HOME="$rigTmp/broken" bash "$rigCommand" 2>&1 )" ; rigRc=$?
rigAssert "a home without its environment is reported broken" \
	"$rigRc $( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '^lancedb: broken$' )" "2 1"

rigOut="$( LANCEDB_HOME="$rigTmp/no-lancedb" bash "$rigCommand" extra 2>&1 )" ; rigRc=$?
rigAssert "an argument is refused with one error line" "$rigRc $( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '⛔ ERROR:' )" "1 1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ LANCEDB STATUS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'LANCEDB_STATUS: OK (%d assertions, offline)\n' "$rigPassCount"
