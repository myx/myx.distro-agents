#!/usr/bin/env bash
## Behavioural check on `--confluence-page-render`, `--confluence-page-update --if-version` and `--google-doc-replace`, every page read and HTTP call faked so no socket is opened and no page is written: the render's determinism (the source's own first block leads it, the page carries exactly one `Source:` line, two renders of one source are byte-identical) and its one-line change (one changed source line changes exactly one rendered line); the hand-edit report (a page carrying one extra line is reported and exits 1, a page differing only by the attributes a save adds is clean, a render block the live page lacks is still refused and named); a heading that is not in the source, and a source that does not resolve, fail loudly and print no body; `--if-version` (a page that moved is a CONFLICT with nothing sent, one that did not is written against the version read); `--google-doc-replace` (the body replaced in one batch that deletes then inserts, against the revision read, an empty body refused); both operation names on their own roster with `--if-version` named; an evidence mark with a detail and a parenthetical naming a resolver list render italic, a numbered run renders as an ordered list whose numerals are not item text, a list item's text and a table cell's (header cells included) render inside a `<p>` as a live body holds them, and a live body of several blocks on one line with a dash and a quotation mark as saved entities is clean against its own render.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
for rigRender in "$rigPkg"/sh-lib/*/AgentsTools.ConfluencePageRender.include ; do break ; done
for rigEngine in "$rigPkg"/sh-lib/*/AgentsConfluencePageRender.py ; do break ; done
for rigRequest in "$rigPkg"/sh-lib/*/AgentsTools.AtlassianRequest.include ; do break ; done
for rigUpdate in "$rigPkg"/sh-lib/*/AgentsTools.InternOpAtlassianConfluencePageUpdate.include ; do break ; done
for rigGoogle in "$rigPkg"/sh-lib/*/AgentsGoogleApiCall.py ; do break ; done
for rigHelpAtlassian in "$rigPkg"/sh-lib/*/Help.DistroAgentsAtlassian.help.md ; do break ; done
for rigHelpGoogle in "$rigPkg"/sh-lib/*/Help.DistroAgentsGoogle.help.md ; do break ; done
for rigFront in "$rigPkg"/sh-lib/*/AgentsContext.FrontTable.include ; do break ; done
for rigNeed in "$rigRender" "$rigEngine" "$rigRequest" "$rigUpdate" "$rigGoogle" "$rigHelpAtlassian" "$rigHelpGoogle" "$rigFront" ; do
	[ -f "$rigNeed" ] || { echo "⛔ ERROR: no $rigNeed" >&2 ; exit 1 ; }
done
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsConfluencePageRenderCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/.local/temp" || exit 1
MDSC_CMD='DistroAgentsAtlassian'

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

## The source under test: the shape a real page's source has, one construct per line of the kind the render turns into a block; its first block is the page's own `Source:` line, which the render must carry once and compose no second, and the section is deliberately shorter than the whole document so a render that ignores `#<heading>` fails.
rigSource="$rigTmp/source.md"
cat > "$rigSource" <<'EOF'
---
type: planning
---
# The document

This paragraph is outside the section, and belongs to no render of it.

## The section that is rendered

Source: rmm2/docs/plan.md

- the first bullet
- the second bullet

A paragraph naming [[RMM2 — the plan]] and a code word `page-render`.

An evidence mark [M: `a.json` and `b.json`] and a resolver mark (dev G12), beside a parenthetical that names no resolver list (living draft).

- 1. **The first area.** Its text.
- 2. **The second area.** Its text.

| What | Why |
| --- | --- |
| a row | because |
EOF

## One render: rc in rigRc, body in rigOut, diagnostics in rigErr.
rigRenderRun(){ ## spec...
	rigRc=0 rigOut="" rigErr=""
	rigErr="$( (
		set -- "$@" ;
		. "$rigRender" ;
		AgentsToolsAtlassianConfluencePageRender --member magic-developer "$@"
	) 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigOut="$( cat "$rigTmp/out" )"
}

