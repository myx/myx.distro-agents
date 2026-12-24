#!/usr/bin/env bash
## Behavioural check on the two read-only operations of the console’s Contacts store for the team rig, run rather than read, against a rig workspace built here: `--manager-team-data-rig-clients [<client id>]` and
## `--manager-team-data-products [<product id>]`.
## Held: a store prints its row (`store <name> present <count> <revoked or other count>`), then a row for each rig client (`rigclient`, its id, its contact, its state, its fingerprint, its workspace label, the tier of its
## contact and the scope tiers, `-` for none) or for each product (`product`, its id, its name, its summary, its Confluence keys and its Jira keys, `-` for none), in the order of their ids; with an id the record prints whole;
## a store that is not there says so in its one row, rc 0; a revoked client reads `revoked`. Refused in one line, rc 1, nothing on stdout: an id that is none and one that no record has. Both only read: no file of the
## team data is made, changed or removed, the kept index of the rig clients not made among them. Offline; only the rig’s own tree is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ]|| rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh"|| exit 1
rigTmp="$( rigTempDir AgentsManagerTeamDataRigClientsCheck )"|| exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )"|| exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigSkills="$rigTmp/skills" ; rigStore="$rigTmp/store" ; rigBare="$rigTmp/store-bare"
mkdir -p "$rigWs/.local/.agents" "$rigHome" "$rigSkills/keeper-rig" "$rigStore/contacts/persons" "$rigStore/contacts/rig-clients" "$rigStore/contacts/products" "$rigBare"
printf -- '---\nname: keeper-rig\n---\n# keeper-rig\n' > "$rigSkills/keeper-rig/SKILL.md"
printf 'armed\n' > "$rigSkills/keeper-rig/keeper-rig.basic.md"
rigPerson(){ ## id, tier, scope tiers
	printf -- '---\ntype: contact\ncontact-id: %s\ndisplay-name: %s\ntier: %s\nscope-tiers: %s\n---\n# %s\n' "$1" "$1" "$2" "$3" "$1" > "$rigStore/contacts/persons/$1.md"
}
rigClient(){ ## client id, contact id, state, fingerprint, workspace label
	printf -- '---\ntype: rig-client\nclient-id: %s\ncontact-id: %s\nstate: %s\nfingerprint: %s\nworkspace: %s\n---\n# Rig client %s\n' "$1" "$2" "$3" "$4" "$5" "$1" > "$rigStore/contacts/rig-clients/$1.md"
}
rigProduct(){ ## id, name, summary, confluence, jira
	{ printf -- '---\ntype: product\nproduct-id: %s\nname: %s\n' "$1" "$2" ; [ -z "$3" ]|| printf 'summary: %s\n' "$3" ; [ -z "$4" ]|| printf 'confluence-space-key: %s\n' "$4" ; [ -z "$5" ]|| printf 'jira-project-key: %s\n' "$5" ; printf -- '---\n# Product: %s\n' "$1" ; } > "$rigStore/contacts/products/$1.md"
}
rigPerson boss tier-owner "-"
rigPerson ada tier-admin "rmm2=tier-client"
rigClient boss-laptop boss active "SHA256:bossprint" "Laptop"
rigClient ada-desk ada revoked "SHA256:adaprint" "Desk"
rigProduct meloscope "Meloscope" "The product" "MEL" "MELP"
rigProduct farm "Farm" "" "" ""
mkdir -p "$rigWs/source/myx/proj.one" "$rigWs/source/myx/proj.two" "$rigWs/source/myx/proj.three"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: \\\n\tmagic-team:product:meloscope \\\n\tmagic-team:product:ghost\n' > "$rigWs/source/myx/proj.one/project.inf"
printf 'Name: myx/proj.two\nDeclares: magic-team:product:meloscope\n' > "$rigWs/source/myx/proj.two/project.inf"
printf 'Name: myx/proj.three\nKeywords: nothing\n' > "$rigWs/source/myx/proj.three/project.inf"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigRun(){ ## data root, words... -- one dispatcher call from the rig workspace; rc in rigRc, stdout in out, stderr in err
	local runData="$1" ; shift
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$runData" \
		bash "$rigTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null|| rigRc=$?
}
rigOut(){ ## -- the last stdout, TAB written as a space, a line a `|`
	LC_ALL=C tr '\t\n' ' |' < "$rigTmp/out"
}
rigSums(){ ## -- every file of the team data as one sum, and a word where the kept index of the rig clients was made
	( cd "$rigTmp" && find store -type f -exec cksum {} + | LC_ALL=C sort | cksum ) ; [ ! -e "$rigWs/.local/agents/rig-clients.kept" ] || echo "the kept index was made"
}
rigBefore="$( rigSums )"

