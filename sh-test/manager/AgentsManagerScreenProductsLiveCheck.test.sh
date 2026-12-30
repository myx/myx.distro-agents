#!/usr/bin/env bash
## Behavioural check on the Products root of the console’s Magic Team block: its place beside Planning and Progress and after Team-Rig Clients,
## its empty state, the page with a cache of product cards, the card of one product with its work and what is stuck in it, and the unchanged control that Planning and Progress still stands at its own root.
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
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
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
	"$( rigIds KIDS )" ".. activity launch team teamdata contacts rigclients products outside search tools routines planning schedule"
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

## The card of one product, with work of its own and of another beside it.
rigData="$rigStore"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
rigContacts(){ ## the operation, its words...
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=magic-tester MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" \
		MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsContacts.fn.sh" "$@" ) > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigContacts --collect-product --id rmm2 --name "Remote manager" --summary "Looks after routers" --jira RMM --confluence RMMDOC
rigContacts --collect-product --id zeta --name "Zeta"
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-contact --id ada --name "Ada Scoped" --organisation acme --scope-tier rmm2=tier-client --reached-by magic-tester
rigContacts --collect-contact --id zed --name "Zed Elsewhere" --organisation acme --scope-tier zeta=tier-client --reached-by magic-tester
rigLiveOp --agents-config-option magic-team --upsert JIRA_SITE acme.example.invalid > "$rigTmp/option.out" || rigRefuse "the site of the tracker was not written: $( < "$rigTmp/option.out" )"
rigOwnerBoardReady || rigRefuse "the board could not be made"
rigItem(){ ## state, name, header lines, title
	printf -- '---\ntype: task\nowner: magic-tester\ndate: 2026-11-01 08:00 +0200\n%s\n---\n\n# %s\n\nThe text of the item.\n' "$3" "$4" | rigOwnerBoardPut "$1" "$2.md" || rigRefuse "the item $2 could not be written"
}
rigItem backlog task-20261101T0900Z-base 'item-products: rmm2' 'The base'
rigItem backlog task-20261101T0930Z-side 'item-products: rmm2' 'The side'
rigItem blocked task-20261101T1000Z-mid $'item-products: rmm2\nblocked-by: task-gone' 'The middle'
rigItem blocked task-20261101T1300Z-zeta $'item-products: zeta\ncondition: waits for a word' 'Zebra own wait'
rigOwnerWrap '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Write.decl.include" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnScope.decl.include" || exit 1
mkdir -p "$MMDAPP/.local/agents/spawned/s-one" || exit 1
printf -- "---\nsession-id: s-one\nspawn-id: s-one\nhost: %s\nworkspace: ws-live-rig\nowner: magic-tester\nstatus: spawn-started\nstarted-at: 2026-11-07 09:00 +0200\nroutine: nightly\nitem-products: rmm2\n---\n\n# Spawn session: s-one\n" "$( hostname -s )" | AgentsSpawnRecordWrite s-one s-one || exit 1
AgentsToolsSpawnScopeIndexAdd "$MMDAPP/.local/agents/spawned/s-one/s-one.spawn.md"' "write the session s-one" || rigRefuse "the session could not be written"

rigCard="$( rigLiveOp --manager-product-read rmm2 )"
rigAssert "the read of a product gives the frame the rig portal draws, then its stuck rows and its record" \
	"$( printf '%s\n' "$rigCard" | LC_ALL=C awk -F '\t' 'NR == 1 { print ( /"name":"Remote manager"/ && /"address":"https:\/\/acme.example.invalid\/browse\/RMM"/ && /"sessions":1,"stuck":2/ ? "frame" : $0 ) ; next ; } $0 == "record" { inRecord = 1 ; print ; next ; } inRecord { recordLines++ ; next ; } { print $1, $2 ; } END { print ( recordLines > 3 ? "text" : "no text" ) ; }' | LC_ALL=C sort )" \
	$'frame\nitem task-20261101T1000Z-mid\nrecord\nsession s-one\ntext'
rigCard="$( rigLiveOp --manager-product-read nothing )" ; rigStatus=$?
rigAssert "a product that is not there is refused in one line" "$rigStatus $( [ "${rigCard/no product nothing in this team data/}" = "$rigCard" ] && printf '%s' "$rigCard" || echo said )" "1 said"

rigCardDrive(){ ## tag, the rest of the script as printf text -- the screen in Products, on the row of rmm2
	rigLiveWhere "$1"
	printf '%b' "size 150 60\nturn\nwait list 10\nroot magic-team\nturn\nat @products\nwait list 20\nturn\nselect rmm2\nturn\nwait view 60\nturn\n$2" | rigLiveDrive
}
rigCardDrive card 'show PAGE\n'
rigMissing=""
for rigWord in "Remote manager" "Looks after routers" "https://acme.example.invalid/browse/RMM" "RMMDOC" "Its work" "backlog" "What is stuck" "The middle" "Blocked work" "s-one" "The record" ; do
	[ "$( rigLiveHolds card "$rigWord" )" = yes ] || rigMissing+="[$rigWord]"
done
rigAssert "the page of a product says what it is, its keys with their addresses, how its work stands, what is stuck in it, and its record" "$rigMissing" ""
rigAssert "each count stands by its name, and a state with no item has no line" \
	"$( LC_ALL=C sed -n -E 's/^PAGE\|│ (running|review|blocked|pending|backlog|parked|sessions|stuck) +([0-9]+) .*$/\1 \2/p' "$rigTmp/screen-card.out" | tr '\n' ',' )" "blocked 1,backlog 2,sessions 1,stuck 2,"
rigAssert "its people stand with the id and the tier each holds for it" "$( LC_ALL=C grep -c -E '^PAGE[|]│ +Ada Scoped +ada +tier-client' "$rigTmp/screen-card.out" ) $( rigLiveHolds card 'Its people' )" "1 yes"
rigAssert "nothing of another product stands there" "$( rigLiveHolds card 'Zebra own wait' ) $( rigLiveHolds card 'Zed Elsewhere' )" "no no"
rigAssert "the board was read once, for the product looked at" "$( rigLiveCalls '^--manager-product-read ' card )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PRODUCTS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_PRODUCTS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