## The green direction first. One source, rendered twice, is one body.
rigRenderRun --source "$rigSource#The section that is rendered"
rigAssert "a render of a named section answers 0" "$rigRc" "0"
rigAssert "the render's first line is the source's own first block" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n '1p' )" "<p>Source: rmm2/docs/plan.md</p>"
rigAssert "the render composes no Source line of its own, so the page holds exactly one" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c 'Source:' || : )" "1"
rigAssert "the render names no reviewer, so a page it writes is unconfirmed" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n '2p' )" "<p>AI-generated — not yet reviewed</p>"
rigAssert "the paragraph outside the section is not rendered" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c 'outside the section' || : )" "0"
cp "$rigTmp/out" "$rigTmp/render-first"
rigRenderRun --source "$rigSource#The section that is rendered"
rigAssert "the second render answers 0" "$rigRc" "0"
rigAssert "two renders of one source are byte-identical" \
	"$( cmp -s "$rigTmp/render-first" "$rigTmp/out" && echo identical || echo different )" "identical"
rigAssert "the twice-render diff is empty" \
	"$( diff "$rigTmp/render-first" "$rigTmp/out" | LC_ALL=C awk 'END { print NR ; }' )" "0"

## One source line changed changes one rendered line: the source keeps its own path and is edited in place, so the Source: line is unchanged and the edit is the only difference.
cp "$rigSource" "$rigTmp/source.orig"
LC_ALL=C sed 's/the second bullet/the second bullet, reworded/' "$rigTmp/source.orig" > "$rigSource"
rigRenderRun --source "$rigSource#The section that is rendered"
cp "$rigTmp/out" "$rigTmp/render-changed"
rigAssert "the render of the changed source answers 0" "$rigRc" "0"
rigAssert "the Source line is the same in both, so it is not the difference" \
	"$( diff "$rigTmp/render-first" "$rigTmp/render-changed" | LC_ALL=C grep -c 'Source:' || : )" "0"
rigAssert "the change diffs exactly one line" \
	"$( diff "$rigTmp/render-first" "$rigTmp/render-changed" | LC_ALL=C grep -c '^>' || : )" "1"
rigAssert "and one line leaves, so no line was inserted beside it" \
	"$( diff "$rigTmp/render-first" "$rigTmp/render-changed" | LC_ALL=C grep -c '^<' || : )" "1"
rigAssert "the one changed line is the reworded bullet, and nothing else" \
	"$( diff "$rigTmp/render-first" "$rigTmp/render-changed" | LC_ALL=C grep -c '^[<>]' || : )" "2"
cp "$rigTmp/source.orig" "$rigSource"

## The hand-edit report, both ways. The live body is faked, so the page is never read.
rigLive=""
AgentsToolsAtlassianConfluencePageRead(){ printf '%s' "$rigLive" ; return 0 ; }
rigLive="$( cat "$rigTmp/render-first" )
<p>A paragraph a person added to the page by hand.</p>"
rigRenderRun --source "$rigSource#The section that is rendered" --page-id 5000000001
rigAssert "a hand-edited page exits 1, so a write cannot follow it unnoticed" "$rigRc" "1"
rigAssert "the hand edit is reported, naming the line" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'HAND EDIT, only in the live page: <p>A paragraph a person added' || : )" "1"
rigAssert "the body still prints, and only the report refuses" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c 'AI-generated' || : )" "1"
## The control, the other way: a page whose only difference is what a save adds is clean.
rigLive="$( printf '%s\n' "$( cat "$rigTmp/render-first" )" | LC_ALL=C sed 's|<p>Source:|<p local-id="a1b2">Source:|; s|ri:content-title="RMM2 — the plan" />|ri:content-title="RMM2 — the plan" ri:version-at-save="12" />|' )"
rigRenderRun --source "$rigSource#The section that is rendered" --page-id 5000000001
rigAssert "a page differing only by local-id and a save pin is clean" "$rigRc" "0"
rigAssert "the clean direction reports no hand edit" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'HAND EDIT' || : )" "0"

