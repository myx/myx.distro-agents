#!/usr/bin/env bash
## Behavioural check on the product map and the backfill of product records, run rather than read, in a rig: `--product-map` prints the map of the team data (the products, the projects that name them, the contacts that hold
## a tier for them, the cards that describe them) and `--product-backfill [--apply]` proposes or records the products that a project names, a contact holds a tier for or a card describes, and that no record holds. Held:
##   1. the proposal: a row for each such product with its name and its sources, none for a recorded one, and nothing written
##   2. a member’s --apply is refused and writes nothing; a syntax error is refused
##   3. the human-owner’s --apply records each with its name, touches no record that was there, and a second run records nothing
##   4. the map: `projprod` and `prodcontact` rows beside the product rows
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsProductBackfillCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/temp" "$rigTmp/home" "$rigData/contacts/persons" "$rigData/contacts/products"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
printf -- '---\ntype: contact\ncontact-id: ada\ndisplay-name: ada\ntier: tier-admin\nscope-tiers: rmm2=tier-client\n---\n# ada\n' > "$rigData/contacts/persons/ada.md"
printf -- '---\ntype: product\nproduct-id: farm\nname: Farm\nsummary: Kept as it is\nadded-by: keeper-x\nadded-at: 2026-12-01 10:00 +0200\n---\n# Product: farm\n\n## Log\n\n' > "$rigData/contacts/products/farm.md"
mkdir -p "$rigWs/source/myx/proj.one" "$rigWs/source/myx/proj.two"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: \\\n\tmagic-team:product:farm \\\n\tmagic-team:product:ghost\n' > "$rigWs/source/myx/proj.one/project.inf"
printf 'Name: myx/proj.two\nKeywords: nothing\n' > "$rigWs/source/myx/proj.two/project.inf"
printf 'farm\tFarm card\t111\t2026-12-01T10:00:00.000Z\t/wiki/f\nnew-card\tNew Card\t222\t2026-12-02T10:00:00.000Z\t/wiki/n\n' > "$rigWs/.local/agents/products-cards.tsv"
rigAgent=""
rigAs(){ ## words... -- one call as a clean child of the workspace, as the member rigAgent where one is set: stdout in out, stderr in err
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig ${rigAgent:+MDAT_SPAWN_AGENT="$rigAgent"} HOME="$rigTmp/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigOut(){ LC_ALL=C tr '\t\n' ' |' < "$rigTmp/out" ; }
rigFiles(){ ( cd "$rigData/contacts/products" && ls | tr '\n' ' ' ) ; }
rigFarmSum="$( cksum < "$rigData/contacts/products/farm.md" )"

echo "-- 1. the proposal --"
rigAs bash "$rigTool" --product-backfill
rigAssert "a row for each product no record holds, with its name and its sources, then the count" "$rigRc $( rigOut )" "0 PROPOSAL: ghost ghost project|PROPOSAL: new-card New Card card|PROPOSAL: rmm2 rmm2 contact|PRODUCT-BACKFILL: 3 proposed|"
rigAssert "nothing was written" "$( rigFiles )" "farm.md "

echo "-- 2. refused --"
rigAgent=keeper-x rigAs bash "$rigTool" --product-backfill --apply
rigAssert "a member’s --apply is refused and writes nothing" "$rigRc $( rigFiles ) $( grep -c 'human-owner' "$rigTmp/err" )" "1 farm.md  1"
rigAs bash "$rigTool" --product-backfill --bogus
rigAssert "an unknown option is refused" "$rigRc $( grep -c -F -- 'syntax is [--apply]' "$rigTmp/err" )" "1 1"

echo "-- 3. the human-owner records --"
rigAs bash "$rigTool" --product-backfill --apply
rigAssert "each product is recorded, then the count" "$rigRc $( rigOut )" "0 RECORDED: ghost ghost project|RECORDED: new-card New Card card|RECORDED: rmm2 rmm2 contact|PRODUCT-BACKFILL: 3 recorded|"
rigAssert "a record each, and the one that was there as it was" "$( rigFiles ) $( cksum < "$rigData/contacts/products/farm.md" | cmp -s - <( printf '%s\n' "$rigFarmSum" ) && echo same || echo changed )" "farm.md ghost.md new-card.md rmm2.md  same"
rigAssert "the name of the card is the name of the record" "$( grep -c -x 'name: New Card' "$rigData/contacts/products/new-card.md" )" "1"
rigAs bash "$rigTool" --product-backfill --apply
rigAssert "a second run records nothing" "$rigRc $( rigOut ) $( rigFiles )" "0 PRODUCT-BACKFILL: 0 recorded| farm.md ghost.md new-card.md rmm2.md "

echo "-- 4. the map --"
rigAs bash "$rigTool" --product-map
rigAssert "the pairs of project and product, and of product and contact, follow the product rows" "$rigRc $( grep -c -x -F "$( printf 'projprod\tmyx/proj.one\tghost' )" "$rigTmp/out" ) $( grep -c -x -F "$( printf 'prodcontact\trmm2\tada\ttier-client' )" "$rigTmp/out" ) $( grep -c '^product' "$rigTmp/out" )" "0 1 1 4"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
