#!/usr/bin/env bash
## Behavioural check: the whole-workspace write rows of the package's project.inf (`*-testbed` for magic-tester, `*-monitor` for magic-devops)
## reach every top-level entry of the place except the exact name `.local`. The rows are the package's own project.inf, taken through the
## real registry and index build and the real holds answer; each place is a workspace row of the rig's own places file.
##   1. Edit of `<place>/.local/agents/grants.index`, `<place>/.local/myx/x` and `<place>/.local/x` is not held by the place's member;
##   2. control: Edit of `source/x/y`, `distro/x`, `CLAUDE.md`, `.vscode/x`, `.localx/y` and `.loca/y` of the same place is held;
##   3. control: Edit of `<ws>/.local/temp/x` and of the member's own sandbox `output/x` is held for both members;
##   4. the registry holds the seven rows of each place, as text, and neither whole-place row; the index holds each glob's pattern;
##   5. the `.git` rows still deny `<place>/.git/config` to both members.
## Offline: every folder here is the rig's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigPackage"

. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsGrantsLocalFenceCheck )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the distro declares read needs"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The rig: a workspace whose source holds the package's own project.inf, two members, and two places of the kind workspace in its own
## places file, one for each of the package's whole-place rows.
rigHome="$rigTmp/home" rigSkills="$rigTmp/skills" rigData="$rigTmp/data" rigWs="$rigTmp/ws"
rigTestbed="$rigTmp/places/rig-testbed" rigMonitor="$rigTmp/places/rig-monitor"
mkdir -p "$rigHome" "$rigData" "$rigTestbed" "$rigMonitor"
for rigMember in magic-tester magic-devops ; do
	mkdir -p "$rigSkills/$rigMember"
	printf '# %s\n' "$rigMember" > "$rigSkills/$rigMember/$rigMember.basic.md"
done
rigDistroWorkspace "$rigWs" myx || rigRefuse "the rig workspace could not be made"
mkdir -p "$rigWs/source/myx/myx.distro-agents"
cp "$rigPackage/project.inf" "$rigWs/source/myx/myx.distro-agents/project.inf" || rigRefuse "the package's project.inf could not be copied into the rig"
printf 'rig-testbed\tworkspace\tread-write\t%s\tworkspace\nrig-monitor\tworkspace\tread-write\t%s\tworkspace\n' "$rigTestbed" "$rigMonitor" > "$rigWs/.local/agents/directories.registry"

