#!/usr/bin/env bash
## Behavioural check on a contact as a grantee in the holds walk (`--intern-op-permission-holds contact:<id> <tool> <target>`), run rather than read, in a team rig built here
## (a data root with contacts made by the contacts operations, and the human-owner at the console). A contact holds what its own standing grants reach, and never what a team
## member's floor gives. Held:
##   1. A STANDING GRANT: a call its entry covers is held, through the layer `contact <id>`, whatever the tool
##   2. WHAT IT DOES NOT COVER: another target, another tool and a tool the entry's tool does not stand for are not held
##   3. THE FLOOR IS A MEMBER'S: a tool of the team floor (`WebFetch`) is not held by a contact that holds no entry for it
##   4. A REVOKED GRANT: after `--revoke-permission --contact`, the call is not held
##   5. A CONTACT NOT RECORDED, and a name that is neither a bare name nor `contact:<id>`, are refused, rc 1
## No network. Only the rig's own tree is written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigContacts="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigGrants="$rigPackage/sh-scripts/DistroAgentsGrants.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigContacts" ] && [ -f "$rigTools" ] && [ -f "$rigGrants" ] || rigRefuse "the tools are not at the origin this workspace resolves: $rigPackage/sh-scripts"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactHoldsWalkCheck )" || exit 1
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
rigHolds(){ ## member, tool, target -- the answer line, HOLDS <layer> or NOT-HOLDS, else the rc
	rigEnv bash "$rigTools" --intern-op-permission-holds "$1" "$2" "$3"
	if [ "$rigRc" = 0 ] ; then LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/out" | head -1 ; else printf 'rc %s' "$rigRc" ; fi
}
rigEnv bash "$rigContacts" --collect-contact --id ada --name Ada --email ada@example.org --reached-by keeper-x
[ "$rigRc" = 0 ] || rigRefuse "the contact of the rig could not be recorded: $( cat "$rigTmp/err" )"
rigAllow ada Read '/rig/y/**' human-owner
rigAllow ada Edit '/rig/w/**' human-owner
rigAllow ada Bash '*' human-owner

echo "-- 1. a standing grant --"
rigAssert "a read its entry covers is held through the layer contact ada" "$( rigHolds contact:ada Read /rig/y/f )" "HOLDS contact ada"
rigAssert "an edit its Edit entry covers is held, and a read in the same place too (Edit stands for Read)" "$( rigHolds contact:ada Edit /rig/w/f ):$( rigHolds contact:ada Read /rig/w/f )" "HOLDS contact ada:HOLDS contact ada"
rigAssert "a tool that is no file tool is held by its own entry" "$( rigHolds contact:ada Bash anything )" "HOLDS contact ada"

echo "-- 2. what it does not cover --"
rigAssert "another target is not held" "$( rigHolds contact:ada Read /rig/z/f )" "NOT-HOLDS"
rigAssert "a write where only a read is granted is not held" "$( rigHolds contact:ada Edit /rig/y/f )" "NOT-HOLDS"

echo "-- 3. the floor is a member's --"
rigAssert "a tool of the team floor is not held by the contact" "$( rigHolds contact:ada WebFetch https://example.org )" "NOT-HOLDS"

echo "-- 4. a revoked grant --"
rigEnv bash "$rigGrants" --revoke-permission --contact ada --tool Read --target '/rig/y/**'
rigAssert "the revoke ends 0" "$rigRc" "0"
rigAssert "the call is no longer held" "$( rigHolds contact:ada Read /rig/y/f )" "NOT-HOLDS"

echo "-- 5. names refused --"
rigAssert "a contact not recorded: rc 1" "$( rigHolds contact:nobody Read /rig/y/f )" "rc 1"
rigAssert "a name with a colon that is no contact: rc 1" "$( rigHolds team:ada Read /rig/y/f )" "rc 1"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
