#!/usr/bin/env bash
## Behavioural check on the retest queue's live copy: an absent `.local/temp/live/source` is built
## from the tooling origin before the root is answered; a present copy is left as it is; and a queue
## call over live with no copy builds it and queues its test in the one call.
## Offline: a rig origin, a rig workspace and its own temp only.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigInclude="$rigOrigin/myx/myx.distro-agents/sh-lib/member/AgentsTools.RetestQueue.decl.include"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigInclude" ] || rigRefuse "the retest queue include is not there: $rigInclude"
command -v rsync > /dev/null 2>&1 || rigRefuse "no rsync on PATH to build a live copy"
rigWork="$( mktemp -d "$MMDAPP/.local/temp/retest-copy-built-check.XXXXXX" )" || exit 1
rigWork="$( cd "$rigWork" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigWork"' EXIT
rigSource="$rigWork/origin" rigWs="$rigWork/ws"
mkdir -p "$rigSource/myx/myx.distro-agents/sh-test" "$rigWs/.local/temp" || exit 1
printf '#!/usr/bin/env bash\nexit 0\n' > "$rigSource/myx/myx.distro-agents/sh-test/AgentsRunTests.sh"
printf 'from the tooling origin\n' > "$rigSource/myx/myx.distro-agents/rig-marker.txt"
rigCopy="$rigWs/.local/temp/live/source"

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRoot(){ ## -- the CopyRoot answer and its rc: stdout
	( cd "$rigWs" && env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigWork" MMDAPP="$rigWs" MDLT_ORIGIN="$rigSource" \
		bash -c '. "$1" ; AgentsToolsRetestQueueCopyRoot rig-check live' _ "$rigInclude" ) 2> "$rigWork/err"
}

echo "-- an absent live copy is built from the origin, then answered --"
[ ! -e "$rigCopy" ] || rigRefuse "the rig already holds a live copy"
rigOut="$( rigRoot )" ; rigRc=$?
rigAssert "the root is answered, rc 0" "$rigRc" "0"
rigAssert "with the live copy's real path" "$rigOut" "$rigCopy"
rigAssert "the copy holds the origin's test runner" "$( [ -f "$rigCopy/myx/myx.distro-agents/sh-test/AgentsRunTests.sh" ] && printf yes || printf no )" "yes"
rigAssert "and the origin's marker, so the origin is the source" "$( cat "$rigCopy/myx/myx.distro-agents/rig-marker.txt" 2> /dev/null )" "from the tooling origin"

echo "-- a present live copy is left as it is --"
printf 'kept\n' > "$rigCopy/myx/myx.distro-agents/rig-marker.txt"
rigOut="$( rigRoot )" ; rigRc=$?
rigAssert "the present copy is answered, rc 0" "$rigRc" "0"
rigAssert "and its own marker is not overwritten" "$( cat "$rigCopy/myx/myx.distro-agents/rig-marker.txt" 2> /dev/null )" "kept"

echo "-- a request over live with no copy builds it and queues it, in one call --"
rm -rf "$rigCopy" "$rigWork/home"
mkdir -p "$rigWork/home" || exit 1
printf '#!/usr/bin/env bash\nexit 0\n' > "$rigSource/myx/myx.distro-agents/sh-test/RigTiny.test.sh"
rigQueueOut="$( cd "$rigWs" && env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigWork/home" MMDAPP="$rigWs" MDLT_ORIGIN="$rigSource" MDSC_CMD=DistroAgentsTesting \
	bash -c '. "$1" ; AgentsToolsRetestQueue retest-queue --by rig-builder --why "the live copy" --about live RigTiny' _ "$rigInclude" 2> "$rigWork/qerr" )"
rigQueueRc=$?
rigAssert "the queue call over live answers rc 0" "$rigQueueRc" "0"
rigAssert "and its answer is a request id" "$( printf '%s\n' "$rigQueueOut" | grep -c '^retest-' || : )" "1"
rigAssert "and the rebuilt copy is there" "$( [ -f "$rigCopy/myx/myx.distro-agents/sh-test/RigTiny.test.sh" ] && printf yes || printf no )" "yes"
rigAssert "and the request names its one test" "$( cat "$rigWork/home"/.agents/magic-team/retest-queue/waiting/*.request 2> /dev/null | grep -c '^test: RigTiny$' || : )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ RETEST COPY BUILT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'RETEST_COPY_BUILT: OK (%d assertions, offline)\n' "$rigPassCount"
