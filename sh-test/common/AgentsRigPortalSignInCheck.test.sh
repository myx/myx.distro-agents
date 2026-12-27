#!/usr/bin/env bash
## AgentsRigPortalSignInCheck -- the ways into the rig portal, run, not read: the sign-in programs with the contacts store and the rig-client registry of a scratch rig, a browser key and a passkey made here,
## and a single sign-on through a stand-in provider, by redirects alone. The cases are in AgentsRigPortalSignInCheck.py, beside this file. This part makes the scratch rig. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalSignInOidc.sh" ] || rigRefuse "the sign-in programs are not at the origin this workspace resolves"
for rigTool in python3 openssl ssh-keygen curl ; do command -v "$rigTool" > /dev/null || rigRefuse "this machine has no $rigTool" ; done
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalSignInCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

## the scratch rig: this account is its owner, one member holds its contacts, and the coordinator sends the mail
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/data" "$rigTmp/providers"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
for rigMember in keeper-x magic-coordinator ; do
	mkdir -p "$rigTmp/ws/.local/agents/members/$rigMember"
	printf '%s\n' '---' "name: $rigMember" 'description: rig member' '---' > "$rigTmp/ws/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigTmp/ws/.local/agents/members/$rigMember/$rigMember.basic.md"
done
cd "$rigTmp/ws" || exit 1
env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" \
	MDAT_RIG_PORTAL_NAME=rig.example MDAT_RIG_PORTAL_PROVIDERS="$rigTmp/providers" python3 "$rigPackage/sh-test/common/AgentsRigPortalSignInCheck.py" "$rigPackage" "$rigTmp"
