#!/usr/bin/env bash
## AgentsShellToTargetGuardCheck -- S10.17: ShellTo --execute-stdin refuses when the selected target names no ssh host.
## Held: a target line with no --ssh-host is refused before its body runs, an empty --ssh-host is refused the same way,
## and a control target that names an ssh host reaches the command line.
## Offline: DeployContext loads from the source, the Distro lookup is this check's stand-in, and no connection is made.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-deploy"
[ -f "$rigHere/sh-lib/DeployContext.include" ] || { echo "⛔ ERROR: DeployContext.include is missing from the origin: $rigHere" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsShellToTargetGuardCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigRun(){ ## name, target line -- ShellTo --execute-stdin with the Distro target replaced by that line
	local rigRc=0
	( cd "$rigTmp" || exit 1
	  RIG_TARGETS="$2" MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="$MDLT_OPTION" bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-deploy/sh-lib/DeployContext.include" || exit 11
		DistroSystemContext --distro-path-auto > /dev/null 2>&1 || exit 12
		. "$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts/ShellTo.fn.sh" || exit 13
		Distro(){ printf "%s\n" "$RIG_TARGETS" ; }
		ShellTo rig-project --execute-stdin
	' ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" <<< "true" || rigRc=$?
	printf '%s' "$rigRc" > "$rigTmp/$1.rc"
}
rigRun missing 'echo WOULD-RUN-WITHOUT-A-HOST'
rigAssert "a target with no ssh host is refused" "$( cat "$rigTmp/missing.rc" )" 1
rigAssert "and the refusal names the missing host" "$( grep -c 'names no ssh host' "$rigTmp/missing.err" )" 1
rigAssert "and nothing runs on this machine" "$( grep -c 'WOULD-RUN-WITHOUT-A-HOST' "$rigTmp/missing.out" )" 0
rigRun empty "echo WOULD-RUN-WITHOUT-A-HOST --ssh-host ''"
rigAssert "an empty ssh host is refused" "$( cat "$rigTmp/empty.rc" )" 1
rigAssert "and the refusal names the empty ssh host" "$( grep -c 'has an empty ssh host' "$rigTmp/empty.err" )" 1
rigRun good 'echo RIG-WOULD-SSH --ssh-host rig-host'
rigAssert "control: a target with an ssh host reaches the command line" \
	"$( cat "$rigTmp/good.rc" ):$( cat "$rigTmp/good.out" )" "0:RIG-WOULD-SSH --ssh-host rig-host"
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SHELLTO TARGET GUARD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'SHELLTO_TARGET_GUARD: OK (%d assertions, offline)\n' "$rigPassCount"
