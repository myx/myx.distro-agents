#!/usr/bin/env bash
## Behavioural check: an `unset-read` or `unset-write` row discards what the team index declares under its target, so the path is
## as if nothing was declared and needs a request. Taken through the real registry and index build and the real holds answer.
##   1. under `unset-read`, Read and Edit are not held by a member whose standing row writes the tree; beside it they are held;
##   2. under `unset-write`, Edit is not held and Read still is: a write row keeps its read half;
##   3. an unset cancels a deny: the deny pass refuses beside the unset and not under it;
##   4. no layer of the team index is protected: a floor row under an unset is discarded, and beside it the floor holds;
##   5. what a session holds itself stays: its own sandbox is held under an unset, another session's folder is not;
##   6. an `unset-read` row of `*` in the tooling package's own project.inf is a registry row, and it works;
##   7. the gate's own pass over the team rows refuses under an unset and allows beside it.
## Guards: sh-lib/grants/AgentsTools.Grants.Declared.decl.include, AgentsGrantsIndexBuild.awk, AgentsTools.Grants.decl.include, AgentsTools.PermissionHolds.decl.include.
## Red: before the two values exist the index build refuses them, and the check refuses to report. Offline: every folder is the rig's own.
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
rigTmp="$( rigDistroTmp AgentsGrantsUnsetRowsCheck )" || exit 1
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

## The rig: a workspace whose installed tooling is the origin of its runs, the package's project.inf there holding one unset row
## of `*` more, one member, and one project that gives the member its standing rows and declares the unset rows below.
rigHome="$rigTmp/home" rigSkills="$rigTmp/skills" rigData="$rigTmp/data" rigWs="$rigTmp/ws"
mkdir -p "$rigHome" "$rigData" "$rigSkills/magic-developer"
printf '# magic-developer\n' > "$rigSkills/magic-developer/magic-developer.basic.md"
rigDistroWorkspace "$rigWs" myx || rigRefuse "the rig workspace could not be made"
mkdir -p "$rigWs/source/myx/rig-rows"
rigOrigin="$rigWs/.local"
awk '/deny-write:\*:\*\*\/\.git\// && !rowAdded { print "\tmagic-team:permissions:workspace:*:unset-read:*:source/pkg-closed/** \\" ; rowAdded = 1 ; } { print ; }' "$rigPackage/project.inf" \
	> "$rigOrigin/myx/myx.distro-agents/project.inf" || rigRefuse "the package's project.inf could not be written into the rig's origin"
[ "$( grep -c 'unset-read:\*:source/pkg-closed' "$rigOrigin/myx/myx.distro-agents/project.inf" )" = 1 ] || rigRefuse "the rig's unset row found no place in the package's project.inf"
{
	printf 'Name: rig-rows\n\nDeclares: \\\n'
	for rigRow in 'allow-write:magic-developer:source/**' 'allow-write:magic-developer:.local/agents/spawned/**' 'deny-write:magic-developer:source/denied/**' \
		'unset-read:*:source/closed/**' 'unset-write:*:source/readonly/**' 'unset-read:*:source/denied/open/**' 'unset-read:*:.local/temp/closed/**' 'unset-read:*:.local/agents/spawned/**' ; do
		printf '\tmagic-team:permissions:workspace:*:%s \\\n' "$rigRow"
	done
	printf '\n'
} > "$rigWs/source/myx/rig-rows/project.inf"

