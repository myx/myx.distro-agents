#!/usr/bin/env bash
## Behavioural check on the registry's detached housekeeping (AgentsToolsRegistryHousekeepingDue, sh-lib/session/AgentsTools.RegistrySpawnedSessions.include)
## in a check's rig. A rig made by rigTempDir lives under .local/agents/scratch/sh-test/ and is removed as its check ends, and a collect the housekeeping
## starts detached writes .local/agents/pending-collect.last after the call returned: into a rig being removed or read. Held: a call whose workspace is
## such a rig starts no detached collect, whatever its environment (the call here runs under env -i, as the rigs of the checks do), while the same call
## under a copy of the include without that rule does start it, which shows the instrument sees the write. Offline, rig tree only.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/session/AgentsTools.RegistrySpawnedSessions.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the include is not at the origin this workspace resolves: $rigInclude"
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
## A tooling origin of one tool script, whose collect takes a second and then prints a line.
rigOrigin="$rigTmp/origin" rigWs="$rigTmp/ws" rigPlain="$rigTmp/plain.include"
mkdir -p "$rigOrigin/myx/myx.distro-agents/sh-scripts" "$rigWs/.local/agents/spawned"
printf '#!/usr/bin/env bash\nsleep 1\necho "pending-reply collect: rig"\n' > "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
## The include with the rig rule cut out: what the call does where the workspace is no rig.
LC_ALL=C grep -v -F -e '/.local/agents/scratch/sh-test/' "$rigInclude" > "$rigPlain" || rigRefuse "the include holds no line to cut"
rigCollect(){ ## include -- one call of the housekeeping in the rig workspace, then what stands at its return and a few seconds after
	local collectHere collectLater
	rm -f "$rigWs/.local/agents/pending-collect.last" "$rigWs/.local/agents/spawned/.housekeeping.txt"
	( cd "$rigWs" && env -i PATH="$PATH" HOME="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" AGENTS_HOUSEKEEPING_PASS_RUNNING=1 \
		bash -c '. "$1" && AgentsToolsRegistryHousekeepingDue' rig "$1" ) > /dev/null 2>&1 < /dev/null
	[ ! -e "$rigWs/.local/agents/pending-collect.last" ] && collectHere=absent || collectHere=present
	sleep 3
	[ ! -e "$rigWs/.local/agents/pending-collect.last" ] && collectLater=absent || collectLater=present
	printf '%s %s' "$collectHere" "$collectLater"
}
echo "-- 1. a rig under scratch/sh-test starts no detached collect --"
rigAssert "control: where the workspace is no rig, the collect is detached (nothing at return) and writes the file after" "$( rigCollect "$rigPlain" )" "absent present"
rigAssert "in a rig workspace under env -i, nothing is written at the return nor after it" "$( rigCollect "$rigInclude" )" "absent absent"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ REGISTRY HOUSEKEEPING RIG CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'REGISTRY_HOUSEKEEPING_RIG: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
