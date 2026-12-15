#!/usr/bin/env bash
## Behavioural check on the registry's detached housekeeping (AgentsToolsRegistryHousekeepingDue, sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include)
## in a check's rig. A rig made by rigTempDir lives under .local/agents/scratch/sh-test/ and is removed as its check ends, and a collect the housekeeping
## starts detached writes .local/agents/pending-collect.last after the call returned: into a rig being removed or read. Held: a call whose workspace is
## such a rig starts no detached collect, whatever its environment (the call here runs under env -i, as the rigs of the checks do), while the same call
## under a copy of the include without that rule does start it, which shows the instrument sees the write. Offline, rig tree only.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigInclude="$( grep -l '^AgentsToolsRegistryHousekeepingDue()' "$rigPackage"/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigInclude" ] || rigRefuse "no include of the package defines AgentsToolsRegistryHousekeepingDue"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRegistryHousekeepingRigCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
## A tooling origin of the two files the start loads: the collect, which here takes a second and then prints a line, and the real lock library.
rigOrigin="$rigTmp/origin" rigWs="$rigTmp/ws" rigPlain="$rigTmp/plain.include"
mkdir -p "$rigOrigin/myx/myx.distro-agents/sh-lib/questions" "$rigOrigin/myx/myx.distro-agents/sh-lib/common" "$rigWs/.local/agents/spawned"
printf '#!/usr/bin/env bash\nsleep 1\necho "pending-reply collect: rig"\n' > "$rigOrigin/myx/myx.distro-agents/sh-lib/questions/AgentsTools.InternOpPendingReply.exec.include"
cp "$rigPackage/sh-lib/common/AgentsTools.LocalLock.decl.include" "$rigOrigin/myx/myx.distro-agents/sh-lib/common/" || rigRefuse "the lock library could not be copied into the rig"
## The include with the rig rule cut out: what the call does where the workspace is no rig.
grep -q -F -e '/.local/agents/scratch/sh-test/' "$rigInclude" || rigRefuse "the include holds no line to cut"
{ LC_ALL=C grep -v -F -e '/.local/agents/scratch/sh-test/' "$rigInclude" || : ; } > "$rigPlain"
rigCollect(){ ## variable, include -- one call of the housekeeping in the rig workspace; the variable gets what stands at its return and a few seconds after
	local collectHere collectLater collectRc=0
	rm -f "$rigWs/.local/agents/pending-collect.last" "$rigWs/.local/agents/spawned/.housekeeping.txt"
	( cd "$rigWs" && env -i PATH="$PATH" HOME="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" AGENTS_HOUSEKEEPING_PASS_RUNNING=1 \
		bash -c '. "$1" || exit 9 ; AgentsToolsRegistryHousekeepingDue' rig "$2" ) > /dev/null 2>&1 < /dev/null || collectRc=$?
	[ "$collectRc" -ne 9 ] || rigRefuse "the housekeeping include did not load: $2"
	[ ! -e "$rigWs/.local/agents/pending-collect.last" ] && collectHere=absent || collectHere=present
	sleep 3
	[ ! -e "$rigWs/.local/agents/pending-collect.last" ] && collectLater=absent || collectLater=present
	printf -v "$1" '%s %s' "$collectHere" "$collectLater"
}
echo "-- 1. a rig under scratch/sh-test starts no detached collect --"
rigCollect rigPlainSeen "$rigPlain"
rigAssert "control: where the workspace is no rig, the collect is detached (nothing at return) and writes the file after" "$rigPlainSeen" "absent present"
rigCollect rigRigSeen "$rigInclude"
rigAssert "in a rig workspace under env -i, nothing is written at the return nor after it" "$rigRigSeen" "absent absent"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ REGISTRY HOUSEKEEPING RIG CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'REGISTRY_HOUSEKEEPING_RIG: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
