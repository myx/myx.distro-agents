#!/usr/bin/env bash
## Behavioural check that a caller with no member reads a vault item (--get-vault-item, sh-lib/vault/AgentsTools.OpGetVaultItem.include). Held:
##   1. WITH NO MEMBER SET, no session and no member variable, the read of an item that exists prints its first line.
##   2. control: the read of an item that does not exist is still refused, so row 1 is the item read and no blanket pass.
## Red before the change: the read resolved its caller as the console user, user-<account>, tested it as a member, and refused.
## Offline: a temp team-data store, every call through one `env -i` that carries no session and no member.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigFn" ] || rigRefuse "the items tool is not at the origin this workspace resolves: $rigFn"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsVaultReadNoMemberCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data" rigSkills="$rigTmp/skills"
mkdir -p "$rigTmp/ws/.local" "$rigTmp/home" "$rigSkills" || rigRefuse "could not create the scratch stores"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigTmp/ws" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigSkills"
printf -- '---\ntype: note\n---\n\n# RIG-VAULT-READ the item a caller with no member reads\n' | rigOwnerVaultPut rig-vault-read.md || rigRefuse "could not write the vault item"
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigOp(){ ## op and arguments... -- its stdout, then its exit code on the last line; its stderr is kept apart, in rigOp.err
	env -i MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin" USER=rig LOGNAME=rig MMDAPP="$rigTmp/ws" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" bash "$rigFn" "$@" 2> "$rigTmp/rigOp.err"
	printf 'rc=%s\n' "$?"
}

echo "-- 1. a caller with no member reads the item --"
rigGot="$( rigOp --get-vault-item rig-vault-read )"
rigAssert "its first line is printed" "$( printf '%s\n' "$rigGot" | sed -n 1p )" "---"
rigAssert "with its text" "$( printf '%s\n' "$rigGot" | LC_ALL=C grep -c -F 'RIG-VAULT-READ' )" 1
rigAssert "and the read succeeds" "$( printf '%s\n' "$rigGot" | tail -1 )" "rc=0"

echo "-- 2. control: an item that does not exist is still refused --"
rigGot="$( rigOp --get-vault-item rig-no-such-item )"
rigAssert "the read fails" "$( printf '%s\n' "$rigGot" | tail -1 )" "rc=1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ VAULT READ NO MEMBER CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'VAULT_READ_NO_MEMBER: OK (%d assertions, offline)\n' "$rigPass"
