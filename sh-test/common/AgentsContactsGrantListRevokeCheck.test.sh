#!/usr/bin/env bash
## Behavioural check on the standing grants of a contact, listed and revoked through the grants tool, run rather than read, in a team rig built here (a data root with
## contacts made by the contacts operations, and the human-owner at the console). A standing grant is an entry of the `allows:` of the contact's record. Held:
##   1. LIST: `--list-permissions --contact <id>` prints a row a grant: `contact`, the tool, the target, `-`, `<granted by>@<time>`, `none`; a contact with no grant gets no row and rc 0
##   2. LIST REFUSALS: a contact that is not recorded, `--contact` with `--member`, and `--contact` with `--session-id` are refused, rc 1, and print no row
##   3. REVOKE: `--revoke-permission --contact <id> --tool <tool> --target <target>` takes the entries of that tool and target out of the record, each signer's, and the
##      other entries stay; the next list does not show it, and the dated log of the record says it
##   4. REVOKE REFUSALS: a tool and target no entry holds, and a missing --tool or --target, are refused, rc 1, and the record is as it was
##   5. THE GATE FOLLOWS: a call the only entry covering it allowed is no longer allowed by the permission model (`--contact-access <id> --tool --target` answers NO-GRANT)
## No network. Only the rig's own tree is written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigContacts="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigGrants="$rigPackage/sh-scripts/DistroAgentsGrants.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigContacts" ] && [ -f "$rigGrants" ] || rigRefuse "the tools are not at the origin this workspace resolves: $rigPackage/sh-scripts"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsGrantListRevokeCheck )" || exit 1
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
rigRc=0
rigEnv(){ ## words -- the call, as a clean child of the rig, its rc in rigRc, its output in out and err
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
}
rigAllow(){ ## contact id, tool, target, signer -- a standing grant written by the owner of the record
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd "$1" "contact:$2:$3:$4:20261223T000000Z" "$3"' rig "$1" "$2" "$3" "$4"
	[ "$rigRc" = 0 ] || rigRefuse "a grant of the rig could not be written: $( cat "$rigTmp/err" )"
}
rigRows(){ ## the output rows, the tool's own banner line left out
	LC_ALL=C grep -v '^SystemContext:' "$rigTmp/out" | LC_ALL=C tr '\t' '|' | LC_ALL=C tr '\n' '/'
}
rigRecord="$rigData/contacts/persons/ada.md"
rigEnv bash "$rigContacts" --collect-contact --id ada --name Ada --email ada@example.org --reached-by keeper-x
[ "$rigRc" = 0 ] || rigRefuse "the contact of the rig could not be recorded: $( cat "$rigTmp/err" )"
rigEnv bash "$rigContacts" --collect-contact --id bob --name Bob --email bob@example.org --reached-by keeper-x
[ "$rigRc" = 0 ] || rigRefuse "the second contact of the rig could not be recorded: $( cat "$rigTmp/err" )"
rigAllow ada Read '/rig/x/**' human-owner
rigAllow ada Edit '/rig/x/**' human-owner
rigAllow ada Read '/rig/y/**' human-owner

echo "-- 1. list --"
rigEnv bash "$rigGrants" --list-permissions --contact ada
rigAssert "a row a grant: contact, the tool, the target, no place, signer@time, no expiry" "$rigRc $( rigRows )" "0 contact|Read|/rig/x/**|-|human-owner@20261223T000000Z|none/contact|Edit|/rig/x/**|-|human-owner@20261223T000000Z|none/contact|Read|/rig/y/**|-|human-owner@20261223T000000Z|none/"
rigEnv bash "$rigGrants" --list-permissions --contact bob
rigAssert "a contact with no grant gets no row, rc 0" "$rigRc [$( rigRows )]" "0 []"

echo "-- 2. list refusals --"
rigEnv bash "$rigGrants" --list-permissions --contact nobody
rigAssert "a contact not recorded: rc 1, no row" "$rigRc [$( rigRows )]" "1 []"
rigEnv bash "$rigGrants" --list-permissions --contact ada --member keeper-x
rigAssert "--contact with --member: rc 1, no row" "$rigRc [$( rigRows )]" "1 []"
rigEnv bash "$rigGrants" --list-permissions --contact ada --session-id rig-session
rigAssert "--contact with --session-id: rc 1, no row" "$rigRc [$( rigRows )]" "1 []"

echo "-- 3. revoke --"
rigBefore="$( cat "$rigRecord" )"
rigEnv bash "$rigGrants" --revoke-permission --contact ada --tool Read --target '/rig/x/**'
rigAssert "the revoke ends 0" "$rigRc" "0"
rigEnv bash "$rigGrants" --list-permissions --contact ada
rigAssert "the entry of that tool and target is gone, the others stay" "$rigRc $( rigRows )" "0 contact|Edit|/rig/x/**|-|human-owner@20261223T000000Z|none/contact|Read|/rig/y/**|-|human-owner@20261223T000000Z|none/"
rigAssert "the dated log of the record says it" "$( LC_ALL=C grep -c -E '^- [0-9-]+ [0-9:]+ [+-][0-9]+ -- .* -- revoked: Read /rig/x/\*\*' "$rigRecord" || : )" "1"

echo "-- 4. revoke refusals --"
rigBefore="$( cat "$rigRecord" )"
rigEnv bash "$rigGrants" --revoke-permission --contact ada --tool Read --target '/rig/none/**'
rigAssert "a tool and target no entry holds: rc 1" "$rigRc" "1"
rigEnv bash "$rigGrants" --revoke-permission --contact ada --tool Read
rigAssert "a missing --target: rc 1" "$rigRc" "1"
rigEnv bash "$rigGrants" --revoke-permission --contact nobody --tool Read --target '/rig/y/**'
rigAssert "a contact not recorded: rc 1" "$rigRc" "1"
rigAssert "the record is as it was" "$( cat "$rigRecord" )" "$rigBefore"

echo "-- 5. the gate follows --"
rigEnv bash "$rigContacts" --contact-access ada --tool Read --target '/rig/y/f'
rigAssert "control: a call the entry of /rig/y covers is allowed" "$rigRc $( LC_ALL=C grep -c '^GRANT:' "$rigTmp/out" || : )" "0 1"
rigEnv bash "$rigGrants" --revoke-permission --contact ada --tool Read --target '/rig/y/**'
rigEnv bash "$rigContacts" --contact-access ada --tool Read --target '/rig/y/f'
rigAssert "after the revoke the same call is no longer allowed" "$rigRc $( LC_ALL=C grep -c '^NO-GRANT:' "$rigTmp/out" || : )" "1 1"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
