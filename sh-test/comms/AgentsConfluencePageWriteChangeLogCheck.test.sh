#!/usr/bin/env bash
## Behavioural check on R5's last change-log line for a page generated from its own source: `--confluence-page-update` composes that line from the version the write produces, the page check then passes R5, and the render's comparison sets the line aside and reports the version it names. Every page read and every HTTP call is faked, so no socket is opened and no page is written.
## Held: a body whose change log names a version gains the block naming the next one as its last block (also under the plain `--version` arm); the written body passes R5 through the page check itself; the comparison sets that line aside; controls (a hand edit and another version are still reported, the caller's text arrives byte for byte, a body with no change log gains no line, a body already carrying one gains it once, whitespace-ended and empty bodies); a change log whose last line names the version in one comma field is read as R5 reads it; a page matching its render prints no differ line.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
for rigRender in "$rigPackage"/sh-lib/*/AgentsTools.ConfluencePageRender.include ; do break ; done
for rigEngine in "$rigPackage"/sh-lib/*/AgentsConfluencePageRender.py ; do break ; done
for rigUpdate in "$rigPackage"/sh-lib/*/AgentsTools.InternOpAtlassianConfluencePageUpdate.include ; do break ; done
for rigRequest in "$rigPackage"/sh-lib/*/AgentsTools.AtlassianRequest.include ; do break ; done
for rigCheckInc in "$rigPackage"/sh-lib/*/AgentsTools.ConfluencePageCheck.include ; do break ; done
for rigCheckEngine in "$rigPackage"/sh-lib/*/AgentsConfluencePageCheck.py ; do break ; done
for rigNeed in "$rigRender" "$rigEngine" "$rigUpdate" "$rigRequest" "$rigCheckInc" "$rigCheckEngine" ; do
	[ -f "$rigNeed" ] || { echo "⛔ ERROR: no $rigNeed" >&2 ; exit 1 ; }
done
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsConfluencePageWriteChangeLogCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
MMDAPP="$rigTmp" ; export MMDAPP
mkdir -p "$rigTmp/.local/temp" "$rigTmp/pages" || exit 1
MDSC_CMD='DistroAgentsAtlassian'

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
## The blocks of one storage body, one a line: a save stores several on one line, so a line is no unit here either; a block runs to its close tag, heading, item, cell and preformatted included.
rigBlocks(){ ## body
	printf '%s\n' "$1" | LC_ALL=C awk '
		{ bodyText = bodyText $0 "\n" }
		END {
			gsub(/<\/(p|h[1-6]|ul|ol|table|blockquote|pre|li|td|th|tr)>/, "&\n", bodyText)
			blockCount = split(bodyText, blockList, "\n")
			for (atBlock = 1 ; atBlock <= blockCount ; atBlock++) { if (blockList[atBlock] != "") print blockList[atBlock] }
		}
	'
}
## The source under test: a page's own Source line, a section, and a change log whose last line names v12; the page stands at v12 when this source is rendered, so a write from it produces v13.
rigSource="$rigTmp/source.md"
cat > "$rigSource" <<'EOF'
---
type: plan
---
# The document

## The section that is rendered

Source: rmm2/docs/plan.md

- the first bullet
- the second bullet

A paragraph naming [[RMM2 — the plan]] and a code word `page-render`.

## Change log

2026-11-23, v12, split the requirements
EOF

## One render: rc in rigRc, body in rigOut, diagnostics in rigErr.
rigRenderRun(){ ## spec...
	rigRc=0 rigOut="" rigErr=""
	rigErr="$( (
		. "$rigRender" ;
		AgentsToolsAtlassianConfluencePageRender --member magic-developer "$@"
	) 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigOut="$( cat "$rigTmp/out" )"
}

## The render of the whole source, which is the body a write of that source sends.
rigRenderRun --source "$rigSource"
rigAssert "the fixture source renders" "$rigRc" "0"
rigAssert "the fixture's change log ends the render at v12" \
	"$( rigBlocks "$rigOut" | LC_ALL=C awk -v backCount=1 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>2026-11-23, v12, split the requirements</p>"