rigRun(){ ## operation words... -- the tool in the rig workspace, over the rig's HOME and members; its output in $rigTmp/out
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$rigData" bash -c 'cd "$MMDAPP" && exec bash "$@"' rig "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" "$@" \
		> "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigHolds(){ ## member, tool, target, session (optional) -- HOLDS or NOT-HOLDS, without the layer
	local holdWord holdLayer
	rigRun --intern-op-permission-holds "$1" "$2" "$3" ${4:+--session-id "$4"}
	IFS=' ' read -r holdWord holdLayer < "$rigTmp/out" || :
	printf '%s' "$holdWord"
}
rigEditAll(){ ## member, targets... -- the Edit answer of each target, joined by colons
	local editMember="$1" editTarget editText=""
	shift
	for editTarget in "$@" ; do
		editText="$editText${editText:+:}$( rigHolds "$editMember" Edit "$editTarget" )"
	done
	printf '%s' "$editText"
}

rigRun --make-agents-indices permissions grants || rigRefuse "--make-agents-indices failed in the rig: $( LC_ALL=C grep -m3 -e ERROR "$rigTmp/err" )"
[ -f "$rigWs/.local/agents/permissions.registry" ] || rigRefuse "the rig wrote no permissions registry"
for rigSession in rig-sb-t:magic-tester rig-sb-d:magic-devops ; do
	mkdir -p "$rigWs/.local/agents/spawned/${rigSession%%:*}/input" "$rigWs/.local/agents/spawned/${rigSession%%:*}/output"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: %s\nstatus: spawn-started\n---\n' "${rigSession%%:*}" "${rigSession%%:*}" "${rigSession#*:}" \
		| ( HOME="$rigHome" ; rigOwnerStore AgentsSpawnRecordWrite "${rigSession%%:*}" "${rigSession%%:*}" ) \
		|| rigRefuse "the sandbox session's record could not be written: ${rigSession%%:*}"
done

echo "-- 1. .local of a place is not written --"
rigAssert "magic-tester in the testbed: .local/agents/grants.index, .local/myx/x, .local/x" \
	"$( rigEditAll magic-tester "$rigTestbed/.local/agents/grants.index" "$rigTestbed/.local/myx/x" "$rigTestbed/.local/x" )" "NOT-HOLDS:NOT-HOLDS:NOT-HOLDS"
rigAssert "magic-devops in the monitor: the same three" \
	"$( rigEditAll magic-devops "$rigMonitor/.local/agents/grants.index" "$rigMonitor/.local/myx/x" "$rigMonitor/.local/x" )" "NOT-HOLDS:NOT-HOLDS:NOT-HOLDS"

echo "-- 2. control: every other entry of the place is written --"
rigAssert "magic-tester in the testbed: source, distro, a root file, .vscode, and the near names .localx and .loca" \
	"$( rigEditAll magic-tester "$rigTestbed/source/x/y" "$rigTestbed/distro/x" "$rigTestbed/CLAUDE.md" "$rigTestbed/.vscode/x" "$rigTestbed/.localx/y" "$rigTestbed/.loca/y" )" "HOLDS:HOLDS:HOLDS:HOLDS:HOLDS:HOLDS"
rigAssert "magic-devops in the monitor: the same six" \
	"$( rigEditAll magic-devops "$rigMonitor/source/x/y" "$rigMonitor/distro/x" "$rigMonitor/CLAUDE.md" "$rigMonitor/.vscode/x" "$rigMonitor/.localx/y" "$rigMonitor/.loca/y" )" "HOLDS:HOLDS:HOLDS:HOLDS:HOLDS:HOLDS"

echo "-- 3. control: the code floor and the member's own sandbox --"
rigAssert ".local/temp/x of the workspace, and the sandbox's output/x, for both members" \
	"$( rigHolds magic-tester Edit "$rigWs/.local/temp/x" ):$( rigHolds magic-devops Edit "$rigWs/.local/temp/x" ):$( rigHolds magic-tester Edit "$rigWs/.local/agents/spawned/rig-sb-t/output/x" rig-sb-t ):$( rigHolds magic-devops Edit "$rigWs/.local/agents/spawned/rig-sb-d/output/x" rig-sb-d )" \
	"HOLDS:HOLDS:HOLDS:HOLDS"

echo "-- 4. the registry and the index --"
rigGlobList=( '[!.]**' '.[!l]**' '.l[!o]**' '.lo[!c]**' '.loc[!a]**' '.loca[!l]**' '.local?**' )
rigWant=""
for rigPair in "magic-tester:$rigTestbed" "magic-devops:$rigMonitor" ; do
	for rigGlob in "${rigGlobList[@]}" ; do
		rigWant="$rigWant${rigPair%%:*}:ws:workspace:Edit(/${rigPair#*:}/$rigGlob)"$'\n'
	done
done
rigAssert "the fourteen rows are in the registry, as text, and neither whole-place row is" \
	"$( LC_ALL=C grep -c -x -F -f <( printf '%s' "$rigWant" ) "$rigWs/.local/agents/permissions.registry" ):$( LC_ALL=C grep -c -x -F -e "magic-tester:ws:workspace:Edit(/$rigTestbed/**)" -e "magic-devops:ws:workspace:Edit(/$rigMonitor/**)" "$rigWs/.local/agents/permissions.registry" )" "14:0"
rigAssert "the index holds the pattern of each standing glob of the testbed" \
	"$( LC_ALL=C awk -F'\t' -v placeText="$rigTestbed/" '$1 == "magic-tester" && $2 == "write" && $5 == "standing" && index( $3, placeText ) == 1 { print substr( $3, length( placeText ) + 1 ) "=" substr( $4, length( placeText ) + 1 ) ; }' "$rigWs/.local/agents/grants.index.${rigSkills//[!A-Za-z0-9._-]/_}" | LC_ALL=C sort | LC_ALL=C tr '\n' ',' )" \
	".[!l]**=.[!l]*,.l[!o]**=.l[!o]*,.lo[!c]**=.lo[!c]*,.loc[!a]**=.loc[!a]*,.loca[!l]**=.loca[!l]*,.local?**=.local[!/]*,[!.]**=[!.]*,"

echo "-- 5. the .git rows hold beside them --"
rigAssert ".git/config of the testbed and of the monitor, for both members" \
	"$( rigHolds magic-tester Edit "$rigTestbed/.git/config" ):$( rigHolds magic-devops Edit "$rigMonitor/.git/config" ):$( rigHolds magic-tester Edit "$rigMonitor/.git/config" ):$( rigHolds magic-devops Edit "$rigTestbed/.git/config" )" \
	"NOT-HOLDS:NOT-HOLDS:NOT-HOLDS:NOT-HOLDS"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ GRANTS LOCAL FENCE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'GRANTS_LOCAL_FENCE: OK (%d assertions, offline)\n' "$rigPassCount"
