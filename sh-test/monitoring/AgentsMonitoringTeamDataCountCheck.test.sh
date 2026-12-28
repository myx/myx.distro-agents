#!/usr/bin/env bash
## Behavioural check on the team-data line of the health reading (`AgentsToolsMonitoringHealth`, sh-lib/monitoring/
## AgentsTools.MonitoringHealth.decl.include): a clean tree reads `0 uncommitted`, a changed one its count, and `?` is for a git that failed.
## Offline: a workspace and a team-data store of the rig's own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigInclude="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}/sh-lib/monitoring/AgentsTools.MonitoringHealth.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the monitoring include is not at $rigInclude"
. "${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMonitoringTeamDataCountCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigData="$rigWs/.local/agents/team-data-root"
mkdir -p "$rigData" "$rigTmp/home" || exit 1
git -C "$rigData" init -q && git -C "$rigData" -c user.name=rig -c user.email=rig@rig.invalid commit -q --allow-empty -m rig \
	|| rigRefuse "the rig's store could not be made a git tree"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
## The team-data line's last field, the detail.
rigDetail(){
	env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigTmp/home" MDLT_ORIGIN="$MDLT_ORIGIN" MDSC_CMD=check MMDAPP="$rigWs" GIT_CEILING_DIRECTORIES="$rigWs" \
		bash -c '. "$1" ; AgentsToolsMonitoringHealth "$MMDAPP"' rig-run "$rigInclude" 2> "$rigTmp/err" \
		| awk -F '\t' '$1 == "health" && $3 == "team-data" { print $5 ; }'
}

rigAssert "a clean tree reads no uncommitted path" "$( rigDetail )" "0 uncommitted"
: > "$rigData/one.md"
: > "$rigData/two.md"
rigAssert "a changed tree reads its count" "$( rigDetail )" "2 uncommitted"
printf 'broken' > "$rigData/.git/HEAD"
rigAssert "a git that failed reads as unknown" "$( rigDetail )" "? uncommitted"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MONITORING TEAM DATA COUNT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2 ; exit 1
fi
printf 'MONITORING_TEAM_DATA_COUNT: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
