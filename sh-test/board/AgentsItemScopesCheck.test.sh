#!/usr/bin/env bash
## Behavioural check on the scopes of a board item, run rather than read: `AgentsToolsContactsProductItemScopes <item file>` prints the scope words of an item, once each: the words of its `projects:` and `products:` lines,
## the source projects it names with `mdsc-select-projects`, and the products those projects declare (`Declares: magic-team:product:<id>` in their `project.inf`). The decision gate
## (`AgentsToolsItemDecisionsDecisionPartyDecides`) reads them, so a contact that holds tier-admin at a product decides an item that only names a project of it. Held:
##   1. the words of an item that names a project: the project and its product; a project that declares no product gives the project alone; an item with no scope key gives none; the old lines give their words
##   2. a contact with a tier-admin scope for the product decides that item, one with it for the project decides it, and neither decides an item of another project
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsItemScopesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/home" "$rigData/contacts/persons" "$rigWs/source/myx/proj.one" "$rigWs/source/myx/proj.two"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: magic-team:product:farm\n' > "$rigWs/source/myx/proj.one/project.inf"
printf 'Name: myx/proj.two\nKeywords: nothing\n' > "$rigWs/source/myx/proj.two/project.inf"
rigPerson(){ ## id, tier, scope tiers
	printf -- '---\ntype: contact\ncontact-id: %s\ndisplay-name: %s\ntier: %s\nscope-tiers: %s\n---\n# %s\n' "$1" "$1" "$2" "$3" "$1" > "$rigData/contacts/persons/$1.md"
}
rigPerson rig-prod tier-client "farm=tier-admin"
rigPerson rig-proj tier-client "myx/proj.one=tier-admin"
rigPerson rig-guest tier-contact "-"
rigItem(){ ## file name, the lines to put in its front matter
	local itemName="$1" ; shift
	printf '%s\n' '---' 'type: task' "$@" '---' '# A matter' > "$rigTmp/$itemName.md"
}
rigItem item-one 'mdsc-select-projects: myx/proj.one'
rigItem item-two 'mdsc-select-projects: myx/proj.two'
rigItem item-old 'products: rmm2' 'projects: myx/proj.two'
rigItem item-none 'status: free'
rigItem item-key 'item-products: camunda,ndls'
rigItem item-keys 'mdsc-select-projects: myx/proj.one' 'item-products: camunda'
rigIn(){ ## shell words -- run them in a clean child with the item functions loaded
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_ORIGIN="$rigPackage" \
		bash -c '. "$RIG_ORIGIN/sh-lib/board/AgentsTools.ItemDecisions.decl.include" ; . "$RIG_ORIGIN/sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include" ; eval "$1"' rig "$1" ) 2> /dev/null < /dev/null
}
rigScopes(){ rigIn "AgentsToolsContactsProductItemScopes '$rigTmp/$1.md'" | LC_ALL=C sort | tr '\n' ' ' ; }
rigDecides(){ rigIn "AgentsToolsItemDecisionsDecisionPartyDecides 'contact:$1' '$rigTmp/$2.md' && echo decides || echo goes-up" ; }

echo "-- 1. the scope words of an item --"
rigAssert "a project and the product it declares" "$( rigScopes item-one )" "farm myx/proj.one "
rigAssert "a project that declares no product gives the project alone" "$( rigScopes item-two )" "myx/proj.two "
rigAssert "the old lines give their words, and the project is read as well" "$( rigScopes item-old )" "myx/proj.two rmm2 "
rigAssert "no scope key gives none" "$( rigScopes item-none )" ""
rigAssert "the key item-products gives its products, split at the comma" "$( rigScopes item-key )" "camunda ndls "
rigAssert "the key item-products is read beside a project and its declared product" "$( rigScopes item-keys )" "camunda farm myx/proj.one "

echo "-- 2. the decision gate --"
rigPerson rig-camunda tier-client "camunda=tier-admin"
rigAssert "a tier-admin of a product named by item-products decides that item, and not another" "$( rigDecides rig-camunda item-key ) $( rigDecides rig-camunda item-two )" "decides goes-up"
rigAssert "a tier-admin of the product decides an item that names a project of it, and not another" "$( rigDecides rig-prod item-one ) $( rigDecides rig-prod item-two ) $( rigDecides rig-prod item-none )" "decides goes-up goes-up"
rigAssert "a tier-admin of the project decides it, and not another" "$( rigDecides rig-proj item-one ) $( rigDecides rig-proj item-two )" "decides goes-up"
rigAssert "a plain contact decides neither" "$( rigDecides rig-guest item-one ) $( rigDecides rig-guest item-two )" "goes-up goes-up"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
