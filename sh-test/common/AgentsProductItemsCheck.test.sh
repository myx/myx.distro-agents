#!/usr/bin/env bash
## Behavioural check on `--product-items [--product <id>] [--contact <id> [--tier <tier>]] [--board-state <state>]...`, run rather than read, in a rig: the board items of the team data with their products and projects,
## filtered through the product map in ONE pass over the item files. An item names projects (`mdsc-select-projects`, and the old `projects:` line) and products (the old `products:` line); the products of its
## projects come from the map. A contact filter keeps the items of the products the contact holds at the tier (tier-client unless `--tier` says another), and a product filter keeps one product: both together
## are the two-level filter contact, product, item. Held:
##   1. no filter: a row for each item of the active states, with its products and projects, and `yes` where it names a project selector the filter does not expand; the state processed is left out
##   2. a product filter; a contact filter and a higher tier; both filters together; a state named
##   3. refused with nothing on stdout: an unknown option, a bad contact id, a bad tier, a bad product id, a state that is not a board state
##   4. `--by-text`: a sixth field names the products whose id or name stands in the text of the item as a word (case ignored, `farmhouse` is not `farm`), beside the keys; a product filter then keeps an item
##      that names it in its text too
##   5. only a read: no file is changed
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
rigTmp="$( rigTempDir AgentsProductItemsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/home" "$rigData/contacts/persons" "$rigData/board/backlog" "$rigData/board/running" "$rigData/board/processed" "$rigWs/source/myx/proj.one" "$rigWs/source/myx/proj.two"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: magic-team:product:farm\n' > "$rigWs/source/myx/proj.one/project.inf"
printf 'Name: myx/proj.two\nKeywords: nothing\n' > "$rigWs/source/myx/proj.two/project.inf"
rigPerson(){ ## id, tier, scope tiers
	printf -- '---\ntype: contact\ncontact-id: %s\ndisplay-name: %s\ntier: %s\nscope-tiers: %s\n---\n# %s\n' "$1" "$1" "$2" "$3" "$1" > "$rigData/contacts/persons/$1.md"
}
rigPerson ada tier-contact "farm=tier-admin"
rigPerson bob tier-contact "rmm2=tier-client"
rigItem(){ ## state, file name, the lines of its front matter
	local itemState="$1" itemName="$2" ; shift 2
	printf '%s\n' '---' 'type: task' "$@" '---' '# A matter' > "$rigData/board/$itemState/$itemName.md"
}
rigItem backlog task-one 'mdsc-select-projects: myx/proj.one'
rigItem backlog task-two 'products: rmm2'
rigItem running task-three 'mdsc-select-projects: myx/proj.two'
rigItem backlog task-four 'mdsc-project-selector: --select-all'
rigItem processed task-five 'mdsc-select-projects: myx/proj.one'
rigItem backlog task-six 'mdsc-select-projects: myx/proj.one,myx/proj.two' 'products: rmm2'
rigItem backlog task-seven 'status: free'
printf '%s\n' '# Check RMM2 and the Farm today' >> "$rigData/board/backlog/task-seven.md"
rigItem backlog task-eight 'status: free'
printf '%s\n' '# A farmhouse and rmm20, not products' >> "$rigData/board/backlog/task-eight.md"
mkdir -p "$rigData/board/archived"
rigItem archived task-nine 'item-products: rmm2,newprod'
rigItem archived task-ten 'mdsc-select-projects: myx/proj.one' 'item-products: farm'
rigAs(){ ## words... -- one call as a clean child of the workspace: stdout in out, stderr in err
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigOut(){ LC_ALL=C tr '\t\n' ' |' < "$rigTmp/out" ; }
rigNames(){ LC_ALL=C awk -F'\t' '{ print $2 ; }' "$rigTmp/out" | LC_ALL=C sort | tr '\n' ' ' ; }
rigSums(){ ( cd "$rigTmp" && find data ws -type f -exec cksum {} + | LC_ALL=C sort | cksum ) ; }
rigBefore="$( rigSums )"

echo "-- 1. no filter --"
rigAs bash "$rigTool" --product-items
rigAssert "a row each: state, name, products, projects, selector; processed is left out" "$rigRc $( rigOut )" "0 ITEM: backlog task-eight - - no|ITEM: backlog task-four - - yes|ITEM: backlog task-one farm myx/proj.one no|ITEM: backlog task-seven - - no|ITEM: backlog task-six farm,rmm2 myx/proj.one,myx/proj.two no|ITEM: backlog task-two rmm2 - no|ITEM: running task-three - myx/proj.two no|"

echo "-- 2. the filters --"
rigAs bash "$rigTool" --product-items --product farm
rigAssert "a product: the items that name it or whose project declares it" "$rigRc $( rigNames )" "0 task-one task-six "
rigAs bash "$rigTool" --product-items --product rmm2
rigAssert "a product named on the old line" "$rigRc $( rigNames )" "0 task-six task-two "
rigAs bash "$rigTool" --product-items --contact ada
rigAssert "a contact: the items of the products it holds at tier-client or higher" "$rigRc $( rigNames )" "0 task-one task-six "
rigAs bash "$rigTool" --product-items --contact bob
rigAssert "another contact, another product" "$rigRc $( rigNames )" "0 task-six task-two "
rigAs bash "$rigTool" --product-items --contact ada --tier tier-owner
rigAssert "a higher tier holds nothing here" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"
rigAs bash "$rigTool" --product-items --contact ada --product rmm2
rigAssert "contact and product together, the two levels: nothing, for ada holds farm only" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"
rigAs bash "$rigTool" --product-items --contact bob --product rmm2
rigAssert "contact and product together that meet" "$rigRc $( rigNames )" "0 task-six task-two "
rigAs bash "$rigTool" --product-items --board-state processed
rigAssert "a state named" "$rigRc $( rigOut )" "0 ITEM: processed task-five farm myx/proj.one no|"

echo "-- 3. refused --"
for rigBad in '--bogus' '--contact Bad_Id' '--contact ada --tier admin' '--product Bad_Id' '--board-state nowhere' '--contact' ; do
	rigAs bash "$rigTool" --product-items $rigBad
	rigAssert "refused: $rigBad" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 0 1"
done

echo "-- 4. the text of the items --"
rigAs bash "$rigTool" --product-items --by-text --board-state backlog
rigAssert "a sixth field: the products named as a word in the text, beside the keys" "$rigRc $( LC_ALL=C awk -F'\t' '{ print $2 "=" $6 ; }' "$rigTmp/out" | LC_ALL=C sort | tr '\n' ' ' )" "0 task-eight=- task-four=- task-one=- task-seven=farm,rmm2 task-six=- task-two=- "
rigAs bash "$rigTool" --product-items --by-text --product farm
rigAssert "a product filter keeps an item that names the product in its text" "$rigRc $( rigNames )" "0 task-one task-seven task-six "
rigAs bash "$rigTool" --product-items --product farm
rigAssert "without --by-text the text is not read" "$rigRc $( rigNames )" "0 task-one task-six "

echo "-- 4b. the key item-products --"
rigAs bash "$rigTool" --product-items --board-state archived
rigAssert "its products are the item’s products beside those of its project, once each" "$rigRc $( rigOut )" "0 ITEM: archived task-nine newprod,rmm2 - no|ITEM: archived task-ten farm myx/proj.one no|"
rigAs bash "$rigTool" --product-items --board-state archived --product rmm2
rigAssert "a product filter finds the item that names it by the key" "$rigRc $( rigNames )" "0 task-nine "
rigAs bash "$rigTool" --product-items --board-state archived --contact bob
rigAssert "a contact finds the item of a product it holds by the key" "$rigRc $( rigNames )" "0 task-nine "

echo "-- 4c. the map from stdin --"
rigAs bash "$rigTool" --product-items --contact ada --by-text
rigPlain="$rigRc $( rigOut )"
rigAs bash -c 'bash "$1" --product-map | bash "$1" --product-items --contact ada --map-from-stdin --by-text' rig "$rigTool"
rigAssert "--map-from-stdin with the rows of --product-map gives the same rows" "$rigRc $( rigOut )" "$rigPlain"
rigAs bash -c 'bash "$1" --product-map | sed "s/farm/barn/g" | bash "$1" --product-items --contact ada --map-from-stdin' rig "$rigTool"
rigAssert "a map from stdin that names another product changes the rows: none is built" "$rigRc $( rigOut )" "0 ITEM: backlog task-one barn myx/proj.one no|ITEM: backlog task-six barn,rmm2 myx/proj.one,myx/proj.two no|"

echo "-- 5. only a read --"
rigAssert "no file was made, changed or removed" "$( rigSums )" "$rigBefore"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
