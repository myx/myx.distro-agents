#!/usr/bin/env bash
## Behavioural check that a member is found in the shared members registry by a row whose folder is on this machine
## (AgentsToolsTeamRegistryDirectory, sh-lib/team-data/AgentsTools.TeamRegistry.decl.include). Held:
##   1. A MEMBER WHOSE FIRST ROW NAMES A FOLDER NOT HERE, and a later row a real one, is found at the real one, and the
##      skillset reader's folder is that one.
##   2. control: a member whose only row names a folder not here is not found, so row 1's answer is the later row's.
##   3. A member of this workspace's own member set is found there, before any row of the registry.
## Red before the change: the first row of a member was kept whether or not its folder existed, so the member was not found.
## Offline: a HOME and a workspace of the rig's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTeamMemberStaleRowCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
## Two workspaces of other members: one real, one moved away, so its rows name folders that are gone.
mkdir -p "$rigTmp/home/.agents/magic-team" "$rigTmp/ws/.local/agents/members/rig-own" "$rigTmp/other/skillset/rig-keeper" || exit 1
printf 'rig-own\n' > "$rigTmp/ws/.local/agents/members/rig-own/rig-own.basic.md"
printf 'rig-keeper\n' > "$rigTmp/other/skillset/rig-keeper/rig-keeper.basic.md"
printf 'rig-keeper\t%s\tsource-symlink\tx/skillset/rig-keeper\t%s\n' "$rigTmp/moved" "$rigTmp/moved/skillset/rig-keeper" > "$rigTmp/home/.agents/magic-team/members.registry"
printf 'rig-keeper\t%s\tsource-symlink\tx/skillset/rig-keeper\t%s\n' "$rigTmp/other" "$rigTmp/other/skillset/rig-keeper" >> "$rigTmp/home/.agents/magic-team/members.registry"
printf 'rig-gone\t%s\tsource-symlink\tx/skillset/rig-gone\t%s\n' "$rigTmp/moved" "$rigTmp/moved/skillset/rig-gone" >> "$rigTmp/home/.agents/magic-team/members.registry"
rigFind(){ ## member -- its folder, or NOT FOUND
	env HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDAT_SKILLSET_ROOT="$rigTmp/ws/.local/agents/members" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamRegistry.decl.include" || exit 1
		AgentsToolsTeamRegistryDirectory "$1" || echo "NOT FOUND"' _ "$1" 2> /dev/null
}

echo "-- 1. a stale first row and a real later row: the real one --"
rigAssert "the member is found at the folder that is here" "$( rigFind rig-keeper )" "$rigTmp/other/skillset/rig-keeper"

echo "-- 2. control: a member with a stale row alone is not found --"
rigAssert "no folder is made up for it" "$( rigFind rig-gone )" "NOT FOUND"

echo "-- 3. a member of this workspace is found in its own member set --"
rigAssert "the own member set answers first" "$( rigFind rig-own )" "$rigTmp/ws/.local/agents/members/rig-own"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ TEAM MEMBER STALE ROW CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'TEAM_MEMBER_STALE_ROW: OK (%d assertions, offline)\n' "$rigPass"
