#!/usr/bin/env bash
## Behavioural check on the page contract of a product card (`confluence-item.product-card`), run rather than read, in a rig. The contract is a table of sections in skillset/magic-team/magic-team/contracts. The validator
## (`--intern-doc-validate`) checks a page body in storage format against it, so a card can be checked before it is saved, and `--product-card-read` checks the page it reads and takes its data fields from the contract. Held:
##   1. a card with all eight sections validates: in any order, with a section the contract does not name, with `Stage` as the first column of `Where it runs`
##   2. each fault is a row `<file>:<line>: <rule>: <text>` and ends 1: a required section missing (contract-section), a heading twice (contract-duplicate), a table where the contract wants text and text where it wants a table
##      (contract-shape), other header cells (contract-columns), a body row with a missing or empty first cell (contract-row)
##   3. the text of a page is checked from stdin too, as `--from-stdin` takes it, so a page can be checked before it is saved
##   4. `--product-card-read` of a card that fails prints no row, says each fault on standard error and ends 1, and of a card that passes prints the rows the contract’s `field` column names
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigFn="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigFn" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsProductCardContractCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/data" "$rigTmp/bin"
rigTab=$'\t'
## Section texts, one a variable, so a page is the sections it names, in the order it names them.
rigSectionDoes='<h2>What it does</h2><ul><li>Generates things.</li></ul>'
rigSectionFor='<h2>Who it is for</h2><ul><li>The factory.</li></ul>'
rigSectionParts='<h2>The parts</h2><table><tbody><tr><th>Part</th><th>What it is</th></tr><tr><td>Service</td><td>The server</td></tr></tbody></table>'
rigSectionWho='<h2>Who builds and maintains it</h2><p>Not established.</p>'
rigSectionState='<h2>State</h2><p><strong>Active</strong>, and quiet in code.</p>'
rigSectionRuns='<h2>Where it runs</h2><table><tbody><tr><th>Stage</th><th>What runs there</th></tr><tr><td>DEV</td><td>ndls001</td></tr></tbody></table>'
rigSectionRepos='<h2>Repositories</h2><table><tbody><tr><th>Repository</th><th>What it holds</th></tr><tr><td>ndls-ae3-service</td><td>The service &amp; its notes</td></tr><tr><td>ndls-ght</td><td>The settings leaf</td></tr></tbody></table>'
rigSectionAsk='<h2>Whom to ask</h2><table><tbody><tr><th>Question</th><th>Ask</th></tr><tr><td>A licence that will not activate</td><td>The owning keeper</td></tr></tbody></table>'
rigPage(){ ## file name, section variables... -- a page of those sections, one element a line where the page has newlines
	local pageFile="$1" pageSection
	shift
	{ printf '<p><em>For: anyone who has to explain it.</em></p>\n' ; for pageSection in "$@" ; do eval "printf '%s\\n' \"\$rigSection$pageSection\"" ; done ; } > "$rigTmp/$pageFile"
}
rigPage good.html Does For Parts Who State Runs Repos Ask
rigPage shuffled.html Ask Repos State Does Runs Who Parts For
{ cat "$rigTmp/good.html" ; printf '<h2>What one working stage shows</h2><p>Something extra.</p>\n' ; } > "$rigTmp/extra.html"
rigPage nomaster.html Does For Parts Who State Runs Repos
rigPage twice.html Does For Parts Who State State Runs Repos Ask
rigPage plain.html Does For Parts Who State Runs Ask
{ cat "$rigTmp/plain.html" ; printf '<h2>Repositories</h2><p>Several, see the wiki.</p>\n' ; } > "$rigTmp/notable.html"
rigPage tabletext.html Does For Parts Who Runs Repos Ask
{ cat "$rigTmp/tabletext.html" ; printf '<h2>State</h2><table><tbody><tr><th>When</th><th>What</th></tr><tr><td>Now</td><td>Active</td></tr></tbody></table>\n' ; } > "$rigTmp/tabletext2.html"
sed 's#<th>Repository</th><th>What it holds</th>#<th>Repo</th><th>Holds</th>#' "$rigTmp/good.html" > "$rigTmp/cols.html"
sed 's#<tr><td>ndls-ght</td><td>The settings leaf</td></tr>#<tr><td></td><td>The settings leaf</td></tr>#' "$rigTmp/good.html" > "$rigTmp/emptyfirst.html"
sed 's#<tr><td>ndls-ght</td><td>The settings leaf</td></tr>#<tr><td>ndls-ght</td></tr>#' "$rigTmp/good.html" > "$rigTmp/shortrow.html"
LC_ALL=C tr -d '\n' < "$rigTmp/good.html" > "$rigTmp/oneline.html"
rigRun(){ ## file -- the validator on it, as a clean child: rows in said.out, rc in rigRc
	( cd "$rigTmp/ws" && env -i HOME="$rigTmp/home" USER=rigacct PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigFn" --intern-doc-validate confluence-item.product-card "$1" ) > "$rigTmp/said.out" 2> "$rigTmp/said.err" < /dev/null
	rigRc=$?
}
rigRows(){ ## rule -- how many rows carry that rule
	grep -c -- ": $1: " "$rigTmp/said.out" || :
}

echo "-- 1. a card that meets the contract --"
for rigGood in good shuffled extra oneline ; do
	rigRun "$rigTmp/$rigGood.html"
	rigAssert "$rigGood: validates, no row" "$rigRc $( awk 'END { print NR ; }' "$rigTmp/said.out" )" "0 0"
done

echo "-- 2. each fault is a row and ends 1 --"
rigRun "$rigTmp/nomaster.html"
rigAssert "a required section missing: contract-section, naming it" "$rigRc $( rigRows contract-section ) $( grep -c 'Whom to ask' "$rigTmp/said.out" )" "1 1 1"
rigRun "$rigTmp/twice.html"
rigAssert "a heading twice: contract-duplicate, naming it" "$rigRc $( rigRows contract-duplicate ) $( grep -c 'State' "$rigTmp/said.out" )" "1 1 1"
rigRun "$rigTmp/notable.html"
rigAssert "a section that must be a table and is text: contract-shape" "$rigRc $( rigRows contract-shape ) $( grep -c 'Repositories' "$rigTmp/said.out" )" "1 1 1"
rigRun "$rigTmp/tabletext2.html"
rigAssert "a text section that holds a table: contract-shape" "$rigRc $( rigRows contract-shape ) $( grep -c 'State' "$rigTmp/said.out" )" "1 1 1"
rigRun "$rigTmp/cols.html"
rigAssert "other header cells: contract-columns" "$rigRc $( rigRows contract-columns ) $( grep -c 'Repositories' "$rigTmp/said.out" )" "1 1 1"
rigRun "$rigTmp/emptyfirst.html"
rigAssert "an empty first cell in a table read as data: contract-row" "$rigRc $( rigRows contract-row )" "1 1"
rigRun "$rigTmp/shortrow.html"
rigAssert "a row with fewer cells than the header: contract-row" "$rigRc $( rigRows contract-row )" "1 1"
rigRun "$rigTmp/nomaster.html"
rigAssert "a row is <file>:<line>: <rule>: <text>" "$( head -n 1 "$rigTmp/said.out" | grep -c -E "^$rigTmp/nomaster.html:[0-9]+: contract-section: " )" "1"

echo "-- 3. from stdin --"
( cd "$rigTmp/ws" && env -i HOME="$rigTmp/home" USER=rigacct PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	bash "$rigFn" --intern-doc-validate confluence-item.product-card --from-stdin < "$rigTmp/nomaster.html" ) > "$rigTmp/said.out" 2> "$rigTmp/said.err"
rigRc=$?
rigAssert "text on stdin is checked as a file is" "$rigRc $( rigRows contract-section )" "1 1"

echo "-- 4. the read checks the page, and takes its fields from the contract --"
cat > "$rigTmp/bin/DistroAgentsAtlassian.fn.sh" <<'RIG_STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$RIG_TMP/calls.txt"
echo "SystemContext: init: stand-in" >&2
printf '# page %s: title=stand-in version=3 spaceId=1 format=storage\n' "$2"
cat "$RIG_TMP/page-$2.html"
RIG_STUB
chmod +x "$rigTmp/bin/DistroAgentsAtlassian.fn.sh"
cp "$rigTmp/good.html" "$rigTmp/page-1001.html"
cp "$rigTmp/nomaster.html" "$rigTmp/page-1002.html"
printf 'ndls\tNDLS\t1001\t2026-12-01T10:00:00.000Z\t/a\nbroken\tBroken\t1002\t2026-12-01T10:00:00.000Z\t/b\n' > "$rigTmp/ws/.local/agents/products-cards.tsv"
rigRead(){ ## product id
	( cd "$rigTmp/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" RIG_TMP="$rigTmp" bash "$rigTool" --product-card-read "$1" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigRead ndls
rigAssert "a card that passes prints the rows of its field tables" "$rigRc $( tail -n +2 "$rigTmp/out" | LC_ALL=C tr '\t\n' ' |' )" "0 CARD-REPOSITORY: ndls-ae3-service The service & its notes|CARD-REPOSITORY: ndls-ght The settings leaf|CARD-ASK: A licence that will not activate The owning keeper|"
rigRead broken
rigAssert "a card that fails prints no row, names the fault on standard error and ends 1" "$rigRc $( awk 'END { print NR ; }' "$rigTmp/out" ) $( grep -c 'contract-section' "$rigTmp/err" )" "1 0 1"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
