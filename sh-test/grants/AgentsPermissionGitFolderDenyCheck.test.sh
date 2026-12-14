#!/usr/bin/env bash
## Behavioural check: no member reads or writes inside a `.git` folder. The rows are the `deny-write` and `deny-read` rows of `*` over
## `**/.git/**` that the package's project.inf declares, taken through the real registry and index build and the real holds answer
## (AgentsTools.Grants.Declared.decl.include, the floor filter of the tooling package's `*` rows).
##   1. Edit and Write of `<ws>/source/.git/config` are not held by an ordinary member, though a standing row writes `source/**`;
##   2. the same for a nested `<ws>/source/sub/.git/HEAD` and for the nested `.git` folder itself;
##   3. Read, Grep and Glob of `<ws>/source/.git/config` are not held, though the member reads `source/**`;
##   4. control: Edit of an ordinary file of the same tree is held, as the standing row gives it;
##   5. control: `.gitignore` and a folder named `foo.git` are held, so a `.git` folder is caught and no name beside it;
##   6. a member's own session sandbox keeps its `.git` folder, and the same path in another session's folder is denied;
##   7. refusing: no `*` row of the package reaches the registry but a deny one, and the two deny rows do.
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
rigTmp="$( rigDistroTmp AgentsPermissionGitFolderDenyCheck )" || exit 1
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

## The rig: a workspace whose source holds the package's own project.inf, two members, and one project that writes source/** for both
## and the folder of the sessions' sandboxes for one.
rigHome="$rigTmp/home" rigSkills="$rigTmp/skills" rigData="$rigTmp/data" rigWs="$rigTmp/ws"
mkdir -p "$rigHome" "$rigData"
for rigMember in magic-developer keeper-w ; do
	mkdir -p "$rigSkills/$rigMember"
	printf '# %s\n' "$rigMember" > "$rigSkills/$rigMember/$rigMember.basic.md"
done
rigDistroWorkspace "$rigWs" myx || rigRefuse "the rig workspace could not be made"
mkdir -p "$rigWs/source/myx/myx.distro-agents" "$rigWs/source/myx/rig-writers"
cp "$rigPackage/project.inf" "$rigWs/source/myx/myx.distro-agents/project.inf" || rigRefuse "the package's project.inf could not be copied into the rig"
{
	printf 'Name: rig-writers\n\nDeclares: \\\n'
	for rigRow in 'magic-developer:source/**' 'keeper-w:source/**' 'magic-developer:.local/agents/spawned/**' ; do
		printf '\tmagic-team:permissions:workspace:*:allow-write:%s \\\n' "$rigRow"
	done
	printf '\n'
} > "$rigWs/source/myx/rig-writers/project.inf"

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

rigRun --make-agents-indices permissions grants || rigRefuse "--make-agents-indices failed in the rig: $( LC_ALL=C grep -m3 -e ERROR "$rigTmp/err" )"
[ -f "$rigWs/.local/agents/permissions.registry" ] || rigRefuse "the rig wrote no permissions registry"
mkdir -p "$rigWs/.local/agents/spawned/rig-sb/input" "$rigWs/.local/agents/spawned/rig-sb/output"
printf -- '---\nsession-id: rig-sb\nspawn-id: rig-sb\nowner: magic-developer\nstatus: spawn-started\n---\n' | ( HOME="$rigHome" ; rigOwnerStore AgentsSpawnRecordWrite rig-sb rig-sb ) \
	|| rigRefuse "the sandbox session's record could not be written"

echo "-- 1. Edit and Write of a .git folder's file are not held --"
rigAssert "source/.git/config: Edit and Write, both members" \
	"$( rigHolds magic-developer Edit "$rigWs/source/.git/config" ):$( rigHolds magic-developer Write "$rigWs/source/.git/config" ):$( rigHolds keeper-w Edit "$rigWs/source/.git/config" ):$( rigHolds keeper-w Write "$rigWs/source/.git/config" )" \
	"NOT-HOLDS:NOT-HOLDS:NOT-HOLDS:NOT-HOLDS"

echo "-- 2. so is a nested one --"
rigAssert "source/sub/.git/HEAD and the nested .git folder itself" \
	"$( rigHolds magic-developer Edit "$rigWs/source/sub/.git/HEAD" ):$( rigHolds magic-developer Write "$rigWs/source/sub/.git/HEAD" ):$( rigHolds magic-developer Edit "$rigWs/source/sub/.git" )" \
	"NOT-HOLDS:NOT-HOLDS:NOT-HOLDS"

echo "-- 3. Read, Grep and Glob of it are not held --"
rigAssert "source/.git/config" \
	"$( rigHolds magic-developer Read "$rigWs/source/.git/config" ):$( rigHolds magic-developer Grep "$rigWs/source/.git/config" ):$( rigHolds magic-developer Glob "$rigWs/source/.git/config" )" \
	"NOT-HOLDS:NOT-HOLDS:NOT-HOLDS"

echo "-- 4. control: an ordinary file of the same tree --"
rigAssert "Edit of source/sub/a.txt is held, both members" \
	"$( rigHolds magic-developer Edit "$rigWs/source/sub/a.txt" ):$( rigHolds keeper-w Edit "$rigWs/source/sub/a.txt" )" \
	"HOLDS:HOLDS"

echo "-- 5. control: names beside .git are not caught --"
rigAssert "Edit of source/.gitignore, Write of source/foo.git/config" \
	"$( rigHolds magic-developer Edit "$rigWs/source/.gitignore" ):$( rigHolds magic-developer Write "$rigWs/source/foo.git/config" )" \
	"HOLDS:HOLDS"

echo "-- 6. the session's own sandbox --"
rigAssert "Edit of output/x/.git/config is held in the member's own sandbox, and not in another session's folder" \
	"$( rigHolds magic-developer Edit "$rigWs/.local/agents/spawned/rig-sb/output/x/.git/config" rig-sb ):$( rigHolds magic-developer Edit "$rigWs/.local/agents/spawned/rig-other/output/x/.git/config" rig-sb )" \
	"HOLDS:NOT-HOLDS"

echo "-- 7. the registry --"
rigAssert "refusing: no \`*\` row of the package but a deny one is a registry row (control: the registry holds the package's named rows)" \
	"$( LC_ALL=C awk '/^\*:/ && !/^\*:[^:]*:workspace:Deny(Edit|Read)\(/ { rowCount++ ; } END { print rowCount + 0 ; }' "$rigWs/.local/agents/permissions.registry" ):$( [ "$( LC_ALL=C awk '/^magic-coordinator:/ { rowCount++ ; } END { print rowCount + 0 ; }' "$rigWs/.local/agents/permissions.registry" )" -gt 0 ] && printf full || printf empty )" \
	"0:full"
rigAssert "the two \`*\` deny rows, the write and the read, are registry rows" \
	"$( LC_ALL=C awk '/^\*:[^:]*:workspace:Deny(Edit|Read)\(/ { rowCount++ ; } END { print rowCount + 0 ; }' "$rigWs/.local/agents/permissions.registry" )" "2"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION GIT FOLDER DENY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'PERMISSION_GIT_FOLDER_DENY: OK (%d assertions, offline)\n' "$rigPassCount"
