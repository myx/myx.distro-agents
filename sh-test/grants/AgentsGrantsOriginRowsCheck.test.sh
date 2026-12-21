#!/usr/bin/env bash
## Behavioural check: the permissions registry takes the tooling package's own rows from the tooling origin, `$MDLT_ORIGIN`, and
## from nowhere else, while the rows of the workspace's other projects are still read from the workspace.
##   1. the rig's shape, an installed origin and a source/ without the tooling package: the package's standing and deny rows are there;
##   2. control: a row another project of the workspace declares is there;
##   3. a row only the workspace's own source copy of the tooling package declares is not read;
##   4. a row only an installed copy that is not the origin declares is not read.
## Offline: every folder is the rig's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigPackage"

. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsGrantsOriginRowsCheck )" || exit 1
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

rigHome="$rigTmp/home" rigSkills="$rigTmp/skills" rigData="$rigTmp/data"
rigLacks="$rigTmp/ws-lacks" rigOwn="$rigTmp/ws-own"
mkdir -p "$rigHome" "$rigData" "$rigSkills/magic-developer"
printf '# magic-developer\n' > "$rigSkills/magic-developer/magic-developer.basic.md"
for rigWs in "$rigLacks" "$rigOwn" ; do
	rigDistroWorkspace "$rigWs" myx || rigRefuse "the rig workspace could not be made: $rigWs"
	rigDistroProject "$rigWs" myx rig-rows $'\nDeclares: \\\n\tmagic-team:permissions:workspace:.:allow-write:magic-developer:rigother/** \\\n\n' || rigRefuse "the rig's project could not be written"
done
## The origin of both runs is the first rig's installed tooling. The second rig holds two copies that are not the origin.
rigOrigin="$rigLacks/.local"
rigDistroProject "$rigOwn" myx myx.distro-agents $'\nDeclares: \\\n\tmagic-team:permissions:workspace:*:allow-tool:magic-developer:RigSourceOnlyTool \\\n\n' || rigRefuse "the source copy could not be written"
printf '\nDeclares: \\\n\tmagic-team:permissions:workspace:*:allow-tool:magic-developer:RigInstalledOnlyTool \\\n\n' >> "$rigOwn/.local/myx/myx.distro-agents/project.inf" || rigRefuse "the installed copy could not be written"

rigRows(){ ## workspace, exact registry row -- how many rows are it
	grep -c -x -F -- "$2" "$1/.local/agents/permissions.registry" 2> /dev/null || :
}
for rigWs in "$rigLacks" "$rigOwn" ; do
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$rigData" bash -c 'cd "$MMDAPP" && exec bash "$@"' rig "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --make-agents-indices permissions grants \
		> "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRefuse "--make-agents-indices failed in $rigWs: $( LC_ALL=C grep -m3 -e ERROR "$rigTmp/err" )"
done

echo "-- 1. the rig's shape: the tooling installed, source/ without the tooling package --"
rigAssert "the package's standing row of magic-tester is there" "$( rigRows "$rigLacks" "magic-tester:ws-lacks:workspace:Read(/$rigLacks/source/**/sh-test/**)" )" 1
rigAssert "and its deny rows: the coordinator's shell tool, and every member's .git" \
	"$( rigRows "$rigLacks" "magic-coordinator:ws-lacks:deny:deny-tool:Bash" ):$( rigRows "$rigLacks" "*:ws-lacks:workspace:DenyEdit(/$rigLacks/**/.git/**)" )" "1:1"

echo "-- 2. control: another project's row is still read from the workspace --"
rigAssert "the row the workspace's own project declares is there, in both" \
	"$( rigRows "$rigLacks" "magic-developer:ws-lacks:workspace:Edit(/$rigLacks/rigother/**)" ):$( rigRows "$rigOwn" "magic-developer:ws-own:workspace:Edit(/$rigOwn/rigother/**)" )" "1:1"

echo "-- 3. and 4. copies of the tooling package that are not the origin --"
rigAssert "control: the origin's own rows are there" "$( rigRows "$rigOwn" "magic-coordinator:ws-own:deny:deny-tool:Bash" )" 1
rigAssert "a row only the workspace's source copy declares is not read" "$( rigRows "$rigOwn" "magic-developer:ws-own:tool:RigSourceOnlyTool" )" 0
rigAssert "a row only an installed copy that is not the origin declares is not read" "$( rigRows "$rigOwn" "magic-developer:ws-own:tool:RigInstalledOnlyTool" )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ GRANTS ORIGIN ROWS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'GRANTS_ORIGIN_ROWS: OK (%d assertions, offline)\n' "$rigPassCount"
