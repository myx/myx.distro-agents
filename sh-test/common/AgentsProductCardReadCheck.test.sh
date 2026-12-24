#!/usr/bin/env bash
## Behavioural check on the deep read of one product card, run rather than read, in a rig: `--product-card-read <product id>` finds the card’s page id in the cache of `--product-cards-refresh`, reads that page ONCE
## through DistroAgentsAtlassian.fn.sh (a stand-in earlier on PATH, `--confluence-page-read <page id> --format storage`), and prints the two tables a card holds. Held:
##   1. no cache: ends 1, says how to make one, and calls nothing
##   2. a card: one read call; a row `CARD:` and a row a repository (`CARD-REPOSITORY:`, repository, what it holds) and a row a question (`CARD-ASK:`, question, whom to ask), in page order;
##      header cells, other tables and other sections give no row; tags are cut and entities are read
##   3. a page whose elements are all on one line gives the same rows
##   4. a product that has no card, a missing id and a second argument end 1 and call nothing
##   5. a failing read ends 1 and prints no row; a page with neither table ends 1 and says it is no card
##   6. `--projects`: after the card rows, a row `CARD-PROJECT: <repository> <project id>` for each source project of the workspace whose last name segment is that repository, in repository order, and `-` for a repository no project has;
##      without `--projects` there is no such row; any other third word ends 1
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
rigTmp="$( rigTempDir AgentsProductCardReadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/data" "$rigTmp/bin"
rigCache="$rigTmp/ws/.local/agents/products-cards.tsv" rigCalls="$rigTmp/calls.txt"
## The stand-in read: it notes its arguments, answers from the file page-<id>.html, and ends 1 where the file read.rc holds 1.
cat > "$rigTmp/bin/DistroAgentsAtlassian.fn.sh" <<'RIG_STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$RIG_TMP/calls.txt"
[ "$( cat "$RIG_TMP/read.rc" 2> /dev/null || echo 0 )" = 0 ] || { echo "⛔ ERROR: read refused" >&2 ; exit 1 ; }
echo "SystemContext: init: stand-in" >&2
printf '# page %s: title=stand-in version=3 spaceId=1 format=storage\n' "$2"
cat "$RIG_TMP/page-$2.html"
RIG_STUB
chmod +x "$rigTmp/bin/DistroAgentsAtlassian.fn.sh"
rigTab=$'\t'
cat > "$rigTmp/page-4873060385.html" <<'RIG_PAGE'
<p><em>For: anyone who has to explain where a licence comes from.</em></p>
<h2>What it does</h2>
<ul>
<li><strong>Generates licences.</strong> A run asks for a batch.</li>
</ul>
<h2>Who it is for</h2>
<ul>
<li>The factory.</li>
</ul>
<h2>The parts</h2>
<table><tbody>
<tr><th>Part</th><th>What it is</th></tr>
<tr><td>NDLS service</td><td>The server itself</td></tr>
</tbody></table>
<h2>Who builds and maintains it</h2>
<p>Not established.</p>
<h2>State</h2>
<p>Active.</p>
<h2>Where it runs</h2>
<table><tbody>
<tr><th>Where</th><th>What runs there</th></tr>
<tr><td>DEV</td><td>ndls001</td></tr>
</tbody></table>
<h2>Repositories</h2>
<table><tbody>
<tr><th>Repository</th><th>What it holds</th></tr>
<tr><td>ndls-ae3-service</td><td>The service as AE3 packages, with its <em>migration</em> history &amp; notes</td></tr>
<tr><td>ndcl-ae3-library</td><td>The shared library</td></tr>
<tr><td>ndls-ght</td><td>The settings leaf: lists, profiles &lt;deliveries&gt;</td></tr>
</tbody></table>
<h2>Whom to ask</h2>
<table><tbody>
<tr><th>Question</th><th>Ask</th></tr>
<tr><td>A licence that will not activate</td><td>The owning keeper of that estate</td></tr>
<tr><td>The mechanism, in detail</td><td><em>NDLS: licences</em> and <em>How a licence reaches the cloud</em></td></tr>
</tbody></table>
<p>This card is the product view.</p>
RIG_PAGE
## The source projects of the rig workspace: two named like a repository of the card, one of them twice.
mkdir -p "$rigTmp/ws/source/myx/ndls-ae3-service" "$rigTmp/ws/source/myx/ndls-ght" "$rigTmp/ws/source/ndm/ndls-ght" "$rigTmp/ws/source/ndm/other"
printf 'Name: myx\n' > "$rigTmp/ws/source/myx/repository.inf"
printf 'Name: ndm\n' > "$rigTmp/ws/source/ndm/repository.inf"
for rigProject in myx/ndls-ae3-service myx/ndls-ght ndm/ndls-ght ndm/other ; do printf 'Name: %s\n' "$rigProject" > "$rigTmp/ws/source/$rigProject/project.inf" ; done
## The same page with every element on one line.
LC_ALL=C tr -d '\n' < "$rigTmp/page-4873060385.html" > "$rigTmp/page-5000000001.html"
printf '<h2>What it does</h2><p>Nothing in a table.</p>\n' > "$rigTmp/page-5000000002.html"
rigAs(){ ## words... -- one call as a clean child of the workspace: stdout in out, stderr in err
	( cd "$rigTmp/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigCount(){ [ -f "$rigCalls" ] && awk 'END { print NR ; }' "$rigCalls" || echo 0 ; }

echo "-- 1. no cache --"
rigAs bash "$rigTool" --product-card-read ndls
rigAssert "ends 1" "$rigRc" "1"
rigAssert "names the way to make a cache" "$( grep -c -- '--product-cards-refresh' "$rigTmp/err" )" "1"
rigAssert "calls nothing" "$( rigCount )" "0"

printf 'ndls\tNDLS\t4873060385\t2026-11-05T21:31:33.000Z\t/spaces/MAGIC/pages/4873060385/NDLS\n' > "$rigCache"
printf 'ndmp-agent\tNDMP Agent\t5000000001\t2026-12-03T10:00:00.000Z\t/x\n' >> "$rigCache"
printf 'ylana\tYlana\t5000000002\t2026-12-03T10:00:00.000Z\t/y\n' >> "$rigCache"
printf 'ndss\tNDSS\t5000000003\t2026-12-03T10:00:00.000Z\t/z\n' >> "$rigCache"

echo "-- 2. a card --"
rigAs bash "$rigTool" --product-card-read ndls
rigAssert "ends 0" "$rigRc" "0"
rigAssert "one read call, storage format" "$( cat "$rigCalls" )" "--confluence-page-read 4873060385 --format storage"
rigAssert "rows in page order, tags cut, entities read" "$( cat "$rigTmp/out" )" "CARD: ndls 4873060385 NDLS
CARD-REPOSITORY: ndls-ae3-service${rigTab}The service as AE3 packages, with its migration history & notes
CARD-REPOSITORY: ndcl-ae3-library${rigTab}The shared library
CARD-REPOSITORY: ndls-ght${rigTab}The settings leaf: lists, profiles <deliveries>
CARD-ASK: A licence that will not activate${rigTab}The owning keeper of that estate
CARD-ASK: The mechanism, in detail${rigTab}NDLS: licences and How a licence reaches the cloud"

echo "-- 3. one line page --"
: > "$rigCalls"
rigAs bash "$rigTool" --product-card-read ndmp-agent
rigAssert "ends 0" "$rigRc" "0"
rigAssert "the same five rows after the CARD row" "$( sed 1d "$rigTmp/out" | awk 'END { print NR ; }' )" "5"
rigAssert "first repository row" "$( sed -n 2p "$rigTmp/out" )" "CARD-REPOSITORY: ndls-ae3-service${rigTab}The service as AE3 packages, with its migration history & notes"
rigAssert "last ask row" "$( tail -n 1 "$rigTmp/out" )" "CARD-ASK: The mechanism, in detail${rigTab}NDLS: licences and How a licence reaches the cloud"

echo "-- 4. refused words --"
: > "$rigCalls"
rigAs bash "$rigTool" --product-card-read nothing
rigAssert "a product with no card ends 1" "$rigRc" "1"
rigAssert "and names it" "$( grep -c 'nothing' "$rigTmp/err" )" "1"
rigAs bash "$rigTool" --product-card-read
rigAssert "no id ends 1" "$rigRc" "1"
rigAs bash "$rigTool" --product-card-read ndls ylana
rigAssert "a second argument ends 1" "$rigRc" "1"
rigAssert "none of them called the read" "$( rigCount )" "0"

echo "-- 5. a failing read, and a page that is no card --"
echo 1 > "$rigTmp/read.rc"
rigAs bash "$rigTool" --product-card-read ndls
rigAssert "a failing read ends 1" "$rigRc" "1"
rigAssert "and prints no row" "$( awk 'END { print NR ; }' "$rigTmp/out" )" "0"
rm -f "$rigTmp/read.rc"
rigAs bash "$rigTool" --product-card-read ylana
rigAssert "a page with neither table ends 1" "$rigRc" "1"
rigAssert "says it is no card" "$( grep -c 'no card' "$rigTmp/err" )" "1"
rigAssert "and prints no row" "$( awk 'END { print NR ; }' "$rigTmp/out" )" "0"

echo "-- 6. the projects of the repositories --"
: > "$rigCalls"
rigAs bash "$rigTool" --product-card-read ndls --projects
rigAssert "ends 0" "$rigRc" "0"
rigAssert "the project rows follow the card rows, one a project, - for none" "$( grep '^CARD-PROJECT' "$rigTmp/out" )" "CARD-PROJECT: ndls-ae3-service myx/ndls-ae3-service
CARD-PROJECT: ndcl-ae3-library -
CARD-PROJECT: ndls-ght myx/ndls-ght
CARD-PROJECT: ndls-ght ndm/ndls-ght"
rigAssert "the card rows are the same, first and last" "$( sed -n 1p "$rigTmp/out" ; grep -c '^CARD-ASK' "$rigTmp/out" )" "CARD: ndls 4873060385 NDLS
2"
rigAssert "still one read call" "$( rigCount )" "1"
rigAs bash "$rigTool" --product-card-read ndls
rigAssert "without the word there is no project row" "$( grep -c '^CARD-PROJECT' "$rigTmp/out" )" "0"
rigAs bash "$rigTool" --product-card-read ndls --elsewhere
rigAssert "another third word ends 1" "$rigRc" "1"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