rigRun(){ ## operation words... -- the tool in the rig workspace, over the rig's HOME and members; its output in $rigTmp/out
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$rigData" bash -c 'cd "$MMDAPP" && exec bash "$@"' rig "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" \
		> "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigHolds(){ ## member, tool, target, session (optional) -- HOLDS or NOT-HOLDS, without the layer
	local holdWord holdLayer
	rigRun --intern-op-permission-holds "$1" "$2" "$3" ${4:+--session-id "$4"}
	IFS=' ' read -r holdWord holdLayer < "$rigTmp/out" || :
	printf '%s' "$holdWord"
}
## One function of the grants code, called as the gate and the deny pass call it, in the rig's own environment: its status.
rigAsk(){ ## the function file, then the shell words that call it
	local askFile="$1"
	shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$rigData" \
		bash -c 'cd "$MMDAPP" && . "$1" && shift && eval "$1"' rig "$rigOrigin/myx/myx.distro-agents/sh-lib/grants/$askFile" "$*" > /dev/null 2>&1 < /dev/null
	printf '%s' "$?"
}

rigRun --make-agents-indices permissions grants || rigRefuse "--make-agents-indices failed in the rig: $( LC_ALL=C grep -m3 -e ERROR "$rigTmp/err" )"
[ -f "$rigWs/.local/agents/permissions.registry" ] || rigRefuse "the rig wrote no permissions registry"
mkdir -p "$rigWs/.local/agents/spawned/rig-sb/input" "$rigWs/.local/agents/spawned/rig-sb/output"
printf -- '---\nsession-id: rig-sb\nspawn-id: rig-sb\nowner: magic-developer\nstatus: spawn-started\n---\n' | ( HOME="$rigHome" ; rigOwnerStore AgentsSpawnRecordWrite rig-sb rig-sb ) \
	|| rigRefuse "the sandbox session's record could not be written"

echo "-- 1. under unset-read nothing of the team index holds --"
rigAssert "source/closed/x: Read and Edit are not held; source/open/x beside it: both held" \
	"$( rigHolds magic-developer Read "$rigWs/source/closed/x" ):$( rigHolds magic-developer Edit "$rigWs/source/closed/x" ):$( rigHolds magic-developer Read "$rigWs/source/open/x" ):$( rigHolds magic-developer Edit "$rigWs/source/open/x" )" \
	"NOT-HOLDS:NOT-HOLDS:HOLDS:HOLDS"

echo "-- 2. under unset-write a write row keeps its read half --"
rigAssert "source/readonly/x: Edit and Write are not held, Read and Grep are" \
	"$( rigHolds magic-developer Edit "$rigWs/source/readonly/x" ):$( rigHolds magic-developer Write "$rigWs/source/readonly/x" ):$( rigHolds magic-developer Read "$rigWs/source/readonly/x" ):$( rigHolds magic-developer Grep "$rigWs/source/readonly/x" )" \
	"NOT-HOLDS:NOT-HOLDS:HOLDS:HOLDS"

echo "-- 3. an unset cancels a deny --"
rigAssert "the deny pass: source/denied/x is denied (0), source/denied/open/x under the unset is not (1)" \
	"$( rigAsk AgentsTools.PermissionHolds.decl.include "AgentsToolsPermissionStandingDenied magic-developer Edit '$rigWs/source/denied/x'" ):$( rigAsk AgentsTools.PermissionHolds.decl.include "AgentsToolsPermissionStandingDenied magic-developer Edit '$rigWs/source/denied/open/x'" )" \
	"0:1"

echo "-- 4. the floor is no protected layer --"
rigAssert ".local/temp/x is held by the floor, .local/temp/closed/x under the unset is not" \
	"$( rigHolds magic-developer Edit "$rigWs/.local/temp/x" ):$( rigHolds magic-developer Edit "$rigWs/.local/temp/closed/x" )" \
	"HOLDS:NOT-HOLDS"

echo "-- 5. what the session holds itself stays --"
rigAssert "the member's own sandbox output is held under the unset, another session's folder is not" \
	"$( rigHolds magic-developer Edit "$rigWs/.local/agents/spawned/rig-sb/output/x" rig-sb ):$( rigHolds magic-developer Edit "$rigWs/.local/agents/spawned/rig-other/output/x" rig-sb )" \
	"HOLDS:NOT-HOLDS"

echo "-- 6. an unset row of every member in the tooling package's own project.inf --"
rigAssert "it is a registry row, and source/pkg-closed/x is not held" \
	"$( awk '/^\*:[^:]*:workspace:UnsetRead\(.*pkg-closed/ { rowCount++ ; } END { print rowCount + 0 ; }' "$rigWs/.local/agents/permissions.registry" ):$( rigHolds magic-developer Read "$rigWs/source/pkg-closed/x" )" \
	"1:NOT-HOLDS"

echo "-- 7. the gate's own pass over the team rows --"
rigGate="AgentsToolsGrantsSessionEnsure \"\$MMDAPP\" magic-developer '' '' '' '' && AgentsToolsGrantsSessionCheck Edit"
rigAssert "Edit of source/open/x is allowed (0); of source/closed/x and source/readonly/x it is not (1)" \
	"$( rigAsk AgentsTools.Grants.decl.include "$rigGate '$rigWs/source/open/x' '' \"\$MMDAPP\"" ):$( rigAsk AgentsTools.Grants.decl.include "$rigGate '$rigWs/source/closed/x' '' \"\$MMDAPP\"" ):$( rigAsk AgentsTools.Grants.decl.include "$rigGate '$rigWs/source/readonly/x' '' \"\$MMDAPP\"" )" \
	"0:1:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ GRANTS UNSET ROWS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'GRANTS_UNSET_ROWS: OK (%d assertions, offline)\n' "$rigPassCount"
