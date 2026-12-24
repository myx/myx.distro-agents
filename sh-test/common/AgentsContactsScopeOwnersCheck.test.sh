#!/usr/bin/env bash
## Behavioural check on who may write a tier, run rather than read, in a rig: any number of contacts own a scope, and each writes tiers inside its own scope. The caller is the contact of its rig-client session, which the rig
## wrote after the key proof (`sessions/<id>/rig-client.session`, state `authenticated`, identity `contact:<id>`); it is never a name or a label the caller supplies. The one rule of holds applies: a contact stands, for a scope,
## at its own entry for that scope, even where lower than its team tier, else at its team tier. Held:
##   1. a contact that owns the scope `farm` writes a `--scope-tier farm=...` of another contact, and not a tier of another scope or of the team
##   2. a contact that owns the scope `rmm2` does the same inside `rmm2`, beside the first: two owners at once, each only inside its own scope
##   3. a team owner writes the team tier (`--tier`)
##   4. a team client, a session not yet authenticated, and a team owner whose entry for the scope is lower, write nothing in that scope
##   5. a refusal writes nothing, and is the member’s ask as before: the record is as it was
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsScopeOwnersCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/sessions" "$rigTmp/home" "$rigData/contacts/persons"
rigPerson(){ ## id, tier, scope tiers
	printf -- '---\ntype: contact\ncontact-id: %s\ndisplay-name: %s\ntier: %s\nscope-tiers: %s\n---\n# %s\n' "$1" "$1" "$2" "$3" "$1" > "$rigData/contacts/persons/$1.md"
}
rigPerson t-boss tier-owner "-"
rigPerson t-farm tier-client "farm=tier-owner"
rigPerson t-rmm tier-contact "rmm2=tier-owner"
rigPerson t-low tier-client "-"
rigPerson t-lowered tier-owner "farm=tier-contact"
printf -- '---\ntype: contact\ncontact-id: tgt\ndisplay-name: tgt\ntier: tier-contact\n---\n# tgt\n' > "$rigData/contacts/persons/tgt.md"
rigSession(){ ## session id, state, identity -- the record the rig writes
	mkdir -p "$rigWs/.local/agents/sessions/$1"
	printf 'carrier: ssh\nstate: %s\nidentity: %s\nopened-at: 2026-12-24T10:00:00Z\n' "$2" "$3" > "$rigWs/.local/agents/sessions/$1/rig-client.session"
}
rigSession s-boss authenticated contact:t-boss
rigSession s-farm authenticated contact:t-farm
rigSession s-rmm authenticated contact:t-rmm
rigSession s-low authenticated contact:t-low
rigSession s-lowered authenticated contact:t-lowered
rigSession s-pre connected rig-client-unauthenticated
rigAs(){ ## session id, words... -- one call as a clean child of the workspace, in the session: stdout in out, stderr in err
	local asSession="$1"
	shift
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" MDAT_SESSION_ID="$asSession" MDAT_RIG_ACTS_AS=magic-coordinator \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigField(){ ## key -- the value of one front matter line of the target, or a hyphen
	local fieldValue
	fieldValue="$( sed -n "s/^$1: //p" "$rigData/contacts/persons/tgt.md" )"
	printf '%s\n' "${fieldValue:--}"
}

echo "-- 1. an owner of the scope farm --"
rigAs s-farm bash "$rigTool" --collect-contact --id tgt --scope-tier farm=tier-client
rigAssert "writes a tier for another contact inside its scope" "$rigRc $( rigField scope-tiers )" "0 farm=tier-client"
rigAs s-farm bash "$rigTool" --collect-contact --id tgt --scope-tier rmm2=tier-client
rigAssert "writes none in another scope" "$rigRc $( rigField scope-tiers )" "1 farm=tier-client"
rigAs s-farm bash "$rigTool" --collect-contact --id tgt --tier tier-client
rigAssert "and none of the team tier" "$rigRc $( rigField tier )" "1 tier-contact"

echo "-- 2. an owner of the scope rmm2, beside it --"
rigAs s-rmm bash "$rigTool" --collect-contact --id tgt --scope-tier rmm2=tier-admin
rigAssert "writes inside rmm2, and the entry of farm is as it was" "$rigRc $( rigField scope-tiers )" "0 farm=tier-client,rmm2=tier-admin"
rigAs s-rmm bash "$rigTool" --collect-contact --id tgt --scope-tier farm=tier-owner
rigAssert "and not inside farm" "$rigRc $( rigField scope-tiers )" "1 farm=tier-client,rmm2=tier-admin"

echo "-- 3. a team owner --"
rigAs s-boss bash "$rigTool" --collect-contact --id tgt --tier tier-client
rigAssert "writes the team tier" "$rigRc $( rigField tier )" "0 tier-client"

echo "-- 4. no owner of the scope --"
rigAs s-low bash "$rigTool" --collect-contact --id tgt --scope-tier farm=tier-contact
rigAssert "a team client writes no tier in a scope" "$rigRc $( rigField scope-tiers )" "1 farm=tier-client,rmm2=tier-admin"
rigAs s-pre bash "$rigTool" --collect-contact --id tgt --scope-tier farm=tier-contact
rigAssert "a session not yet authenticated writes none" "$rigRc $( rigField scope-tiers )" "1 farm=tier-client,rmm2=tier-admin"
rigAs s-lowered bash "$rigTool" --collect-contact --id tgt --scope-tier farm=tier-contact
rigAssert "a team owner whose entry for the scope is lower is no owner of it" "$rigRc $( rigField scope-tiers )" "1 farm=tier-client,rmm2=tier-admin"
rigAs s-lowered bash "$rigTool" --collect-contact --id tgt --tier tier-admin
rigAssert "and is the owner of the team" "$rigRc $( rigField tier )" "0 tier-admin"

echo "-- 5. a refusal --"
rigAs s-low bash "$rigTool" --collect-contact --id tgt --tier tier-owner
rigAssert "says the tier is the owner’s to set, and writes nothing" "$rigRc $( [ "$( grep -c 'owner' "$rigTmp/err" )" -ge 1 ] && echo said || echo silent ) $( rigField tier )" "1 said tier-admin"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
