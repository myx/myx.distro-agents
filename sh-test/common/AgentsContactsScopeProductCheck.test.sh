#!/usr/bin/env bash
## Behavioural check on the scope of a contact’s tier (`--scope-tier <scope>=<tier>`), run rather than read, in a rig: the scope is a product id. Where the Contacts store records any product, a new scope must name a
## recorded product, and the refusal says how to record one. Held:
##   1. while no product is recorded, any slug is a scope, as it was
##   2. once a product is recorded, its id is taken as a scope, and an id that no product has is refused with nothing written
##   3. what is stored stays: a scope already on a contact that names no product is kept when the contact is changed in another field
##   4. the team scope (`*`) is no product and is taken
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsScopeProductCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents/members/keeper-x" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/data"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigTmp/ws/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigTmp/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
rigAs(){ ## words... -- one call as a clean child of the rig, in team-rig mode: stdout in out, stderr in err
	( cd "$rigTmp/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigCollect(){ ## contact id, the words after the id...
	local colId="$1" ; shift
	rigAs bash "$rigTool" --collect-contact --id "$colId" --name "Person $colId" --email "$colId@example.org" --tier tier-contact "$@" --reached-by keeper-x
}
rigScopes(){ ## contact id -- the stored scope tiers
	awk -F': ' '$1 == "scope-tiers" { print $2 ; }' "$rigTmp/data/contacts/persons/$1.md" 2> /dev/null
}

echo "-- 1. no product is recorded --"
rigCollect eve --scope-tier old=tier-admin
rigAssert "any slug is a scope, as it was" "$rigRc $( rigScopes eve )" "0 old=tier-admin"

echo "-- 2. a product is recorded --"
rigAs bash "$rigTool" --collect-product --id rmm2 --name RMM2
[ "$rigRc" = 0 ] || rigRefuse "the product could not be recorded: $( cat "$rigTmp/err" )"
rigCollect ada --scope-tier rmm2=tier-client
rigAssert "the id of the product is taken" "$rigRc $( rigScopes ada )" "0 rmm2=tier-client"
rigCollect bob --scope-tier nope=tier-client
rigAssert "an id no product has is refused, and nothing is written" "$rigRc $( [ -f "$rigTmp/data/contacts/persons/bob.md" ] && echo written || echo none )" "1 none"
rigAssert "the refusal names the id and the operation that records a product" "$( grep -c -F 'nope' "$rigTmp/err" ) $( grep -c -F -e '--collect-product' "$rigTmp/err" )" "1 1"

echo "-- 3. what is stored stays --"
rigAs bash "$rigTool" --collect-contact --id eve --name "Eve Changed" --correct --reached-by keeper-x
rigAssert "the scope of eve that names no product is kept when her name is changed" "$rigRc $( rigScopes eve )" "0 old=tier-admin"

echo "-- 4. the team scope --"
rigCollect dan --scope-tier '*=tier-admin'
rigAssert "the whole team is no product and is taken" "$rigRc $( [ -f "$rigTmp/data/contacts/persons/dan.md" ] && echo written || echo none )" "0 written"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