printf '%s\n' "$rigOut" > "$rigTmp/update.stdin"

## The write path, driven through its own include against a faked transport: the JSON body the operation sends lands in rigBody, and each call is a row in rigCalls.
. "$rigRequest"
AgentsToolsAssertBareName(){ return 0 ; }
AgentsToolsAtlassianCall(){ printf '%s %s\n' "$3" "$4" >> "$rigCalls" ; printf '%s' "$6" > "$rigBody" ; return 0 ; }
AgentsToolsAtlassianConfluencePageRead(){
	printf '# page 5000000009: title=RMM2 — the plan version=%s spaceId=1 format=storage\n' "$rigLiveVersion" >&2
	return 0
}
rigBody="$rigTmp/write.body" rigCalls="$rigTmp/write.calls" rigSentBody=""
rigUpdateRun(){ ## version args, the body on stdin
	rigRc=0 rigErr=""
	: > "$rigBody" ; : > "$rigCalls"
	rigErr="$( rigUpdateCall "$@" < "$rigTmp/update.stdin" 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigSentBody="$( python3 -I -c 'import json,sys ; sys.stdout.write(json.load(open(sys.argv[1]))["body"]["value"])' "$rigBody" )" || :
}
## The operation's include declares locals, so it is sourced inside a function with its own name in $1; the page stands at v12, so a write of it produces v13.
rigUpdateCall(){ ## version args...
	set -- --intern-op-atlassian-confluence-page-update --member magic-developer --page-id 5000000009 \
		--title 'RMM2 — the plan' --status current --body-storage-from-stdin "$@"
	. "$rigUpdate"
}
## The same operation through its `--body-storage-from-file` arm: an empty file and a newline alone are bodies a full replace is called with on purpose.
rigUpdateFileRun(){ ## body file
	rigRc=0 rigErr=""
	: > "$rigBody" ; : > "$rigCalls"
	rigErr="$( rigUpdateFileCall "$1" 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigSentBody="$( python3 -I -c 'import json,sys ; sys.stdout.write(json.load(open(sys.argv[1]))["body"]["value"])' "$rigBody" )" || :
}
rigUpdateFileCall(){ ## body file
	set -- --intern-op-atlassian-confluence-page-update --member magic-developer --page-id 5000000009 \
		--title 'RMM2 — the plan' --status current --body-storage-from-file "$1" --version 12
	. "$rigUpdate"
}

## The write path composes the line, and it is the last block of the body that is sent.
rigLiveVersion=12
rigUpdateRun --if-version 12
rigAssert "the write answers 0" "$rigRc" "0"
rigAssert "it sends one PUT to that page" \
	"$( LC_ALL=C grep -c '^PUT /wiki/api/v2/pages/5000000009$' "$rigCalls" || : )" "1"
rigAssert "the version it submits is the next one" \
	"$( LC_ALL=C grep -c '"version":{"number":13}' "$rigBody" || : )" "1"
rigAssert "the body's last block is the line naming v13" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=1 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>v13</p>"
rigAssert "that line appears once, so no second one was composed" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C grep -c '^<p>v13</p>$' || : )" "1"
rigAssert "the source's own change-log line is still there, just before it" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=2 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>2026-11-23, v12, split the requirements</p>"
printf '%s\n' "$rigSentBody" > "$rigTmp/written.text"

## The same write under the plain `--version` arm, which reads no live page.
rigUpdateRun --version 12
rigAssert "the plain --version arm composes the same line" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=1 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>v13</p>"

