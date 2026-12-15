#!/usr/bin/env bash
## Behavioural check of the daemon condition of a rig host: the marker $MMDAPP/.local/agents/mdci-daemon-disabled.flag, which the host's
## disable command writes, and which the main loop clears when the host reads the daemon as enabled (AgentsToolsDaemonCondition). Held, run
## rather than read, with the real function of the package under test and stand-ins for the host's `service` and `sysrc`:
##   1. NO MARKER, NO PROCESS: with no marker the reconcile starts no process, and none is made.
##   2. THE HOST READS ENABLED TWICE, AND THE MARKER IS CLEARED: `service mdcid enabled` says yes and the stored value says YES, TRUE, ON or 1.
##   3. ANY DOUBT KEEPS IT: one reading says no, the stored value is empty or unreadable, or the platform is not one this knows (the marker
##      stays, and no host command runs on a platform that is not known).
## Red recipe: a reconcile that clears on the first reading alone fails row 3's first two assertions.
## Offline: stand-in commands of this check's own, under its own scratch folder; nothing is requested.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDaemonConditionCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigWs="$rigTmp/ws" ; rigBin="$rigTmp/bin" ; rigLog="$rigTmp/calls"
mkdir -p "$rigWs/.local/agents" "$rigBin" || exit 1
rigMarker="$rigWs/.local/agents/mdci-daemon-disabled.flag"
## The host's two readings, as stand-ins: RIG_SERVICE_RC is the status of `service mdcid enabled`, RIG_SYSRC_OUT the stored value, RIG_SYSRC_RC its status.
printf '#!/bin/sh\necho "service $*" >> "$RIG_LOG"\nexit "${RIG_SERVICE_RC:-1}"\n' > "$rigBin/service"
printf '#!/bin/sh\necho "sysrc $*" >> "$RIG_LOG"\n[ -z "${RIG_SYSRC_OUT:-}" ] || echo "$RIG_SYSRC_OUT"\nexit "${RIG_SYSRC_RC:-0}"\n' > "$rigBin/sysrc"
chmod +x "$rigBin/service" "$rigBin/sysrc"
rigRun(){ ## marker (yes|no), platform, service status, stored value, sysrc status -- stdout and stderr in $rigTmp/out, host commands run in $rigLog
	: > "$rigLog" ; rm -f "$rigMarker"
	[ "$1" != yes ] || : > "$rigMarker"
	env -i PATH="$rigBin:/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_LOG="$rigLog" \
		RIG_SERVICE_RC="$3" RIG_SYSRC_OUT="$4" RIG_SYSRC_RC="${5:-0}" RIG_OSTYPE="$2" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.DaemonCondition.decl.include" || exit 9
			OSTYPE="$RIG_OSTYPE"
			AgentsToolsDaemonCondition' > "$rigTmp/out" 2>&1
	rigRc=$?
	rigMarkerLeft="$( [ -e "$rigMarker" ] && printf yes || printf no )"
	rigCalls="$( LC_ALL=C grep -c '' "$rigLog" || : )"
}

echo "-- 1. no marker, no process --"
rigRun no freebsd15.1 0 YES
rigAssert "the reconcile answers 0, and no marker is made" "$rigRc:$rigMarkerLeft" "0:no"
rigAssert "no host command ran" "$rigCalls" 0

echo "-- 2. the host reads enabled twice, and the marker is cleared --"
rigRun yes freebsd15.1 0 YES
rigAssert "service says enabled and the stored value is YES: cleared" "$rigRc:$rigMarkerLeft" "0:no"
rigAssert "and it says so on standard error" "$( LC_ALL=C grep -c 'marker is cleared' "$rigTmp/out" || : )" 1
rigRun yes freebsd15.1 0 on
rigAssert "the stored value on, in any case, counts as enabled" "$rigRc:$rigMarkerLeft" "0:no"
rigRun yes freebsd15.1 0 1
rigAssert "the stored value 1 counts as enabled" "$rigRc:$rigMarkerLeft" "0:no"

echo "-- 3. any doubt keeps the marker --"
rigRun yes freebsd15.1 0 NO
rigAssert "service says enabled, the stored value says NO: kept" "$rigRc:$rigMarkerLeft" "0:yes"
rigRun yes freebsd15.1 1 YES
rigAssert "the stored value says YES, service says not enabled: kept" "$rigRc:$rigMarkerLeft" "0:yes"
rigRun yes freebsd15.1 0 "" 1
rigAssert "the stored value cannot be read: kept" "$rigRc:$rigMarkerLeft" "0:yes"
rigRun yes freebsd15.1 0 ""
rigAssert "the stored value is empty: kept" "$rigRc:$rigMarkerLeft" "0:yes"
rigRun yes linux-gnu 0 YES
rigAssert "a platform this does not know: kept" "$rigRc:$rigMarkerLeft" "0:yes"
rigAssert "and no host command ran there" "$rigCalls" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ DAEMON CONDITION CHECK FAILED: $rigFail of $(( rigPass + rigFail ))" >&2 ; exit 1
fi
printf 'DAEMON_CONDITION: OK (%d assertions, offline)\n' "$rigPass"
