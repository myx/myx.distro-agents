#!/usr/bin/env bash
## Behavioural check on the product cards source of the Products page, run rather than read, in a rig: the setting MDAT_PRODUCT_CARDS_CQL names a Confluence search, `--product-cards-refresh` runs it ONCE through
## DistroAgentsAtlassian.fn.sh (a stand-in earlier on PATH) and keeps the pages as a cache file, `--product-cards` reads the cache and touches no network. A product id is made from the page title. Held:
##   1. no setting: refresh refuses, names the setting, writes nothing, and calls no search
##   2. a setting: one search call with the CQL, one row a page (id, title, page id, modified, url) sorted by id; rows that are no page, and a second page of one id, are left out
##   3. the id of a title: lowercase, a run of other characters is one hyphen, no hyphen at either end
##   4. `--product-cards` prints the cache and calls no search; with no cache it ends 1 and says how to make one
##   5. a failing search ends 1, keeps the cache that was there, and leaves no half-written file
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
rigTmp="$( rigTempDir AgentsProductCardsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/data" "$rigTmp/bin"
rigEnvFile="$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigEnvFile"
rigCache="$rigTmp/ws/.local/agents/products-cards.tsv" rigCalls="$rigTmp/calls.txt"
## The stand-in search: it notes its arguments, answers from the file answer.tsv, and ends 1 where the file answer.rc holds 1.
cat > "$rigTmp/bin/DistroAgentsAtlassian.fn.sh" <<'RIG_STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$RIG_TMP/calls.txt"
[ "$( cat "$RIG_TMP/answer.rc" 2> /dev/null || echo 0 )" = 0 ] || { echo "⛔ ERROR: search refused" >&2 ; exit 1 ; }
cat "$RIG_TMP/answer.tsv"
echo "# confluence-page-search: more: unknown" >&2
RIG_STUB
chmod +x "$rigTmp/bin/DistroAgentsAtlassian.fn.sh"
rigTab=$'\t'
{ printf 'CONTENT_ID\tTYPE\tTITLE\tLAST_MODIFIED\tURL\n'
  printf '4872994862\tpage\tNDFA\t2026-12-01T10:00:00.000Z\t/wiki/spaces/MAGIC/pages/4872994862/NDFA\n'
  printf '4871782417\tpage\tNDSS\t2026-12-02T10:00:00.000Z\t/wiki/spaces/MAGIC/pages/4871782417/NDSS\n'
  printf '5000000001\tpage\tNDMP Agent\t2026-12-03T10:00:00.000Z\t/wiki/spaces/MAGIC/pages/5000000001/NDMP+Agent\n'
  printf '5000000002\tpage\tSearch proxy (v2) -\t2026-12-04T10:00:00.000Z\t/wiki/spaces/MAGIC/pages/5000000002/Search\n'
  printf '5000000003\tattachment\tNDFA diagram\t2026-12-05T10:00:00.000Z\t/wiki/download/x\n'
  printf '5000000004\tpage\tndfa\t2026-12-06T10:00:00.000Z\t/wiki/spaces/MAGIC/pages/5000000004/ndfa\n'
} > "$rigTmp/answer.tsv"
rigAs(){ ## words... -- one call as a clean child of the workspace: stdout in out, stderr in err
	( cd "$rigTmp/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigCount(){ [ -f "$rigCalls" ] && awk 'END { print NR ; }' "$rigCalls" || echo 0 ; }

echo "-- 1. no setting --"
rigAs bash "$rigTool" --product-cards-refresh
rigAssert "refresh ends 1" "$rigRc" "1"
rigAssert "it names the setting" "$( grep -c -F MDAT_PRODUCT_CARDS_CQL "$rigTmp/err" )" "1"
rigAssert "no cache is written and no search is called" "$( [ -e "$rigCache" ] && echo cache || echo none ) $( rigCount )" "none 0"

echo "-- 2. a setting: one search, one row a page --"
printf 'MDAT_PRODUCT_CARDS_CQL=type = page and space = "MAGIC" and text ~ "Whom to ask"\n' >> "$rigEnvFile"
rigAs bash "$rigTool" --product-cards-refresh
rigAssert "refresh ends 0" "$rigRc" "0"
rigAssert "one search call" "$( rigCount )" "1"
rigAssert "the search got the CQL and a limit" "$( grep -c -F -- '--confluence-page-search type = page and space = "MAGIC" and text ~ "Whom to ask" --limit ' "$rigCalls" )" "1"
rigAssert "the cache holds one row a page, by id, with no duplicate id and no attachment" "$( cut -f1 "$rigCache" | tr '\n' ' ' )" "ndfa ndmp-agent ndss search-proxy-v2 "
rigAssert "a row is id, title, page id, modified, url" "$( grep '^ndss' "$rigCache" )" "ndss${rigTab}NDSS${rigTab}4871782417${rigTab}2026-12-02T10:00:00.000Z${rigTab}/wiki/spaces/MAGIC/pages/4871782417/NDSS"
rigAssert "the first page of an id is kept" "$( grep '^ndfa' "$rigCache" | cut -f3 )" "4872994862"

echo "-- 3. the id of a title --"
rigAssert "a title with a space" "$( grep '^ndmp-agent' "$rigCache" | cut -f2 )" "NDMP Agent"
rigAssert "brackets and a trailing dash leave one hyphen inside and none at the ends" "$( grep -c '^search-proxy-v2	' "$rigCache" )" "1"

echo "-- 4. reading the cache calls no search --"
rigAs bash "$rigTool" --product-cards
rigAssert "the cache is printed" "$rigRc $( awk 'END { print NR ; }' "$rigTmp/out" )" "0 4"
rigAssert "no second search call" "$( rigCount )" "1"
mv "$rigCache" "$rigCache.held"
rigAs bash "$rigTool" --product-cards
rigAssert "with no cache it ends 1 and names the refresh" "$rigRc $( grep -c -F -- '--product-cards-refresh' "$rigTmp/err" )" "1 1"
mv "$rigCache.held" "$rigCache"

echo "-- 5. a failing search --"
printf '1\n' > "$rigTmp/answer.rc"
rigAs bash "$rigTool" --product-cards-refresh
rigAssert "refresh ends 1" "$rigRc" "1"
rigAssert "the cache stays as it was" "$( cut -f1 "$rigCache" | tr '\n' ' ' )" "ndfa ndmp-agent ndss search-proxy-v2 "
rigAssert "no half-written file is left" "$( find "$rigTmp/ws/.local/agents" -maxdepth 1 -name 'products-cards*' | awk 'END { print NR ; }' )" "1"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
