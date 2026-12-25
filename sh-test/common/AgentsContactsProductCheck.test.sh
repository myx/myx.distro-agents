#!/usr/bin/env bash
## Behavioural check on the product record of the Contacts store, run rather than read, in a rig: `--collect-product` records or changes a product (`contacts/products/<id>.md`), `--find-product` and
## `--all-products` read it. A product is a keyword with a home: its id, its name and summary, its Confluence space keys, Jira project keys, links and documents (vault item names). It lists no project: a project
## says it belongs in its own `project.inf`. Held:
##   1. the human-owner records a product, and the record holds each field; one row a product reads back with `-` for a field that is empty
##   2. recording it again changes the fields that are given and keeps the others, and the log of the record says so
##   3. refused, with nothing written: a member’s session, a workspace that keeps no team data, an id that is no slug, a new product with no name, a value that does not fit its field, an unknown option
##   4. a product that is not recorded: rc 1 on --find-product; no product at all: --all-products says so and ends 0
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsProductCheck )" || exit 1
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
rigAgent=""
rigAs(){ ## mode, words... -- one call as a clean child of the workspace, as the member rigAgent where one is set: stdout in out, stderr in err
	local asMode="$1" ; shift
	( cd "$rigTmp/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" ${rigAgent:+MDAT_SPAWN_AGENT="$rigAgent"} HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigFile="$rigTmp/data/contacts/products"
rigNone(){ [ -d "$rigFile" ] && find "$rigFile" -type f | awk 'END { print NR ; }' || echo 0 ; }

echo "-- 4a. no product at all --"
rigAs team-rig bash "$rigTool" --all-products
rigAssert "--all-products says there is none and ends 0" "$rigRc $( grep -c -E 'no product' "$rigTmp/out" "$rigTmp/err" | awk -F: '{ hitCount += $2 ; } END { print ( hitCount > 0 ? "said" : "silent" ) ; }' )" "0 said"

echo "-- 1. the human-owner records a product --"
rigAs team-rig bash "$rigTool" --collect-product --id rmm2 --name "RMM2" --summary "The remote monitoring product" --confluence RMM2 --confluence RMMDOC --jira RMM --link https://example.org/rmm2 --doc page-source-1-rmm2-notes
rigAssert "the call ends 0 and the record is a file named by the id" "$rigRc $( [ -f "$rigFile/rmm2.md" ] && echo file )" "0 file"
rigAs team-rig bash "$rigTool" --find-product rmm2
rigAssert "--find-product reads one row back, each field" "$rigRc $( awk -F'\t' '{ print $1 "|" $2 "|" $3 "|" $4 "|" $5 "|" $6 "|" $7 "|" $8 ; }' "$rigTmp/out" )" "0 product|rmm2|RMM2|The_remote_monitoring_product|RMM2,RMMDOC|RMM|https://example.org/rmm2|page-source-1-rmm2-notes"
rigAs team-rig bash "$rigTool" --collect-product --id alpha --name "Alpha"
rigAs team-rig bash "$rigTool" --all-products
rigAssert "--all-products reads a row a product by id, and an empty field is -" "$( awk -F'\t' '{ print $2 ":" $5 ; }' "$rigTmp/out" | tr '\n' ' ' )" "alpha:- rmm2:RMM2,RMMDOC "

echo "-- 2. recording it again --"
rigAs team-rig bash "$rigTool" --collect-product --id rmm2 --summary "A changed summary"
rigAs team-rig bash "$rigTool" --find-product rmm2
rigAssert "the given field is changed and the others are kept" "$( awk -F'\t' '{ print $3 "|" $4 "|" $5 ; }' "$rigTmp/out" )" "RMM2|A_changed_summary|RMM2,RMMDOC"
rigAssert "the log of the record says it was changed" "$( grep -c -E '^- .* -- changed' "$rigFile/rmm2.md" )" "1"

echo "-- 3. refused, nothing written --"
rigBefore="$( rigNone )"
rigAgent=keeper-x rigAs team-rig bash "$rigTool" --collect-product --id beta --name "Beta"
rigAssert "a member’s session: refused, the owner’s alone" "$rigRc $( [ -f "$rigFile/beta.md" ] && echo written || echo none )" "1 none"
rigAgent=""
rigAs just-agents bash "$rigTool" --collect-product --id beta --name "Beta"
rigAssert "a workspace that keeps no team data: refused" "$rigRc $( [ -f "$rigFile/beta.md" ] && echo written || echo none )" "1 none"
for rigCase in "--id RMM2 --name X" "--id beta" "--id beta --name X --link javascript:alert" "--id beta --name X --jira lower" "--id beta --name X --confluence bad_key" "--id beta --name X --doc ../x" "--id beta --name X --frobnicate 1" ; do
	rigAs team-rig bash "$rigTool" --collect-product $rigCase
	rigAssert "refused: $rigCase" "$rigRc $( [ -f "$rigFile/beta.md" ] && echo written || echo none )" "1 none"
done
rigAssert "the records are as they were: two" "$( rigNone )" "$rigBefore"

echo "-- 4b. a product that is not recorded --"
rigAs team-rig bash "$rigTool" --find-product nothing
rigAssert "--find-product ends 1 and says so" "$rigRc $( grep -c -E 'no product' "$rigTmp/err" )" "1 1"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