## The written body passes R5: the page check reads that body as the page at v13, so the rule is decided on the very text the write sends.
cp "$rigTmp/written.text" "$rigTmp/pages/5000000009.body"
printf '# page 5000000009: title=RMM2 — the plan version=13 spaceId=4690313249 format=storage\n' > "$rigTmp/pages/5000000009.head"
AgentsToolsAtlassianConfluencePageRead(){
	rigFakeId="" rigFakeLast=""
	for rigFakeArg in "$@" ; do
		[ "$rigFakeLast" != --page-id ] || { rigFakeId="$rigFakeArg" ; break ; }
		rigFakeLast="$rigFakeArg"
	done
	[ -f "$rigTmp/pages/$rigFakeId.body" ] || { printf '%s\n' "🙋 WARNING: fake read: 404" >&2 ; return 8 ; }
	cat "$rigTmp/pages/$rigFakeId.head" >&2
	cat "$rigTmp/pages/$rigFakeId.body"
	return 0
}
rigCheckRun(){ ## page ids...
	rigRc=0 rigOut="" rigErr=""
	rigErr="$( (
		set -- --member magic-developer "$@" ;
		. "$rigCheckInc" ;
		AgentsToolsAtlassianConfluencePageCheck "$@"
	) 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigOut="$( cat "$rigTmp/out" )"
}
AgentsToolsAtlassianCall(){ printf '{"results":[]}' ; return 0 ; }
rigCheckRun 5000000009
rigAssert "the page check prints no R5 row for the written body" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C awk -F'\t' '$1 == "5000000009" && $2 == "R5" { print "row" }' )" ""
## The control for that arm: the same body with its composed block taken off fails R5, so the rule is being decided and not skipped for want of a change log.
LC_ALL=C sed 's|<p>v13</p>$||' "$rigTmp/pages/5000000009.body" > "$rigTmp/pages/5000000009.body.off"
mv -f "$rigTmp/pages/5000000009.body.off" "$rigTmp/pages/5000000009.body"
rigCheckRun 5000000009
rigAssert "control: without the composed line the same body fails R5" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C awk -F'\t' '$1 == "5000000009" && $2 == "R5" { print "row" }' )" "row"
rigAssert "and the row names the version the change log stops short of" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c "names v12, and the page stands at version 13" || : )" "1"

## The comparison sets the line aside, and reports the version the change log names.
rigCompareVersion=13 rigLive=""
AgentsToolsAtlassianConfluencePageRead(){
	printf '# page 5000000009: title=RMM2 — the plan version=%s spaceId=4690313249 format=storage\n' "$rigCompareVersion" >&2
	printf '%s' "$rigLive"
	return 0
}
rigLive="$( cat "$rigTmp/written.text" )"
rigRenderRun --source "$rigSource" --page-id 5000000009
rigAssert "the written body answers clean against its own render" "$rigRc" "0"
rigAssert "no block is reported as a hand edit" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'HAND EDIT' || : )" "0"
rigAssert "no block is reported as one a write would add" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'a write would add it:' || : )" "0"
rigAssert "the report says the change log names the current version" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'change log: last line names v13, page at v13, current version named: yes' || : )" "1"

## The controls: a hand-written paragraph is still a hand edit; a composed line naming another version is set aside and still reported as naming it; the line is composed on any body, with the caller's text left byte for byte.
rigLive="$( cat "$rigTmp/written.text" )
<p>A paragraph a person added to the page by hand.</p>"
rigRenderRun --source "$rigSource" --page-id 5000000009
rigAssert "a hand-written paragraph exits 1" "$rigRc" "1"
rigAssert "and is reported, naming it" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'HAND EDIT, only in the live page: <p>A paragraph a person added' || : )" "1"
rigLive="$( LC_ALL=C sed 's|<p>v13</p>|<p>v12</p>|' "$rigTmp/written.text" )"
rigRenderRun --source "$rigSource" --page-id 5000000009
rigAssert "a composed line naming v12 on a page at v13 is reported as naming another version" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'last line names v12, page at v13, current version named: no' || : )" "1"
rigAssert "and that page is otherwise clean, so the version alone is the finding" "$rigRc" "0"
AgentsToolsAtlassianCall(){ printf '%s %s\n' "$3" "$4" >> "$rigCalls" ; printf '%s' "$6" > "$rigBody" ; return 0 ; }
## A body whose last section is no change log is sent as it was given: an index page has no change log for a version line to end.
printf '<p>Source: rmm2/docs/plan.md</p>\n<p>The page ends on prose.</p>\n<ul><li><p>a child page</p></li></ul>\n' > "$rigTmp/update.stdin"
rigUpdateRun --version 12
rigAssert "a body with no change log is sent as it was written, byte for byte" \
	"$rigSentBody" "$( cat "$rigTmp/update.stdin" )"