echo "-- 1. the rig clients --"
rigRun "$rigStore" --manager-team-data-rig-clients
rigAssert "the store row, then a row a client in the order of the ids, with the tier of its contact" "$rigRc $( rigOut )" "0 store rig-clients present 2 1|rigclient ada-desk ada revoked SHA256:adaprint Desk tier-admin rmm2=tier-client|rigclient boss-laptop boss active SHA256:bossprint Laptop tier-owner -|"
rigRun "$rigStore" --manager-team-data-rig-clients boss-laptop
rigAssert "with an id: the record whole" "$rigRc $( grep -c -x 'client-id: boss-laptop' "$rigTmp/out" ) $( grep -c -x 'fingerprint: SHA256:bossprint' "$rigTmp/out" )" "0 1 1"
rigRun "$rigBare" --manager-team-data-rig-clients
rigAssert "a store that is not there says so in its one row" "$rigRc $( rigOut )" "0 store rig-clients absent 0 0|"
rigRun "$rigStore" --manager-team-data-rig-clients 'Bad Id'
rigAssert "an id that is none: refused in one line, nothing on stdout" "$rigRc $( wc -c < "$rigTmp/out"| tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 0 1"
rigRun "$rigStore" --manager-team-data-rig-clients nobody-here
rigAssert "an id no record has: refused in one line, nothing on stdout" "$rigRc $( wc -c < "$rigTmp/out"| tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 0 1"

echo "-- 2. the products --"
rigRun "$rigStore" --manager-team-data-products
rigAssert "the store row (with those no record has), the count of projects in no product, then a row a product by id: the projects that name it, and unrecorded where only a project names it or a contact holds a tier for it, with the access of the contacts" "$rigRc $( rigOut )" "0 store products present 4 2|noproduct 1|product farm Farm - - - - recorded - -|product ghost ghost - - - myx/proj.one unrecorded - -|product meloscope Meloscope The product MEL MELP myx/proj.one,myx/proj.two recorded - -|product rmm2 rmm2 - - - - unrecorded ada=tier-client -|"
mkdir -p "$rigWs/.local/agents"
printf 'meloscope\tMeloscope\t111\t2026-12-01T10:00:00.000Z\t/wiki/m\nnew-card\tNew Card\t222\t2026-12-02T10:00:00.000Z\t/wiki/n\n' > "$rigWs/.local/agents/products-cards.tsv"
rigRun "$rigStore" --manager-team-data-products
rigAssert "a cache of product cards adds the product a card names, with the title of the card for its name and unrecorded, and the page id of the card in the last field of a product it names too" "$rigRc $( rigOut )" "0 store products present 5 3|noproduct 1|product farm Farm - - - - recorded - -|product ghost ghost - - - myx/proj.one unrecorded - -|product meloscope Meloscope The product MEL MELP myx/proj.one,myx/proj.two recorded - 111|product new-card New Card - - - - unrecorded - 222|product rmm2 rmm2 - - - - unrecorded ada=tier-client -|"
rm -f "$rigWs/.local/agents/products-cards.tsv"
rigRun "$rigStore" --manager-team-data-products meloscope
rigAssert "with an id: the record whole" "$rigRc $( grep -c -x 'name: Meloscope' "$rigTmp/out" ) $( grep -c -x 'jira-project-key: MELP' "$rigTmp/out" )" "0 1 1"
rigRun "$rigBare" --manager-team-data-products
rigAssert "a store that is not there says so in its one row" "$rigRc $( rigOut )" "0 store products absent 0 0|"
rigRun "$rigStore" --manager-team-data-products '../x'
rigAssert "an id that is none: refused" "$rigRc $( wc -c < "$rigTmp/out"| tr -d ' ' )" "1 0"
rigRun "$rigStore" --manager-team-data-products nothing
rigAssert "an id no record has: refused" "$rigRc $( wc -c < "$rigTmp/out"| tr -d ' ' )" "1 0"

echo "-- 3. only a read --"
rigAssert "no file of the team data was made, changed or removed, and the kept index of the rig clients was not made" "$( rigSums )" "$rigBefore"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
