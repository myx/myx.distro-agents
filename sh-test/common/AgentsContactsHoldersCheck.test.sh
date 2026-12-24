#!/usr/bin/env bash
## Behavioural check on `--contact-holders <tier> [--item <file>] [<scope word>...]`, run rather than read, in a rig: it prints every contact whose tier for the team, or for any of the scope words, is at least the tier,
## a row each: `HOLDER: <contact id> <its tier there> <team or the scope word>`. A scope word is a project id, a product id, a service or a namespace. Any number of contacts may hold a tier at any scope. With `--item` the words
## of the board item (its projects, and the products those declare) are added. Held:
##   1. the team holders: only the contacts whose own tier is high enough
##   2. a product: its scope holders and the team holders; a contact whose scope entry is lower than the tier is left out
##   3. a project: the holders of the project id; an item: the holders of its projects and of the products they declare
##   4. a scope no contact names has the team holders alone; a higher tier narrows the set
##   5. refused with nothing on stdout: a tier that is none or tier-moot, a word that is no scope word, a missing item
##   6. only a read: no file of the team data is made, changed or removed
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
rigTmp="$( rigTempDir AgentsContactsHoldersCheck )" || exit 1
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
rigPerson boss tier-owner "-"
rigPerson ada tier-client "farm=tier-admin"
rigPerson bob tier-contact "myx/proj.one=tier-admin,farm=tier-client"
rigPerson cy tier-admin "-"
rigPerson dee tier-moot "-"
rigPerson eve tier-client "farm=tier-contact"
printf '%s\n' '---' 'type: task' 'mdsc-select-projects: myx/proj.one' '---' '# A matter' > "$rigTmp/item-one.md"
rigAs(){ ## words... -- one call as a clean child of the workspace: stdout in out, stderr in err
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigOut(){ LC_ALL=C tr '\t\n' ' |' < "$rigTmp/out" ; }
rigSums(){ ( cd "$rigTmp" && find data -type f -exec cksum {} + | LC_ALL=C sort | cksum ) ; }
rigBefore="$( rigSums )"

echo "-- 1. the team --"
rigAs bash "$rigTool" --contact-holders tier-admin
rigAssert "only the contacts whose own tier is admin or owner" "$rigRc $( rigOut )" "0 HOLDER: boss tier-owner team|HOLDER: cy tier-admin team|"

echo "-- 2. a product --"
rigAs bash "$rigTool" --contact-holders tier-admin farm
rigAssert "its scope admin and the team holders; a lower scope entry is left out" "$rigRc $( rigOut )" "0 HOLDER: ada tier-admin farm|HOLDER: boss tier-owner team|HOLDER: cy tier-admin team|"
rigAs bash "$rigTool" --contact-holders tier-client farm
rigAssert "at tier-client: a client at scope counts, and a contact whose own entry for the scope is lower does not hold there, whatever its team tier" "$rigRc $( rigOut )" "0 HOLDER: ada tier-admin farm|HOLDER: bob tier-client farm|HOLDER: boss tier-owner team|HOLDER: cy tier-admin team|"

echo "-- 2b. the one rule: the entry of the scope decides, and the team tier is the default --"
## Two more contacts for this part only: a team owner with a lower entry for one scope, and a member of an organisation with no tier of its own, who stands at tier-contact as the tier reader says.
rigPerson gus tier-owner "farm=tier-contact"
printf -- '---\ntype: contact\ncontact-id: fay\ndisplay-name: fay\norganisation: acme\n---\n# fay\n' > "$rigData/contacts/persons/fay.md"
rigAs bash "$rigTool" --contact-holders tier-owner farm
rigAssert "a team owner whose entry for the scope is lower is no owner of that scope" "$rigRc $( rigOut )" "0 HOLDER: boss tier-owner team|"
rigAs bash "$rigTool" --contact-holders tier-owner
rigAssert "and is an owner of the team" "$rigRc $( rigOut )" "0 HOLDER: boss tier-owner team|HOLDER: gus tier-owner team|"
rigAs bash "$rigTool" --contact-holders tier-owner other-scope
rigAssert "a scope that has no entry takes the team tier" "$rigRc $( rigOut )" "0 HOLDER: boss tier-owner team|HOLDER: gus tier-owner team|"
rigAs bash "$rigTool" --contact-holders tier-contact
rigAssert "a member of an organisation with no tier of its own holds tier-contact" "$rigRc $( grep -c '^HOLDER: fay	tier-contact	team' "$rigTmp/out" )" "0 1"
rigAs bash "$rigTool" --contact-holders tier-client
rigAssert "and no more" "$rigRc $( grep -c '^HOLDER: fay' "$rigTmp/out" )" "0 0"
rm -f "$rigData/contacts/persons/gus.md" "$rigData/contacts/persons/fay.md"

echo "-- 3. a project and an item --"
rigAs bash "$rigTool" --contact-holders tier-admin myx/proj.one
rigAssert "the admin of the project id, with the team holders" "$rigRc $( rigOut )" "0 HOLDER: bob tier-admin myx/proj.one|HOLDER: boss tier-owner team|HOLDER: cy tier-admin team|"
rigAs bash "$rigTool" --contact-holders tier-admin --item "$rigTmp/item-one.md"
rigAssert "an item: the holders of its project and of the product that project declares" "$rigRc $( rigOut )" "0 HOLDER: ada tier-admin farm|HOLDER: bob tier-admin myx/proj.one|HOLDER: boss tier-owner team|HOLDER: cy tier-admin team|"

echo "-- 4. an unnamed scope, a higher tier --"
rigAs bash "$rigTool" --contact-holders tier-admin nowhere-service
rigAssert "a scope no contact names has the team holders" "$rigRc $( rigOut )" "0 HOLDER: boss tier-owner team|HOLDER: cy tier-admin team|"
rigAs bash "$rigTool" --contact-holders tier-owner farm myx/proj.one
rigAssert "tier-owner narrows it to the owners" "$rigRc $( rigOut )" "0 HOLDER: boss tier-owner team|"

echo "-- 5. refused --"
rigAs bash "$rigTool" --contact-holders tier-moot
rigAssert "tier-moot holds nothing" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 0 1"
rigAs bash "$rigTool" --contact-holders admin
rigAssert "a word that is no tier" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 0 1"
rigAs bash "$rigTool" --contact-holders tier-admin 'a b;c'
rigAssert "a word that is no scope word" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 0 1"
rigAs bash "$rigTool" --contact-holders tier-admin --item "$rigTmp/missing.md"
rigAssert "an item that is not there" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 0 1"

echo "-- 6. only a read --"
rigAssert "no file of the team data was made, changed or removed" "$( rigSums )" "$rigBefore"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