## The change log's last line is its last item, not the list's first: a page whose log is one `<ul>` is one block and reading that block alone names the first item's version, so both shapes are put through, the composed line and the list both being bodies a live page holds.
echo "-- the change log's last line --"
rigLogCase(){ ## label, body, version the last line names
	rigLive="$2"
	rigRenderRun --source "$rigSource#The section that is rendered" --page-id 5000000001
	rigAssert "$1" \
		"$( printf '%s\n' "$rigErr" | LC_ALL=C sed -n 's/.*change log: last line names v\([0-9][0-9.]*\),.*/\1/p' )" "$3"
}
rigLogCase "a list log names its last item's version" \
	"<p>Intro</p><ul><li>v36, a change</li><li>v30, an older change</li><li>v22, the oldest change</li></ul><p>v22</p>" "22"
rigLogCase "a list log with no composed line names its last item too" \
	"<p>Intro</p><ul><li>v36, a change</li><li>v22, the oldest change</li></ul>" "22"

## A subject it cannot reach fails loudly and prints no body.
rigRenderRun --source "$rigSource#A heading the source does not hold"
rigAssert "an absent heading exits non-zero" "$rigRc" "1"
rigAssert "an absent heading prints no body" "$rigOut" ""
rigAssert "the refusal names the heading it could not reach" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'holds no heading' || : )" "1"
rigRenderRun --source "vault:no-such-vault-item-name"
rigAssert "an unresolved source exits non-zero" "$rigRc" "1"
rigAssert "an unresolved source prints no body" "$rigOut" ""

## `--if-version`: the page is read, and a page that moved is a CONFLICT with nothing sent.
rigBody="$rigTmp/update.body" rigCalls="$rigTmp/update.calls"
## The gates around the transport are not what is under test: the two writes are faked at the transport itself, so the bare-name check passes and no scope is read; the include is sourced before the stubs because it is where the transport function is defined.
. "$rigRequest"
AgentsToolsAssertBareName(){ return 0 ; }
rigLiveVersion=""
AgentsToolsAtlassianConfluencePageRead(){ printf '# page 5000000002: title=fake version=%s spaceId=1 format=storage\n' "$rigLiveVersion" >&2 ; return 0 ; }
AgentsToolsAtlassianCall(){ printf '%s %s\n' "$3" "$4" >> "$rigCalls" ; printf '%s' "$6" > "$rigBody" ; return 0 ; }
rigUpdateRun(){ ## version args...
	rigRc=0 rigOut="" rigErr=""
	: > "$rigBody" ; : > "$rigCalls"
	rigErr="$( rigUpdateCall "$@" 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigOut="$( cat "$rigTmp/out" )"
}
## The operation's include declares locals, so it is sourced inside a function with its own name in $1.
rigUpdateCall(){ ## version args...
	set -- --intern-op-atlassian-confluence-page-update --member magic-developer --page-id 5000000002 --title 'RMM2 — the plan' --status current --body-storage '<p>x</p>' "$@"
	. "$rigUpdate"
}
rigLiveVersion=12
rigUpdateRun --if-version 12
rigAssert "a page still at the read version answers 0" "$rigRc" "0"
rigAssert "it writes exactly one PUT to that page" \
	"$( LC_ALL=C grep -c '^PUT /wiki/api/v2/pages/5000000002$' "$rigCalls" || : )" "1"
rigAssert "the version submitted is the read one plus one" \
	"$( LC_ALL=C grep -c '"version":{"number":13}' "$rigBody" || : )" "1"
rigLiveVersion=13
rigUpdateRun --if-version 12
rigAssert "a page that moved is CONFLICT, exit 10" "$rigRc" "10"
rigAssert "a CONFLICT sends nothing at all" "$(( $( LC_ALL=C wc -l < "$rigCalls" ) ))" "0"
rigAssert "the CONFLICT names both versions" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'CONFLICT -- --if-version is 12 and the page stands at 13' || : )" "1"
## The guard is the caller's number, not a second read of its own: a plain --version still writes.
rigLiveVersion=13
rigUpdateRun --version 13
rigAssert "plain --version still writes, so the guard is the new form alone" "$rigRc" "0"

## `--google-doc-replace`: one batch, delete then insert, against the revision read.
cat > "$rigTmp/driver.py" <<'PY'
import importlib.util, json, sys
driverSpec = importlib.util.spec_from_file_location("worker", sys.argv[1])
driverWorker = importlib.util.module_from_spec(driverSpec)
driverSpec.loader.exec_module(driverWorker)
driverWorker.exchange_refresh_token = lambda tokenClient, tokenSecret, tokenRefresh: "token"
driverWorker.api_get = lambda getToken, getUrl, getQuestion: {
    "revisionId": "rev-7", "body": {"content": [{"endIndex": 1}, {"endIndex": 26}]}}
