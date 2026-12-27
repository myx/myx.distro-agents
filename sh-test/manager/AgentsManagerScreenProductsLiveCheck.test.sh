#!/usr/bin/env bash
## Behavioural check on the Products root of the console’s Magic Team block: its place beside Planning and Progress and after Team-Rig Clients,
## its empty state, the page with a cache of product cards, and the unchanged control that Planning and Progress still stands at its own root.
## Offline: a rig workspace and team-data store of this check's own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenProductsLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

rigLiveWhere products
{
	printf 'turn\nwait list 10\nroot magic-team\nturn\n'
	printf 'at magic-team\nturn\nrowids KIDS\nget TEAM\n'
	printf 'at @planning\nturn\nget CONTROL\n'
	printf 'at @products\nwait list 20\nturn\nget PRODUCTS\nshow PRODUCTS\n'
} | rigLiveDrive

rigIds(){ ## tag -- the ids the driver printed on its `<tag>=` line
	LC_ALL=C sed -n "s/^$1=//p" "$rigTmp/screen-products.out" | sed -n 1p
}

rigAssert "Products stands beside Planning and Progress, after Team-Rig Clients and before Routines" \
	"$( rigIds KIDS )" ".. activity launch team teamdata contacts rigclients products tools routines planning schedule"
rigAssert "the Products page is the root magic-team/products, carrying the label Products" \
	"$( rigLiveVal PRODUCTS path products ) $( rigLiveVal PRODUCTS title products )" "magic-team/products Products [wrap]"
rigAssert "the Products root says that no product is recorded, with the way to record one in a hint, and has no document rows" \
	"$( rigLiveVal PRODUCTS viewLines products ) $( rigLiveVal PRODUCTS rows products ) $( rigLiveHolds products 'No product is recorded in this team data.' )" "4 1 yes"
rigAssert "control, already passing before this piece: Planning and Progress still stands at its own root" \
	"$( rigLiveVal CONTROL path products )" "magic-team/planning"

## A cache of product cards (`--product-cards-refresh`) names a product: the page lists it, by the title of its card, with the page id of the card in the CARD column and no empty-state sentence.
printf 'ndfa\tNDFA\t4872994862\t2026-12-01T10:00:00.000Z\t/wiki/spaces/MAGIC/pages/4872994862/NDFA\n' > "$rigWs/.local/agents/products-cards.tsv"
rigLiveWhere cards
{
	printf 'turn\nwait list 10\nroot magic-team\nturn\n'
	printf 'at @products\nwait list 20\nturn\nget PRODUCTS\nshow PRODUCTS\n'
} | rigLiveDrive
rigAssert "with a cache of cards the Products page lists the product of the card, with the page id of the card, and no longer says that none is recorded" \
	"$( rigLiveHolds cards 'NDFA' ) $( rigLiveHolds cards '4872994862' ) $( rigLiveHolds cards 'No product is recorded in this team data.' )" "yes yes no"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PRODUCTS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_PRODUCTS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
