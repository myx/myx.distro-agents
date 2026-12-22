#!/usr/bin/env bash
## Behavioural check that the console's leg lookup finds the standard-v1 leg from the service's hyphenated name.
## Population: the myx.distro-agents package the origin names. Commit 2140bfd7 fails this check, and HEAD passes it.
## Offline: one rig workspace under the runner's scratch folder; no model is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTemplate="$rigPackage/sh-lib/manager/AgentsConsoleShellScript.template.sh"
rigLeg="$rigPackage/sh-lib/harness/AgentsStandardV1Harness.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTemplate" ] || rigRefuse "the console template is not at the origin: $rigTemplate"
[ -f "$rigLeg" ] || rigRefuse "the standard-v1 leg is not at the origin: $rigLeg"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsStandardV1ServiceNameCheck )" || exit 1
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
rigFunction="$( sed -n '/^DagcLegFileFor(){/,/^}/p' "$rigTemplate" )"
rigFound(){ ## name -- the leg path the lookup answers, or none
	DAGC_VENDOR_CLIS="copilot-native claude-native grok-native" DAGC_LEG_TABLE="standardv1
$rigLeg
" "$BASH" -c "$rigFunction
DagcLegFileFor \"\$1\" 2> /dev/null || printf none" -- "$1"
}

echo "-- the leg lookup answers the service's own name --"
rigAssert "the console defines the leg lookup" "$( printf '%s' "$rigFunction" | grep -c -e '^DagcLegFileFor(){' )" 1
rigAssert "standard-v1 finds the standard-v1 leg" "$( rigFound standard-v1 )" "$rigLeg"
rigAssert "control: a name that is no leg finds nothing" "$( rigFound rig-no-such-leg )" none

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ STANDARD V1 SERVICE NAME CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'STANDARD_V1_SERVICE_NAME: OK (%d assertions, offline)\n' "$rigPassCount"