def api_send(sendToken, sendUrl, sendPayload, sendQuestion, method=None):
    sys.stderr.write("SENT %s\n" % json.dumps(sendPayload))
    return {"writeControl": {"requiredRevisionId": "rev-8"}}
driverWorker.api_send = api_send
driverWorker.main()
PY
rigGoogleRun(){ ## body file
	rigRc=0
	AGENTS_GOOGLE_CLIENT_ID=cid AGENTS_GOOGLE_CLIENT_SECRET=csecret AGENTS_GOOGLE_REFRESH_TOKEN=rtoken \
	AGENTS_GOOGLE_OP=doc-replace AGENTS_GOOGLE_DOC_ID=doc-1 \
	python3 "$rigTmp/driver.py" "$rigGoogle" < "$1" > "$rigTmp/google.out" 2> "$rigTmp/google.err" || rigRc=$?
}
printf 'The replacement body.\n' > "$rigTmp/body.txt"
rigGoogleRun "$rigTmp/body.txt"
rigAssert "a replace answers 0" "$rigRc" "0"
rigAssert "one batch is sent" \
	"$( LC_ALL=C grep -c '^SENT ' "$rigTmp/google.err" || : )" "1"
rigAssert "the batch deletes the old body before it inserts the new one" \
	"$( LC_ALL=C grep -c '"requests": \[{"deleteContentRange": {"range": {"startIndex": 1, "endIndex": 25}}}, {"insertText": {"location": {"index": 1}' "$rigTmp/google.err" || : )" "1"
rigAssert "the write is pinned to the revision that was read" \
	"$( LC_ALL=C grep -c '"writeControl": {"requiredRevisionId": "rev-7"}' "$rigTmp/google.err" || : )" "1"
: > "$rigTmp/empty.txt"
printf '   \n\n' > "$rigTmp/blank.txt"
rigGoogleRun "$rigTmp/blank.txt"
rigAssert "a body of spaces and newlines alone is refused, not written" "$rigRc" "1"
rigAssert "the refusal says nothing was written" \
	"$( LC_ALL=C grep -c 'nothing was written' "$rigTmp/google.err" || : )" "1"
rigAssert "and nothing was sent" \
	"$( LC_ALL=C grep -c '^SENT ' "$rigTmp/google.err" || : )" "0"
rigGoogleRun "$rigTmp/empty.txt"
rigAssert "no body at all is refused too" "$rigRc" "1"

## Both names answer, and the guard is named on the roster the coordinator reads.
rigTab=$'\t'
rigAssert "the render names itself on the Atlassian roster" \
	"$( LC_ALL=C grep -c -- 'DistroAgentsAtlassian.fn.sh --confluence-page-render \[--team-member <team-member>\] --source <spec>' "$rigHelpAtlassian" || : )" "1"
rigAssert "the page update names --if-version on its own syntax line" \
	"$( LC_ALL=C grep -c -- '--confluence-page-update \[--team-member <team-member>\] <page-id> (--version <n>|--if-version <n>)' "$rigHelpAtlassian" || : )" "1"
rigAssert "the replace names itself on the Google roster" \
	"$( LC_ALL=C grep -c -- 'DistroAgentsGoogle.fn.sh --google-doc-replace \[--team-member <team-member>\] <doc-id> (--from-stdin|--from-file <path>)' "$rigHelpGoogle" || : )" "1"
rigAssert "the render is registered as a member operation" \
	"$( LC_ALL=C grep -c -- "DistroAgentsAtlassian${rigTab}--confluence-page-render${rigTab}member" "$rigFront" || : )" "1"
rigAssert "the replace is registered as a member operation" \
	"$( LC_ALL=C grep -c -- "DistroAgentsGoogle${rigTab}--google-doc-replace${rigTab}member" "$rigFront" || : )" "1"