rigAssert "and no version line stands in it" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "0"
## A body already carrying the composed line gains one line naming the version this write produces, never a second: a second one is a hand edit that refuses that body's next write.
cp "$rigTmp/written.text" "$rigTmp/update.stdin"
rigUpdateRun --version 13
rigAssert "a body already carrying the line keeps exactly one" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "1"
rigAssert "and that one names the version this write produces" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=1 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>v14</p>"
rigAssert "the change-log line stands straight before it" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=2 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>2026-11-23, v12, split the requirements</p>"
## The control on the caller's own text: a body that ends in a change log keeps every block of it, and the composed line follows its last line.
printf '<p>Source: rmm2/docs/plan.md</p>\n<p>The page ends on prose.</p>\n<h2>Change log</h2>\n<p>2026-11-23, v12, one</p>\n' > "$rigTmp/update.stdin"
rigUpdateRun --version 12
rigAssert "the caller's prose is sent as it was written" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=4 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>The page ends on prose.</p>"
rigAssert "the caller's own change-log line stands before the composed one" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=2 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>2026-11-23, v12, one</p>"
rigAssert "and that body's last block is the composed line" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=1 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>v13</p>"
## A body that ends in a newline, or in a space, keeps every block of itself and gains one composed line: the strip and the shape read one text, so a second line would be a hand edit that refuses the next write.
rigComposeTrimRun(){ ## the ending to append, version
	printf '<p>Source: rmm2/docs/plan.md</p>\n<h2>Change log</h2>\n<p>2026-11-23, v12, one</p>\n<p>v13</p>%b' "$1" > "$rigTmp/update.stdin"
	rigUpdateRun --version "$2"
}
rigComposeTrimRun '\n' 13
rigAssert "a body ending in a newline keeps exactly one composed line" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "1"
rigAssert "and that line names the version this write produces" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=1 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' | LC_ALL=C tr -d '\n' )" "<p>v14</p>"
rigAssert "the change-log line stands straight before it" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk -v backCount=2 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' | LC_ALL=C tr -d '\n' )" "<p>2026-11-23, v12, one</p>"
rigComposeTrimRun ' ' 13
rigAssert "a body ending in a space keeps exactly one composed line too" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "1"
## The composed line is a block of its own: a block opening with whitespace is the version line still stuck to the one before it, sent twice and refused on the next write.
rigAssert "and no block of that body opens with whitespace" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C grep -c '^ ' || : )" "0"
rigAssert "and its last block closes on the version line, with nothing between" \
	"$( printf '%s' "$rigSentBody" | LC_ALL=C sed -n 's/.*\(<\/p><p>v14<\/p>\)$/\1/p' )" "</p><p>v14</p>"
## The control for both: the body's own first block is untouched by the trim.
rigAssert "and the caller's first block is still its own" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C sed -n '1p' )" "<p>Source: rmm2/docs/plan.md</p>"
## The same body given as an argument keeps its newline, which stdin alone cannot carry: the trim must survive on its own.
rigUpdateArgRun(){ ## body, version
	rigRc=0 rigErr=""
	: > "$rigBody" ; : > "$rigCalls"
	rigErr="$( rigUpdateArgCall "$1" "$2" 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigSentBody="$( python3 -I -c 'import json,sys ; sys.stdout.write(json.load(open(sys.argv[1]))["body"]["value"])' "$rigBody" )" || :
}
rigUpdateArgCall(){ ## body, version
	set -- --intern-op-atlassian-confluence-page-update --member magic-developer --page-id 5000000009 \
		--title 'RMM2 — the plan' --status current --body-storage "$1" --version "$2"
	. "$rigUpdate"
}
rigUpdateArgRun $'<p>Source: rmm2/docs/plan.md</p>\n<h2>Change log</h2>\n<p>2026-11-23, v12, one</p>\n<p>v13</p>\n' 13
rigAssert "a body argument ending in a newline keeps exactly one composed line" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "1"
rigAssert "and no block of it opens with whitespace" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C grep -c '^ ' || : )" "0"
rigAssert "and it closes on the version line this write produces" \
	"$( printf '%s' "$rigSentBody" | LC_ALL=C sed -n 's/.*\(<\/p><p>v14<\/p>\)$/\1/p' )" "</p><p>v14</p>"
