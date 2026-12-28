#!/usr/bin/env bash
## Behavioural check on the console’s read of the products of the team data with the tiers held for each, run rather than read, against a rig workspace built here: `--manager-product-list`.
## Held:
##   1. THE LIST: the row `store products <state> <count> <count of those with no record>`, a row `product <id> <name> <recorded|unrecorded> <projects or ->` for each product, by id, then a row `tier <product id> <contact id> <tier> <via>` for each
##      contact that holds at least tier-contact at that product, product by product and by contact id. The tiers are those of the one holds rule (`--contact-holders`): a contact stands at its own entry for the product, even where
##      lower than its team tier, else at its team tier. <via> is `product` where the entry of the product decides and `team` where the team tier does. A contact at tier-moot there holds none.
##   2. A STORE WITH NO PRODUCT gives the store row and no other; a store that is not there says so in its one row, rc 0.
##   3. REFUSED: an argument: one error line, rc 1, nothing on stdout.
##   4. ONLY A READ: no file of the team data is made, changed or removed. Offline; only the rig’s own tree is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTools="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigContacts="${rigHere%/sh-lib}/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTools" ] && [ -f "$rigContacts" ] || rigRefuse "the tools are not at the origin this workspace resolves: ${rigHere%/sh-lib}/sh-scripts"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerProductListCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data" rigBare="$rigTmp/bare" rigPlain="$rigTmp/plain"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/members/keeper-x" "$rigHome" "$rigData" "$rigBare" "$rigPlain"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
rigRc=0
rigEnv(){ ## words -- the call, as a clean child of the rig, its rc in rigRc, its output in out and err
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="${rigAt:-$rigData}" RIG_TMP="$rigTmp" \
		bash -c 'case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$?
}
rigRows(){ ## the output rows, a TAB written `|`, a line `/`
	LC_ALL=C grep -v '^SystemContext:' "$rigTmp/out" | LC_ALL=C tr '\t' '|' | LC_ALL=C tr '\n' '/'
}
rigCollect(){ ## the words of --collect-contact, or of --collect-product -- written by the owner of the records
	rigEnv bash "$rigContacts" "$@"
	[ "$rigRc" = 0 ] || rigRefuse "a record of the rig could not be written: $* : $( cat "$rigTmp/err" )"
}
rigCollect --collect-contact --id ada --name Ada --email ada@example.org --reached-by keeper-x --tier tier-admin
rigCollect --collect-contact --id ada --reached-by keeper-x --scope-tier alpha=tier-owner
rigCollect --collect-contact --id ada --reached-by keeper-x --scope-tier beta=tier-client
rigCollect --collect-contact --id boss --name Boss --email boss@example.org --reached-by keeper-x --tier tier-owner
rigCollect --collect-contact --id cy --name Cy --email cy@example.org --reached-by keeper-x --tier tier-client
rigCollect --collect-contact --id cy --reached-by keeper-x --scope-tier alpha=tier-moot
## a suspended contact stands at none, whatever its record holds
rigCollect --collect-contact --id sue --name Sue --email sue@example.org --reached-by keeper-x --tier tier-admin
rigCollect --collect-contact --id sue --reached-by keeper-x --scope-tier alpha=tier-owner
rigCollect --collect-contact --id sue --reached-by keeper-x --suspended yes
rigCollect --collect-product --id alpha --name Alpha
mkdir -p "$rigPlain/contacts/persons"
rigAt="$rigPlain" rigCollect --collect-contact --id dee --name Dee --email dee@example.org --reached-by keeper-x --tier tier-client
rigSums(){ ## -- every file of the rig as one sum
	( cd "$rigTmp" && find data plain -type f -exec cksum {} + | LC_ALL=C sort | cksum )
}
rigBefore="$( rigSums )"

echo "-- 1. the list --"
rigEnv bash "$rigTools" --manager-product-list
rigAssert "the store row, the products by id, then the tiers product by product: the entry of the product where there is one, else the team tier, a contact lowered to tier-moot left out" "$rigRc $( rigRows )" \
	"0 store|products|present|2|1/product|alpha|Alpha|recorded|-/product|beta|beta|unrecorded|-/tier|alpha|ada|tier-owner|product/tier|alpha|boss|tier-owner|team/tier|beta|ada|tier-client|product/tier|beta|boss|tier-owner|team/tier|beta|cy|tier-client|team/"

## The one pass over all the products gives, for each product, the rows `--contact-holders` gives for that product alone.
for rigWord in alpha beta ; do
	rigEnv bash "$rigContacts" --contact-holders tier-contact "$rigWord"
	rigWant="$( rigRows )"
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsHolders.decl.include" && MDSC_CMD=rig AgentsToolsContactsHoldersEach rig tier-contact alpha beta'
	rigGot="$( LC_ALL=C awk -F'\t' -v wantWord="$rigWord" '$2 == wantWord { print "HOLDER: " $3 "|" $4 "|" $5 ; }' "$rigTmp/out" | LC_ALL=C tr '\n' '/' )"
	rigAssert "the holders of all the products in one pass, for $rigWord: the rows of --contact-holders for it alone" "$rigGot" "$rigWant"
done

echo "-- 2. no product, and no store --"
rigAt="$rigPlain" rigEnv bash "$rigTools" --manager-product-list
rigAssert "a store whose contacts hold no entry of a product gives the store row alone" "$rigRc $( rigRows )" "0 store|products|present|0|0/"
rigAt="$rigBare" rigEnv bash "$rigTools" --manager-product-list
rigAssert "a store that is not there says so in its one row" "$rigRc $( rigRows )" "0 store|products|absent|0|0/"

echo "-- 3. refused --"
rigEnv bash "$rigTools" --manager-product-list extra
rigAssert "an argument: one error line, rc 1, nothing on stdout" "$rigRc $( LC_ALL=C grep -v -c '^SystemContext:' "$rigTmp/out" || : ) $( LC_ALL=C grep -c 'ERROR' "$rigTmp/err" || : )" "1 0 1"

## A record that cannot be read is an error, never nobody holding a tier.
chmod 000 "$rigData/contacts/persons/boss.md"
rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsHolders.decl.include" && MDSC_CMD=rig AgentsToolsContactsHoldersEach rig tier-contact alpha beta'
chmod 600 "$rigData/contacts/persons/boss.md"
rigAssert "the holders with a person record that cannot be read: an error, rc 1, nothing on stdout" "$rigRc $( LC_ALL=C grep -v -c '^SystemContext:' "$rigTmp/out" || : ) $( LC_ALL=C grep -c 'ERROR' "$rigTmp/err" || : )" "1 0 1"

echo "-- 4. only a read --"
rigAssert "no file of the team data was made, changed or removed" "$( rigSums )" "$rigBefore"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER PRODUCT LIST CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_PRODUCT_LIST: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