## The evidence mark and the numbered list: the page's italic runs are an evidence mark with a detail and a parenthetical naming a resolver list, and its numbered run is an ordered list whose numerals the list carries and the item text does not.
rigRenderRun --source "$rigSource#The section that is rendered"
rigAssert "the render of the mark fixture answers 0" "$rigRc" "0"
rigAssert "an evidence mark renders italic, broken at each code span as the page has it" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '<em>\[M: </em><code>a.json</code><em> and </em><code>b.json</code><em>\]</em>' || : )" "1"
rigAssert "a resolver parenthetical renders italic, as one run" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '<em>(dev G12)</em>' || : )" "1"
rigAssert "a parenthetical naming no resolver list is rendered" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '(living draft)' || : )" "1"
rigAssert "and that one carries no italic at all, so the construct is the mark alone" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '<em>(living draft)</em>' || : )" "0"
rigAssert "a numbered run renders as an ordered list" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '<ol start="1"><li><p><strong>The first area.</strong> Its text.</p></li><li><p><strong>The second area.</strong> Its text.</p></li></ol>' || : )" "1"
rigAssert "the item numerals are the list's, and not the item's text" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '<li>1\. ' || : )" "0"
rigAssert "the bullets beside it stay an unordered list" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c '<ul><li><p>the first bullet</p></li>' || : )" "1"

## The paragraph inside an item and a cell: a live body holds an item's text inside a `<p>`, and a cell's text too, header cells included, so a render that writes them bare reshapes the page when its body is written; each assertion counts what the render holds against what it wraps, so a rig that reached no item and no cell fails rather than passes.
rigRenderRun --source "$rigSource#The section that is rendered"
rigAssert "the render of the item and cell fixture answers 0" "$rigRc" "0"
rigAssert "the four items the fixture holds are in the render, each inside a paragraph" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -o -F '<li>' | LC_ALL=C awk 'END { print NR ; }' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -o -F '<li><p>' | LC_ALL=C awk 'END { print NR ; }' )" "4:4"
rigAssert "both header cells are in the render, each inside a paragraph" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -o -F '<th>' | LC_ALL=C awk 'END { print NR ; }' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -o -F '<th><p>' | LC_ALL=C awk 'END { print NR ; }' )" "2:2"
rigAssert "both body cells are in the render, each inside a paragraph" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -o -F '<td>' | LC_ALL=C awk 'END { print NR ; }' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -o -F '<td><p>' | LC_ALL=C awk 'END { print NR ; }' )" "2:2"

## The block unit and the entity form: the read page is the render's own blocks run together on one line, with its dash and its attribute quotes written as the entities a save stores; both sides are one body, so the comparison reports nothing, where a comparison on lines reports every block.
rigLive="$( LC_ALL=C sed 's/—/\&mdash;/g; s/"/\&quot;/g' "$rigTmp/render-first" | LC_ALL=C tr -d '\n' )"
AgentsToolsAtlassianConfluencePageRead(){ printf '%s' "$rigLive" ; return 0 ; }
rigRenderRun --source "$rigSource#The section that is rendered" --page-id 5000000001
rigAssert "one line holding every block, in the saved entity form, is clean" "$rigRc" "0"
rigAssert "and no block of it is reported as a hand edit" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'HAND EDIT' || : )" "0"

## A block the live page lacks is still a difference: the bullet list is taken out of that same joined body, so the render carries a block the page does not and a write would add it.
rigLive="$( printf '%s' "$rigLive" | LC_ALL=C sed 's|<ul><li><p>the first bullet[^<]*</p></li><li><p>the second bullet[^<]*</p></li></ul>||' )"
AgentsToolsAtlassianConfluencePageRead(){ printf '%s' "$rigLive" ; return 0 ; }
rigRenderRun --source "$rigSource#The section that is rendered" --page-id 5000000001
rigAssert "a render block the live page lacks exits 1, so no write follows it" "$rigRc" "1"
rigAssert "and the report names the block a write would add" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'only in the render, so a write would add it: <ul><li><p>the first bullet' || : )" "1"

printf '\n%s assertion(s) failed of %s\n' "$rigFail" "$(( rigPass + rigFail ))"
[ "$rigFail" -eq 0 ] || exit 1
exit 0
