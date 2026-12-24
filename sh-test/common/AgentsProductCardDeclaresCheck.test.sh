#!/usr/bin/env bash
## Behavioural check on the `Declares:` lines that the product cards propose, run rather than read, in a rig: `--product-card-declares` reads each card of the cache once (`--product-card-read <id> --projects`, through a stand-in
## DistroAgentsAtlassian.fn.sh), and for each source project that a card lists by repository and that does not declare that card’s product prints a row `PROPOSAL-DECLARE: <project> <product id> <repository>`. It writes nothing:
## the line belongs in a `project.inf`, which is a source edit for the owner. Held:
##   1. no cache: ends 1, says how to make one, and calls nothing
##   2. the rows come in cache order, then repository order, then project order; a project that already declares the product has no row; a repository no project has gives none; one read a card
##   3. a project that declares another product still gets a row for the card’s product; a project listed by two cards gets a row for each
##   4. the last row is `PRODUCT-CARD-DECLARES: <count> proposed, <count> cards failed`; a card whose read fails is named on stderr, the others still give their rows, and the call ends 1
##   5. an argument ends 1 and calls nothing; no file of the rig’s source tree is changed
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsProductCardDeclaresCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/data/contacts/persons" "$rigTmp/bin"
rigCache="$rigTmp/ws/.local/agents/products-cards.tsv" rigCalls="$rigTmp/calls.txt"
## The stand-in read: it notes its arguments and answers from the file page-<id>.html, so a page with no file is a failing read.
cat > "$rigTmp/bin/DistroAgentsAtlassian.fn.sh" <<'RIG_STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$RIG_TMP/calls.txt"
printf '# page %s: title=stand-in version=3 spaceId=1 format=storage\n' "$2"
cat "$RIG_TMP/page-$2.html"
RIG_STUB
chmod +x "$rigTmp/bin/DistroAgentsAtlassian.fn.sh"
rigPage(){ ## page id, repositories...
	local pageId="$1" repo
	shift
	{ printf '<h2>What it does</h2><p>It does things.</p><h2>Who it is for</h2><p>People.</p><h2>The parts</h2><table><tbody><tr><th>Part</th><th>What it is</th></tr><tr><td>One</td><td>Thing</td></tr></tbody></table>\n'
	  printf '<h2>Who builds and maintains it</h2><p>Not established.</p><h2>State</h2><p>Active.</p><h2>Where it runs</h2><table><tbody><tr><th>Stage</th><th>What runs there</th></tr><tr><td>DEV</td><td>host</td></tr></tbody></table>\n'
	  printf '<h2>Whom to ask</h2><table><tbody><tr><th>Question</th><th>Ask</th></tr><tr><td>A question</td><td>An answer</td></tr></tbody></table>\n'
	  printf '<h2>Repositories</h2><table><tbody><tr><th>Repository</th><th>What it holds</th></tr>\n'
	  for repo in "$@" ; do printf '<tr><td>%s</td><td>Something</td></tr>\n' "$repo" ; done
	  printf '</tbody></table>\n'
	} > "$rigTmp/page-$pageId.html"
}
rigPage 4000000001 ndls-ght ndfa-core
rigPage 4000000002 ndls-ae3-service ndcl-ae3-library ndls-ght
## The source projects: three named like a repository of a card, one of them declares the product of the card, one another product.
mkdir -p "$rigTmp/ws/source/myx/ndls-ae3-service" "$rigTmp/ws/source/myx/ndls-ght" "$rigTmp/ws/source/ndm/ndls-ght" "$rigTmp/ws/source/ndm/other"
printf 'Name: myx\n' > "$rigTmp/ws/source/myx/repository.inf"
printf 'Name: ndm\n' > "$rigTmp/ws/source/ndm/repository.inf"
printf 'Name: myx/ndls-ae3-service\n' > "$rigTmp/ws/source/myx/ndls-ae3-service/project.inf"
printf 'Name: myx/ndls-ght\nDeclares: magic-team:product:ndls\n' > "$rigTmp/ws/source/myx/ndls-ght/project.inf"
printf 'Name: ndm/ndls-ght\nDeclares: magic-team:product:other\n' > "$rigTmp/ws/source/ndm/ndls-ght/project.inf"
printf 'Name: ndm/other\n' > "$rigTmp/ws/source/ndm/other/project.inf"
rigSourceSum(){ find "$rigTmp/ws/source" -type f -exec cksum {} + | LC_ALL=C sort | cksum ; }
rigBefore="$( rigSourceSum )"
rigAs(){ ## words... -- one call as a clean child of the workspace: stdout in out, stderr in err
	( cd "$rigTmp/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigCount(){ [ -f "$rigCalls" ] && awk 'END { print NR ; }' "$rigCalls" || echo 0 ; }

echo "-- 1. no cache --"
rigAs bash "$rigTool" --product-card-declares
rigAssert "ends 1" "$rigRc" "1"
rigAssert "names the way to make a cache" "$( grep -c -- '--product-cards-refresh' "$rigTmp/err" )" "1"
rigAssert "calls nothing" "$( rigCount )" "0"

printf 'ndfa\tNDFA\t4000000001\t2026-12-01T10:00:00.000Z\t/a\n' > "$rigCache"
printf 'ndls\tNDLS\t4000000002\t2026-12-02T10:00:00.000Z\t/b\n' >> "$rigCache"

echo "-- 2. and 3. the rows --"
rigAs bash "$rigTool" --product-card-declares
rigAssert "ends 0" "$rigRc" "0"
rigAssert "one read a card" "$( cat "$rigCalls" )" "--confluence-page-read 4000000001 --format storage
--confluence-page-read 4000000002 --format storage"
rigAssert "rows by card, repository and project" "$( cat "$rigTmp/out" )" "PROPOSAL-DECLARE: myx/ndls-ght ndfa ndls-ght
PROPOSAL-DECLARE: ndm/ndls-ght ndfa ndls-ght
PROPOSAL-DECLARE: myx/ndls-ae3-service ndls ndls-ae3-service
PROPOSAL-DECLARE: ndm/ndls-ght ndls ndls-ght
PRODUCT-CARD-DECLARES: 4 proposed, 0 cards failed"

echo "-- 4. a card that fails --"
printf 'ylana\tYlana\t4000000003\t2026-12-03T10:00:00.000Z\t/c\n' >> "$rigCache"
: > "$rigCalls"
rigAs bash "$rigTool" --product-card-declares
rigAssert "ends 1" "$rigRc" "1"
rigAssert "the other cards still give their rows, and the summary counts the failure" "$( tail -n 1 "$rigTmp/out" ) / $( grep -c '^PROPOSAL-DECLARE' "$rigTmp/out" )" "PRODUCT-CARD-DECLARES: 4 proposed, 1 cards failed / 4"
rigAssert "the failing card is named on stderr" "$( grep -c 'ylana' "$rigTmp/err" )" "1"
rigAssert "three reads" "$( rigCount )" "3"

echo "-- 5. an argument, and the source tree --"
: > "$rigCalls"
rigAs bash "$rigTool" --product-card-declares ndls
rigAssert "an argument ends 1" "$rigRc" "1"
rigAssert "and calls nothing" "$( rigCount )" "0"
rigAssert "no file of the source tree changed" "$( rigSourceSum )" "$rigBefore"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
