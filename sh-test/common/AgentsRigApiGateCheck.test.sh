#!/usr/bin/env bash
## Behavioural check on the gate of the rig API, run rather than read, in a team rig built here (a data root with contacts made by the contacts operations): AgentsToolsRigApiGate takes
## a contact, an operation, a workspace and a project, and answers `allow <family>` or one refusal code. No network. Held:
##   1. the operation list: a row an operation with its family, its kind and its minimum tier; the tier a contact tier word or `grant-only`; each operation once
##   2. `rig` is a tool an entry may name, and a target `<family>/<workspace>/<project>/**` covers the family, workspace and project it names and no other
##   3. the codes: no contact, or a contact not recorded, is `unauthenticated`; an operation not on the list is `not-listed`; a tier below the minimum is `tier`, naming the project and the minimum;
##      a grant-only family with no grant is `grant`, naming the family
##   4. a tier is read for the project: the scope tier where the record has one for it, else the record’s own tier; a contact at the minimum or above is allowed
##   5. a grant allows what its target covers: the family of the console by its verb group, in the one workspace and project, and no other; a grant whose signer holds nothing is ignored
##   6. a contact signs a grant for what its own tier reaches: its grant is honoured, and ignored where the signer’s tier does not reach the family
## Offline; only the rig’s own tree is written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigApiGateCheck )" || exit 1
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
rigEnv(){ ## words -- the call, as a clean child of the rig: env first, then what it runs
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) 2> "$rigTmp/err"
}
rigContact(){ ## words after --collect-contact -- run as the human-owner at the console
	rigEnv bash "$rigTool" --collect-contact "$@" --reached-by keeper-x > /dev/null || rigRefuse "a contact of the rig could not be recorded: $( cat "$rigTmp/err" )"
}
rigGate(){ ## contact, operation, workspace, project, [verb group] -- the answer line, a refusal marked by its rc
	local gateOut gateRc=0
	gateOut="$( rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigApiGate.decl.include" && AgentsToolsRigApiGate "$@"' rig "$@" )" || gateRc=$?
	printf '%s|%s' "$gateRc" "$gateOut"
}
rigAllow(){ ## contact id, tool, target, signer -- a standing grant written by the owner of the record
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd "$1" "contact:$2:$3:$4:20261223T000000Z" "$3"' rig "$1" "$2" "$3" "$4" > /dev/null || rigRefuse "a grant of the rig could not be written: $( cat "$rigTmp/err" )"
}
rigContact --id ada --name Ada --email ada@example.org
rigContact --id cleo --name Cleo --email cleo@example.org --tier tier-client
rigContact --id boss --name Boss --email boss@example.org --tier tier-client --scope-tier rmm2=tier-admin
rigContact --id chief --name Chief --email chief@example.org --tier tier-owner
rigListFile="$rigHere/rig/rig-api-ops.list"

echo "-- 1. the operation list --"
rigAssert "the list stands, and each row has four TAB-separated fields: an operation, its family, its kind and its minimum tier" "$( [ -f "$rigListFile" ] && awk -F'\t' '/^#/ || NF == 0 { next ; } NF != 4 { badCount++ ; } END { print ( badCount + 0 ) ; }' "$rigListFile" || echo missing )" "0"
rigAssert "each kind is read, write, console, spawn or session, and each minimum a contact tier or grant-only" "$( awk -F'\t' '/^#/ || NF == 0 { next ; } $3 !~ /^(read|write|console|spawn|session)$/ || $4 !~ /^(tier-(moot|contact|client|admin|owner)|grant-only)$/ { badCount++ ; } END { print ( badCount + 0 ) ; }' "$rigListFile" 2> /dev/null || echo missing )" "0"
rigAssert "each operation is listed once, and the list is not empty" "$( awk -F'\t' '/^#/ || NF == 0 { next ; } { rowCount++ ; if ( $1 in seenSet ) dupCount++ ; seenSet[$1] = 1 ; } END { print ( dupCount + 0 ) ( rowCount > 0 ? " rows" : " none" ) ; }' "$rigListFile" 2> /dev/null || echo missing )" "0 rows"

