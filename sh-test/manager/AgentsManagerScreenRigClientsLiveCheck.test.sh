#!/usr/bin/env bash
## Behavioural check on the Team-Rig Clients and Products roots of the console’s Magic Team block, run rather than read: their place beside Contacts, their empty states, and their rows from the Contacts store of the team data.
## Held: Team-Rig Clients stands after Contacts and before Products; with no client registered it says so in one sentence; with clients it gives a row a client by its id and a table with its contact, workspace label, state,
## fingerprint and tiers, a revoked client reading `revoked`; Products says so where none is recorded and gives a row a product with its name and keys where some are. Each read is the real `--manager-team-data-*` operation of
## the real dispatcher, asked once.
## Offline: a rig workspace and team-data store of this check’s own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenRigClientsLiveCheck )" || exit 1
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
rigIds(){ ## drive, tag -- the ids the driver printed on its `<tag>=` line of that drive
	LC_ALL=C sed -n "s/^$2=//p" "$rigTmp/screen-$1.out" | sed -n 1p
}
rigDrive(){ ## tag, root -- the screen at that root of the Magic Team block, its page read and shown
	rigLiveWhere "$1"
	{
		printf 'turn\nwait list 10\nroot magic-team\nturn\nat magic-team\nturn\nrowids KIDS\n'
		printf 'at @%s\nwait list 20\nturn\nrowids IDS\nget PAGE\nshow PAGE\n' "$2"
	} | rigLiveDrive
}

echo "-- 1. nothing recorded --"
rigDrive rcnone rigclients
rigAssert "Team-Rig Clients stands after Contacts and before Products" "$( rigIds rcnone KIDS )" ".. activity launch team teamdata contacts rigclients products outside search tools routines planning schedule"
rigAssert "the page is the root magic-team/rigclients, with the label Team-Rig Clients" "$( rigLiveVal PAGE path rcnone ) $( rigLiveVal PAGE title rcnone )" "magic-team/rigclients Team-Rig Clients [wrap]"
rigAssert "with no client registered it says so, in one sentence" "$( rigLiveHolds rcnone 'No rig client is registered in this team data.' )" "yes"
rigDrive prnone products
rigAssert "Products with none recorded says so, in one sentence" "$( rigLiveHolds prnone 'No product is recorded in this team data.' )" "yes"

echo "-- 2. clients and products recorded --"
mkdir -p "$rigStore/contacts/persons" "$rigStore/contacts/rig-clients" "$rigStore/contacts/products"
printf -- '---\ntype: contact\ncontact-id: boss\ndisplay-name: Boss\ntier: tier-owner\nscope-tiers: -\n---\n# Boss\n' > "$rigStore/contacts/persons/boss.md"
printf -- '---\ntype: contact\ncontact-id: ada\ndisplay-name: Ada\ntier: tier-admin\nscope-tiers: rmm2=tier-client\n---\n# Ada\n' > "$rigStore/contacts/persons/ada.md"
printf -- '---\ntype: rig-client\nclient-id: boss-laptop\ncontact-id: boss\nstate: active\nfingerprint: SHA256:bossprint\nworkspace: Laptop\n---\n# Rig client boss-laptop\n' > "$rigStore/contacts/rig-clients/boss-laptop.md"
printf -- '---\ntype: rig-client\nclient-id: ada-desk\ncontact-id: ada\nstate: revoked\nfingerprint: SHA256:adaprint\nworkspace: Desk\n---\n# Rig client ada-desk\n' > "$rigStore/contacts/rig-clients/ada-desk.md"
printf -- '---\ntype: product\nproduct-id: meloscope\nname: Meloscope\nsummary: The product\nconfluence-space-key: MEL\njira-project-key: MELP\n---\n# Product: meloscope\n' > "$rigStore/contacts/products/meloscope.md"
printf -- '---\ntype: product\nproduct-id: farm\nname: Farm\n---\n# Product: farm\n' > "$rigStore/contacts/products/farm.md"
mkdir -p "$rigTmp/bin" "$rigWs/source/myx/proj.one" "$rigWs/source/myx/proj.two"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$rigCommon" > "$rigTmp/bin/myx.common" ; chmod +x "$rigTmp/bin/myx.common"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: magic-team:product:meloscope\n' > "$rigWs/source/myx/proj.one/project.inf"
printf 'Name: myx/proj.two\nKeywords: nothing\n' > "$rigWs/source/myx/proj.two/project.inf"
rigDrive rcrows rigclients
rigAssert "a row a client, by its id, after the way up" "$( rigIds rcrows IDS )" ".. ada-desk boss-laptop"
rigAssert "the table gives the id, the contact, the label, the state, the fingerprint and the tiers of each" \
	"$( rigLiveHolds rcrows 'boss-laptop' ) $( rigLiveHolds rcrows 'Laptop' ) $( rigLiveHolds rcrows 'SHA256:bossprint' ) $( rigLiveHolds rcrows 'tier-owner' ) $( rigLiveHolds rcrows 'rmm2=' )" "yes yes yes yes yes"
rigAssert "a revoked client reads revoked" "$( rigLiveHolds rcrows 'revoked' )" "yes"
rigAssert "the page asked the operation of the real dispatcher once" "$( rigLiveCalls '^--manager-team-data-rig-clients$' rcrows )" "1"
rigDrive prrows products
rigAssert "a row a product, by its id, after the way up: the recorded ones, and rmm2 that only a contact holds a tier for" "$( rigIds prrows IDS )" ".. farm meloscope rmm2"
rigAssert "the table gives the name, the id, the summary and the keys" \
	"$( rigLiveHolds prrows 'Meloscope' ) $( rigLiveHolds prrows 'The product' ) $( rigLiveHolds prrows 'MEL' ) $( rigLiveHolds prrows 'MELP' )" "yes yes yes yes"
rigAssert "rmm2, held by a contact and recorded nowhere, reads not recorded with its access; meloscope shows the project that names it" \
	"$( rigLiveHolds prrows 'rmm2' ) $( rigLiveHolds prrows 'not recorded' ) $( rigLiveHolds prrows 'ada=tier-client' ) $( rigLiveHolds prrows 'myx/proj.one' )" "yes yes yes yes"
rigAssert "the page says how many projects name no product" "$( rigLiveHolds prrows '1 projects name no product.' )" "yes"
rigAssert "the page asked the operation of the real dispatcher once" "$( rigLiveCalls '^--manager-team-data-products$' prrows )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN RIG CLIENTS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_RIG_CLIENTS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
