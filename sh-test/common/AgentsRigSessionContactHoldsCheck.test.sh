#!/usr/bin/env bash
## Behavioural check on a call that runs as the contact of its rig-client session, run rather than read, in a team rig built here with two contacts, each with a registered client and an authenticated
## session. The call acts as the identity its session record names (`contact:<id>`), and the holds walk judges that identity by the contact’s own standing grants. No network. Held:
##   1. a call in the session of contact ada holds what a standing grant of ada covers, through the layer `contact ada`
##   2. the same call without that grant is not held, and a call of the session naming a member is refused with the refusal naming `contact:ada`
##   3. a call in the session of contact bob does not hold ada’s grant, and holds its own; the grants of one contact are the other’s nowhere
##   4. a closed session (the client revoked) acts as a word that is no contact, and holds nothing of ada’s grant
## Offline; only the rig’s own tree is written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] && [ -f "$rigTools" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigPackage/sh-scripts"
rigKeygen="$( PATH=/usr/bin:/bin command -v ssh-keygen )" || rigRefuse "this machine has no ssh-keygen"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigSessionContactHoldsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigHome" "$rigData"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
mkdir -p "$rigWs/.local/agents/members/keeper-x"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
rigIn="" rigSession=""
rigEnv(){ ## words -- the call as a clean child of the rig, its standard input the file rigIn, else none; rigSession, where set, is the session the call runs in
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" ${rigSession:+MDAT_SESSION_ID="$rigSession"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
}
rigActing(){ ## -- the acting member of a call in the session rigSession
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.ActingMember.decl.include" && AgentsToolsActingMember'
}
rigHolds(){ ## tool, target -- the answer line of the holds walk for the member a call in the session rigSession acts as
	local holdsActing
	holdsActing="$( rigActing )"
	rigEnv bash "$rigTools" --intern-op-permission-holds "$holdsActing" "$1" "$2" --session-id "$rigSession" | LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' | LC_ALL=C sed -n 1p
}
rigAllow(){ ## contact id, tool, target -- a standing grant written by the owner of the record
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd "$1" "contact:$2:$3:human-owner:20261223T000000Z" "$3"' rig "$1" "$2" "$3" > /dev/null \
		|| rigRefuse "a grant of the rig could not be written: $( cat "$rigTmp/err" )"
}
rigSessionFn(){ ## function and words -- the session file sourced first
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigSession.decl.include" && "$@"' rig "$@"
}
for rigName in ada bob ; do
	"$rigKeygen" -q -t ed25519 -N '' -C "rig-$rigName" -f "$rigTmp/key-$rigName" < /dev/null > /dev/null 2>&1 || rigRefuse "a key could not be made"
	rigEnv bash "$rigTool" --collect-contact --id "$rigName" --name "$rigName" --email "$rigName@example.org" --reached-by keeper-x > /dev/null || rigRefuse "the contact $rigName could not be recorded: $( cat "$rigTmp/err" )"
	rigIn="$rigTmp/key-$rigName.pub" rigEnv bash "$rigTool" --collect-rig-client --contact "$rigName" --workspace "Laptop" > /dev/null || rigRefuse "a client of $rigName could not be registered: $( cat "$rigTmp/err" )"
	rigIn=""
done
rigAda="$( rigSessionFn AgentsToolsRigSession ssh )" rigBob="$( rigSessionFn AgentsToolsRigSession ssh )"
rigSessionFn AgentsToolsRigSessionAuthenticate "$rigAda" ada-laptop > /dev/null || rigRefuse "the session of ada could not be authenticated: $( cat "$rigTmp/err" )"
rigSessionFn AgentsToolsRigSessionAuthenticate "$rigBob" bob-laptop > /dev/null || rigRefuse "the session of bob could not be authenticated: $( cat "$rigTmp/err" )"
rigAllow ada Read '/rig/y/**'
rigAllow bob Read '/rig/z/**'

echo "-- 1. a call in the session of ada, with her grant --"
rigSession="$rigAda"
rigAssert "the call acts as the contact its session names" "$( rigActing )" "contact:ada"
rigAssert "a read her grant covers is held through the layer contact ada" "$( rigHolds Read /rig/y/f )" "HOLDS contact ada"

echo "-- 2. the same call without the grant --"
rigAssert "a read no grant of ada covers is not held" "$( rigHolds Read /rig/z/f )" "NOT-HOLDS"
rigAssert "a write where only a read is granted is not held" "$( rigHolds Edit /rig/y/f )" "NOT-HOLDS"
rigActingRc=0
rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.ActingMember.decl.include" && AgentsToolsActingMemberCheck magic-coordinator rig-check' > /dev/null || rigActingRc=$?
rigAssert "a call naming another member is refused, the refusal naming contact:ada" "$rigActingRc $( LC_ALL=C grep -c -F 'this session acts as contact:ada' "$rigTmp/err" || : )" "1 1"

echo "-- 3. a call in the session of bob --"
rigSession="$rigBob"
rigAssert "the call acts as bob" "$( rigActing )" "contact:bob"
rigAssert "ada’s grant is not bob’s" "$( rigHolds Read /rig/y/f )" "NOT-HOLDS"
rigAssert "bob holds his own grant" "$( rigHolds Read /rig/z/f )" "HOLDS contact bob"

echo "-- 4. a closed session --"
rigSession=""
rigAssert "the client of ada is revoked" "$( rigEnv bash "$rigTool" --revoke-rig-client ada-laptop )" "RIG-CLIENT: ada-laptop revoked"
rigRequestRc=0 rigRequest="$( rigSessionFn AgentsToolsRigSessionRequest "$rigAda" )" || rigRequestRc=$?
rigAssert "the next call of her session answers revoked" "$rigRequestRc $rigRequest $( cat "$rigTmp/err" )" "1 revoked "
rigSession="$rigAda"
rigAssert "the session of a revoked client acts as a word that is no contact" "$( rigActing )" "rig-client-closed"
rigAssert "that word holds nothing of ada’s grant" "$( rigHolds Read /rig/y/f )" "NOT-HOLDS"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