echo "-- 2. the tool word and the target --"
rigAssert "rig is a tool an entry may name, and a made-up word is not (the control)" "$( rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionHolds.decl.include" ; AgentsToolsPermissionHoldsEntryToolKnown rig && printf yes || printf no ; AgentsToolsPermissionHoldsEntryToolKnown riggy && printf yes || printf no' )" "yesno"
rigCovers(){ ## held, wanted
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionHolds.decl.include" ; AgentsToolsPermissionCovers "$1" "$2" && printf y || printf n' rig "$1" "$2"
}
rigAssert "a target covers the family, workspace and project it names, and what stands under it: yes yes, and no other family, workspace or project, or a way up: no no no no" "$( rigCovers 'read-board/ws1/rmm2/**' 'read-board/ws1/rmm2' )$( rigCovers 'read-board/ws1/rmm2/**' 'read-board/ws1/rmm2/x' ) $( rigCovers 'read-board/ws1/rmm2/**' 'read-tasks/ws1/rmm2' )$( rigCovers 'read-board/ws1/rmm2/**' 'read-board/ws2/rmm2' )$( rigCovers 'read-board/ws1/rmm2/**' 'read-board/ws1/other' )$( rigCovers 'read-board/ws1/rmm2/**' 'read-board/ws1/rmm2/../other' )" "yy nnnn"

echo "-- 3. the codes --"
rigAssert "no contact is unauthenticated" "$( rigGate '' sync:board ws1 rmm2 )" "1|unauthenticated"
rigAssert "a contact that is not recorded is unauthenticated" "$( rigGate nobody sync:board ws1 rmm2 )" "1|unauthenticated"
rigAssert "an operation that is not on the list is not-listed" "$( rigGate chief no-such-operation ws1 rmm2 )" "1|not-listed"
rigAssert "a contact with no tier asking for the board: tier, naming the project and the minimum" "$( rigGate ada sync:board ws1 rmm2 )" "1|tier rmm2 tier-admin"
rigAssert "a console call of a contact at the top tier, with no grant: grant, naming the family" "$( rigGate chief command:console ws1 rmm2 docs )" "1|grant console-docs"
rigAssert "a console call with no verb group is not listed" "$( rigGate chief command:console ws1 rmm2 )" "1|not-listed"

echo "-- 4. the tier is the project’s --"
rigAssert "tier-client reads a document subject: allow" "$( rigGate cleo sync:documents ws1 rmm2 )" "0|allow read-documents"
rigAssert "tier-client does not read the board: tier" "$( rigGate cleo sync:board ws1 rmm2 )" "1|tier rmm2 tier-admin"
rigAssert "a scope tier of admin for the project reads the board there" "$( rigGate boss sync:board ws1 rmm2 )" "0|allow read-board"
rigAssert "and not in another project, where the record’s own tier-client stands" "$( rigGate boss sync:board ws1 other )" "1|tier other tier-admin"
rigAssert "tier-owner posts: allow, by the inbox-write family" "$( rigGate chief command:post ws1 rmm2 )" "0|allow inbox-write"

echo "-- 5. a grant --"
rigAllow cleo rig 'read-board/ws1/rmm2/**' human-owner
rigAssert "a grant of the owner for the board of one workspace and project: allowed there" "$( rigGate cleo sync:board ws1 rmm2 )" "0|allow read-board"
rigAssert "and not in another workspace, or another project, where the tier stands as it was" "$( rigGate cleo sync:board ws2 rmm2 ) $( rigGate cleo sync:board ws1 other )" "1|tier rmm2 tier-admin 1|tier other tier-admin"
rigAllow chief rig 'console-docs/ws1/rmm2/**' human-owner
rigAssert "a grant for a console verb group: that group only, in that workspace and project" "$( rigGate chief command:console ws1 rmm2 docs ) $( rigGate chief command:console ws1 rmm2 board ) $( rigGate chief command:console ws2 rmm2 docs )" "0|allow console-docs 1|grant console-board 1|grant console-docs"
rigAllow ada rig 'read-board/ws1/rmm2/**' keeper-x
rigAssert "a grant whose signer holds nothing is ignored" "$( rigGate ada sync:board ws1 rmm2 )" "1|tier rmm2 tier-admin"

echo "-- 6. a contact signs --"
rigAllow ada rig 'read-board/ws1/rmm2/**' 'contact%3Aboss'
rigAssert "a contact at the tier of the family signs a grant, and it is honoured" "$( rigGate ada sync:board ws1 rmm2 )" "0|allow read-board"
rigContact --id dan --name Dan --email dan@example.org
rigContact --id erin --name Erin --email erin@example.org --tier tier-client
rigAllow dan rig 'read-board/ws1/rmm2/**' 'contact%3Aerin'
rigAssert "a contact below the tier of the family signs one: ignored" "$( rigGate dan sync:board ws1 rmm2 )" "1|tier rmm2 tier-admin"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