## An empty body, and one holding only spaces, is sent as an empty body: a full replace that took a page's body away leaves it empty, and a body that trims to nothing keeps its own separator.
: > "$rigTmp/update.stdin"
rigUpdateRun --version 12
rigAssert "an empty body is sent as an empty body" "$rigSentBody" ""
rigAssert "and the write still goes, so the empty answer is not a refused call" \
	"$( LC_ALL=C grep -c '^PUT /wiki/api/v2/pages/5000000009$' "$rigCalls" || : )" "1"
printf '   \n\n' > "$rigTmp/update.stdin"
rigUpdateRun --version 12
rigAssert "a body of spaces and newlines alone is sent as an empty body" "$rigSentBody" ""
rigAssert "and neither body carries a word of the operation's own" \
	"$( printf '%s' "$rigSentBody" | LC_ALL=C grep -c 'keep' || : )" "0"
## The same two bodies through the `--body-storage-from-file` arm, on a file holding nothing and one holding a newline alone.
: > "$rigTmp/empty.body"
printf '\n' > "$rigTmp/blank.body"
for rigEmptyFile in "$rigTmp/empty.body" "$rigTmp/blank.body" ; do
	rigUpdateFileRun "$rigEmptyFile"
	rigAssert "$( basename "$rigEmptyFile" ) is sent as an empty body" "$rigSentBody" ""
	rigAssert "and $( basename "$rigEmptyFile" ) answers 0, so nothing was refused" "$rigRc" "0"
done

## The version the change log names when it is one field of a comma line: R5 reads the last line as comma-separated fields, so the render reports from that same parse, tested against R5's own verdict.
rigSource2="$rigTmp/source2.md"
cat > "$rigSource2" <<'EOF'
# The document

## The section that is rendered

Source: rmm2/docs/plan.md

A paragraph.

## Change log

2026-12-01, v13, added the closing paragraph
EOF
rigRenderRun --source "$rigSource2"
rigAssert "the second fixture renders" "$rigRc" "0"
rigAssert "and its change log ends the render on the comma line" \
	"$( rigBlocks "$rigOut" | LC_ALL=C awk -v backCount=1 '{ blockList[NR] = $0 } END { print blockList[NR - backCount + 1] }' )" "<p>2026-12-01, v13, added the closing paragraph</p>"
rigLive="$rigOut"
rigRenderRun --source "$rigSource2" --page-id 5000000009
rigAssert "a page whose change log names the version in a comma field is clean" "$rigRc" "0"
rigAssert "and the report names the version that line holds" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'change log: last line names v13, page at v13, current version named: yes' || : )" "1"
## A clean page prints no differ line: both bodies are compared after the same strip, so a difference of whitespace alone reports nothing.
rigAssert "a page matching its render prints no differ line" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'the live page and the render differ' || : )" "0"
## The control for arm 5: R5 passes that same body, so the render's report agrees with the rule.
cp "$rigTmp/out" "$rigTmp/pages/5000000009.body"
printf '# page 5000000009: title=RMM2 — the plan version=13 spaceId=4690313249 format=storage\n' > "$rigTmp/pages/5000000009.head"
AgentsToolsAtlassianCall(){ printf '{"results":[]}' ; return 0 ; }
rigCheckRun 5000000009
rigAssert "the page check passes that body's R5" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C awk -F'\t' '$1 == "5000000009" && $2 == "R5" { print "row" }' )" ""

printf '\n%s assertion(s) failed of %s\n' "$rigFail" "$(( rigPass + rigFail ))"
[ "$rigFail" -eq 0 ] || exit 1
exit 0
