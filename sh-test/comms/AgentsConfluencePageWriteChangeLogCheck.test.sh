#!/usr/bin/env bash
## Behavioural check on R5's last change-log line for a page generated from its own source:
## `--confluence-page-update` composes that line from the version the write produces, the page check
## then passes R5, and the render's comparison sets the line aside and reports the version it names.
## Every page read and every HTTP call is faked, so no socket is opened and no page is written.
##
## Held, in this order:
##  1. the green direction first: a body whose change log names a version gains the block naming the
##     next one, and that block is the last of the body sent; the plain `--version` arm does the same
##  2. the written body passes R5 at the version the write produced, through the page check itself
##  3. the comparison sets that line aside: the written body matches its own render, and the report
##     says the change log names the current version
##  4. CONTROLS: the comparison still reports a hand edit, still says no where the change-log line
##     names another version, and the caller's own text reaches the page byte for byte. A body whose
##     last section is no change log takes no version line, and a body already carrying one gains it
##     once, naming the version the write produces. A body ending in whitespace gains that one line
##     too. An empty body, and one holding only spaces, is sent as an empty body
##  5. a change log whose last line names the page's version in one comma-separated field: the render
##     reports the version R5 reads there, and the page check passes that same body
##  6. a page that matches its render prints no differ line
##
## Red recipe: a write path that composes no line leaves the fixture's change log at v12 while the
## write produces v13, so arm 1 names no v13 block, arm 2 prints R5's row and arm 3 reports the line
## as a hand edit. A comparison that sets aside no line fails arm 3, and one that sets aside every
## last block fails arm 4's hand edit. A write path that composes on every body fails arm 4 on an
## index page and again on a body already carrying the line. A report that matches a bare `<p>vN</p>`
## and no comma field fails arm 5, and a comparison that strips one side only fails arm 6. A body read
## as one record with its shape fails arm 4's empty and space bodies, which go out carrying that record.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRender="$rigPackage/sh-lib/atlassian/AgentsTools.ConfluencePageRender.include"
rigEngine="$rigPackage/sh-lib/atlassian/AgentsConfluencePageRender.py"
rigUpdate="$rigPackage/sh-lib/atlassian/AgentsTools.InternOpAtlassianConfluencePageUpdate.include"
rigRequest="$rigPackage/sh-lib/atlassian/AgentsTools.AtlassianRequest.include"
rigCheckInc="$rigPackage/sh-lib/atlassian/AgentsTools.ConfluencePageCheck.include"
rigCheckEngine="$rigPackage/sh-lib/atlassian/AgentsConfluencePageCheck.py"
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
## The blocks of one storage body, one a line: a save stores several on one line, so a line is no unit
## here either. A block runs to its close tag, heading, item, cell and preformatted included.
rigBlocks(){ ## body
	printf '%s\n' "$1" | LC_ALL=C awk '
		{ body = body $0 "\n" }
		END {
			gsub(/<\/(p|h[1-6]|ul|ol|table|blockquote|pre|li|td|th|tr)>/, "&\n", body)
			blockCount = split(body, blockList, "\n")
			for (atBlock = 1 ; atBlock <= blockCount ; atBlock++) { if (blockList[atBlock] != "") print blockList[atBlock] }
		}
	'
}
## One block of that list, counted from the end: 1 is the last.
rigBlockFromEnd(){ ## how far from the end, body
	printf '%s\n' "$2" | rigBlocks "$2" | LC_ALL=C awk -v back="$1" '{ blockList[NR] = $0 } END { print blockList[NR - back + 1] }'
}
## The page id a read was asked for: the read takes its flags, so the id is the word after --page-id.
rigArgOf(){ ## flag, args...
	rigArgFlag="$1" ; shift
	while [ $# -gt 0 ] ; do
		[ "$1" != "$rigArgFlag" ] || { printf '%s' "${2:-}" ; return 0 ; }
		shift
	done
}

## The source under test: a page's own Source line, a section, and a change log whose last line names
## v12. The page stands at v12 when this source is rendered, so a write from it produces v13.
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
		set -- "$@" ;
		. "$rigRender" ;
		AgentsToolsAtlassianConfluencePageRender --member magic-developer "$@"
	) 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigOut="$( cat "$rigTmp/out" )"
}

## The render of the whole source, which is the body a write of that source sends.
rigRenderRun --source "$rigSource"
rigAssert "the fixture source renders" "$rigRc" "0"
rigAssert "the fixture's change log ends the render at v12" \
	"$( rigBlockFromEnd 1 "$rigOut" )" "<p>2026-11-23, v12, split the requirements</p>"
printf '%s\n' "$rigOut" > "$rigTmp/update.stdin"

## The write path, driven through its own include against a faked transport: the JSON body the
## operation sends lands in rigBody, and each call is a row in rigCalls.
. "$rigRequest"
AgentsToolsAssertBareName(){ return 0 ; }
rigTransportRecord(){ printf '%s %s\n' "$3" "$4" >> "$rigCalls" ; printf '%s' "$6" > "$rigBody" ; return 0 ; }
rigTransportList(){ printf '{"results":[]}' ; return 0 ; }
AgentsToolsAtlassianCall(){ rigTransportRecord "$@" ; }
AgentsToolsAtlassianConfluencePageRead(){
	printf '# page 5000000009: title=RMM2 — the plan version=%s spaceId=1 format=storage\n' "$rigLiveVersion" >&2
	return 0
}
rigBody="$rigTmp/write.body" rigCalls="$rigTmp/write.calls" rigSentBody=""
## The storage text the operation sent: its JSON body read by json, so no escaping is guessed at.
rigDecode(){
	rigSentBody="$( python3 -c 'import json,sys ; sys.stdout.write(json.load(open(sys.argv[1]))["body"]["value"])' "$rigBody" )" || rigSentBody=""
}
rigUpdateRun(){ ## version args, the body on stdin
	rigRc=0 rigErr=""
	: > "$rigBody" ; : > "$rigCalls"
	rigErr="$( rigUpdateCall "$@" < "$rigTmp/update.stdin" 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigDecode
}
## The operation's include declares locals, so it is sourced inside a function with its own
## name in $1. The page stands at v12, so a write of it produces v13.
rigUpdateCall(){ ## version args...
	set -- --intern-op-atlassian-confluence-page-update --member magic-developer --page-id 5000000009 \
		--title 'RMM2 — the plan' --status current --body-storage-from-stdin "$@"
	. "$rigUpdate"
}
## The same operation through its `--body-storage-from-file` arm: an empty file and a newline alone
## are bodies a full replace is called with on purpose.
rigUpdateFileRun(){ ## body file
	rigRc=0 rigErr=""
	: > "$rigBody" ; : > "$rigCalls"
	rigErr="$( rigUpdateFileCall "$1" 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigDecode
}
rigUpdateFileCall(){ ## body file
	set -- --intern-op-atlassian-confluence-page-update --member magic-developer --page-id 5000000009 \
		--title 'RMM2 — the plan' --status current --body-storage-from-file "$1" --version 12
	. "$rigUpdate"
}

## 1. THE WRITE PATH COMPOSES THE LINE, and it is the last block of the body that is sent.
rigLiveVersion=12
rigUpdateRun --if-version 12
rigAssert "arm 1: the write answers 0" "$rigRc" "0"
rigAssert "arm 1: it sends one PUT to that page" \
	"$( LC_ALL=C grep -c '^PUT /wiki/api/v2/pages/5000000009$' "$rigCalls" || : )" "1"
rigAssert "arm 1: the version it submits is the next one" \
	"$( LC_ALL=C grep -c '"version":{"number":13}' "$rigBody" || : )" "1"
rigAssert "arm 1: the body's last block is the line naming v13" \
	"$( rigBlockFromEnd 1 "$rigSentBody" )" "<p>v13</p>"
rigAssert "arm 1: that line appears once, so no second one was composed" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C grep -c '^<p>v13</p>$' || : )" "1"
rigAssert "arm 1: the source's own change-log line is still there, just before it" \
	"$( rigBlockFromEnd 2 "$rigSentBody" )" "<p>2026-11-23, v12, split the requirements</p>"
printf '%s\n' "$rigSentBody" > "$rigTmp/written.text"

## The same write under the plain `--version` arm, which reads no live page.
rigUpdateRun --version 12
rigAssert "arm 1: the plain --version arm composes the same line" \
	"$( rigBlockFromEnd 1 "$rigSentBody" )" "<p>v13</p>"

## 2. THE WRITTEN BODY PASSES R5. The page check reads that body as the page at v13, so the rule is
## decided on the very text the write sends, not on a shape built for the check.
cp "$rigTmp/written.text" "$rigTmp/pages/5000000009.body"
printf '# page 5000000009: title=RMM2 — the plan version=13 spaceId=4690313249 format=storage\n' > "$rigTmp/pages/5000000009.head"
AgentsToolsAtlassianConfluencePageRead(){
	rigFakeId="$( rigArgOf --page-id "$@" )"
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
AgentsToolsAtlassianCall(){ rigTransportList "$@" ; }
rigCheckRun 5000000009
rigAssert "arm 2: the page check prints no R5 row for the written body" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C awk -F'\t' '$1 == "5000000009" && $2 == "R5" { print "row" }' )" ""
## The control for that arm: the same body with its composed block taken off fails R5, so the rule is
## being decided and not skipped for want of a change log.
LC_ALL=C sed 's|<p>v13</p>$||' "$rigTmp/pages/5000000009.body" > "$rigTmp/pages/5000000009.body.off"
mv -f "$rigTmp/pages/5000000009.body.off" "$rigTmp/pages/5000000009.body"
rigCheckRun 5000000009
rigAssert "arm 2: CONTROL -- without the composed line the same body fails R5" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C awk -F'\t' '$1 == "5000000009" && $2 == "R5" { print "row" }' )" "row"
rigAssert "arm 2: and the row names the version the change log stops short of" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c "names v12, and the page stands at version 13" || : )" "1"

## 3. THE COMPARISON SETS THE LINE ASIDE, and reports the version the change log names.
rigCompareVersion=13 rigLive=""
AgentsToolsAtlassianConfluencePageRead(){
	printf '# page 5000000009: title=RMM2 — the plan version=%s spaceId=4690313249 format=storage\n' "$rigCompareVersion" >&2
	printf '%s' "$rigLive"
	return 0
}
rigLive="$( cat "$rigTmp/written.text" )"
rigRenderRun --source "$rigSource" --page-id 5000000009
rigAssert "arm 3: the written body answers clean against its own render" "$rigRc" "0"
rigAssert "arm 3: no block is reported as a hand edit" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'HAND EDIT' || : )" "0"
rigAssert "arm 3: no block is reported as one a write would add" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'a write would add it:' || : )" "0"
rigAssert "arm 3: the report says the change log names the current version" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'change log: last line names v13, page at v13, current version named: yes' || : )" "1"

## 4. THE CONTROLS. A hand-written paragraph is still a hand edit; a composed line naming another
## version is set aside and still reported as naming that version; and the line is composed on any
## body, with the caller's own text left byte for byte as it was sent.
rigLive="$( cat "$rigTmp/written.text" )
<p>A paragraph a person added to the page by hand.</p>"
rigRenderRun --source "$rigSource" --page-id 5000000009
rigAssert "arm 4: a hand-written paragraph exits 1" "$rigRc" "1"
rigAssert "arm 4: and is reported, naming it" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'HAND EDIT, only in the live page: <p>A paragraph a person added' || : )" "1"
rigLive="$( LC_ALL=C sed 's|<p>v13</p>|<p>v12</p>|' "$rigTmp/written.text" )"
rigRenderRun --source "$rigSource" --page-id 5000000009
rigAssert "arm 4: a composed line naming v12 on a page at v13 is reported as naming another version" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'last line names v12, page at v13, current version named: no' || : )" "1"
rigAssert "arm 4: and that page is otherwise clean, so the version alone is the finding" "$rigRc" "0"
AgentsToolsAtlassianCall(){ rigTransportRecord "$@" ; }
## A BODY WHOSE LAST SECTION IS NO CHANGE LOG is sent as it was given: an index page carries no
## change log for a version line to end, so a line composed there is a paragraph nobody wrote.
printf '<p>Source: rmm2/docs/plan.md</p>\n<p>The page ends on prose.</p>\n<ul><li><p>a child page</p></li></ul>\n' > "$rigTmp/update.stdin"
rigUpdateRun --version 12
rigAssert "arm 4: a body with no change log is sent as it was written, byte for byte" \
	"$rigSentBody" "$( cat "$rigTmp/update.stdin" )"
rigAssert "arm 4: and no version line stands in it" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "0"
## A BODY ALREADY CARRYING THE COMPOSED LINE gains one line naming the version this write produces,
## never a second: the comparison sets aside the last line alone, so a second one is a hand edit that
## refuses that body's next write.
cp "$rigTmp/written.text" "$rigTmp/update.stdin"
rigUpdateRun --version 13
rigAssert "arm 4: a body already carrying the line keeps exactly one" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "1"
rigAssert "arm 4: and that one names the version this write produces" \
	"$( rigBlockFromEnd 1 "$rigSentBody" )" "<p>v14</p>"
rigAssert "arm 4: the change-log line stands straight before it" \
	"$( rigBlockFromEnd 2 "$rigSentBody" )" "<p>2026-11-23, v12, split the requirements</p>"
## The control on the caller's own text: a body that does end in a change log keeps every block of it,
## and the composed line follows the change log's own last line.
printf '<p>Source: rmm2/docs/plan.md</p>\n<p>The page ends on prose.</p>\n<h2>Change log</h2>\n<p>2026-11-23, v12, one</p>\n' > "$rigTmp/update.stdin"
rigUpdateRun --version 12
rigAssert "arm 4: the caller's prose is sent as it was written" \
	"$( rigBlockFromEnd 4 "$rigSentBody" )" "<p>The page ends on prose.</p>"
rigAssert "arm 4: the caller's own change-log line stands before the composed one" \
	"$( rigBlockFromEnd 2 "$rigSentBody" )" "<p>2026-11-23, v12, one</p>"
rigAssert "arm 4: and that body's last block is the composed line" \
	"$( rigBlockFromEnd 1 "$rigSentBody" )" "<p>v13</p>"
## A BODY THAT ENDS IN A NEWLINE, OR IN A SPACE, keeps every block of itself and gains one composed
## line. The strip and the shape read one text: a body the shape calls `replace` must reach the next
## write with a single version line, since a second one is a hand edit that refuses it.
rigComposeTrimRun(){ ## the ending to append, version
	printf '<p>Source: rmm2/docs/plan.md</p>\n<h2>Change log</h2>\n<p>2026-11-23, v12, one</p>\n<p>v13</p>%b' "$1" > "$rigTmp/update.stdin"
	rigUpdateRun --version "$2"
}
rigComposeTrimRun '\n' 13
rigAssert "arm 4: a body ending in a newline keeps exactly one composed line" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "1"
rigAssert "arm 4: and that line names the version this write produces" \
	"$( rigBlockFromEnd 1 "$rigSentBody" | LC_ALL=C tr -d '\n' )" "<p>v14</p>"
rigAssert "arm 4: the change-log line stands straight before it" \
	"$( rigBlockFromEnd 2 "$rigSentBody" | LC_ALL=C tr -d '\n' )" "<p>2026-11-23, v12, one</p>"
rigComposeTrimRun ' ' 13
rigAssert "arm 4: a body ending in a space keeps exactly one composed line too" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "1"
## The composed line is a block of its own: a block opening with whitespace is the version line still
## stuck to the one before it, which is the body sent with two composed lines and refused on its next
## write. This and the assertion below are what the space arm is red on before the trim and the shape
## read one text: the newline arm alone passes, because the read strips its newline.
rigAssert "arm 4: and no block of that body opens with whitespace" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C grep -c '^ ' || : )" "0"
rigAssert "arm 4: and its last block closes on the version line, with nothing between" \
	"$( printf '%s' "$rigSentBody" | LC_ALL=C sed -n 's/.*\(<\/p><p>v14<\/p>\)$/\1/p' )" "</p><p>v14</p>"
## The control for both: the body's own first block is untouched by the trim, so the caller's text is
## not shortened to make the strip fit.
rigAssert "arm 4: and the caller's first block is still its own" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C sed -n '1p' )" "<p>Source: rmm2/docs/plan.md</p>"
## THE SAME BODY GIVEN AS AN ARGUMENT KEEPS ITS NEWLINE, which stdin alone cannot carry: the read
## strips it. This is the shape the trim must survive on its own, without the read helping it.
rigUpdateArgRun(){ ## body, version
	rigRc=0 rigErr=""
	: > "$rigBody" ; : > "$rigCalls"
	rigErr="$( rigUpdateArgCall "$1" "$2" 2>&1 > "$rigTmp/out" )" || rigRc=$?
	rigDecode
}
rigUpdateArgCall(){ ## body, version
	set -- --intern-op-atlassian-confluence-page-update --member magic-developer --page-id 5000000009 \
		--title 'RMM2 — the plan' --status current --body-storage "$1" --version "$2"
	. "$rigUpdate"
}
rigUpdateArgRun $'<p>Source: rmm2/docs/plan.md</p>\n<h2>Change log</h2>\n<p>2026-11-23, v12, one</p>\n<p>v13</p>\n' 13
rigAssert "arm 4: a body argument ending in a newline keeps exactly one composed line" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C awk '/^<p>v[0-9]+(\.[0-9]+)*<\/p>$/ { lineCount++ } END { print lineCount + 0 }' )" "1"
rigAssert "arm 4: and no block of it opens with whitespace" \
	"$( rigBlocks "$rigSentBody" | LC_ALL=C grep -c '^ ' || : )" "0"
rigAssert "arm 4: and it closes on the version line this write produces" \
	"$( printf '%s' "$rigSentBody" | LC_ALL=C sed -n 's/.*\(<\/p><p>v14<\/p>\)$/\1/p' )" "</p><p>v14</p>"
## AN EMPTY BODY, AND ONE HOLDING ONLY SPACES, is sent as an empty body. A full-resource replace
## that took a page's body away leaves it empty, never carrying a word the operation wrote for itself.
## The composed answer is two records, the body and the shape, so a body that trims to nothing keeps
## its own separator: read the other way round, the four letters of the shape become the body.
rigEmptyRun(){ ## the stdin body file's own content is already written
	rigUpdateRun --version 12
}
: > "$rigTmp/update.stdin"
rigEmptyRun
rigAssert "arm 4: an empty body is sent as an empty body" "$rigSentBody" ""
rigAssert "arm 4: and the write still goes, so the empty answer is not a refused call" \
	"$( LC_ALL=C grep -c '^PUT /wiki/api/v2/pages/5000000009$' "$rigCalls" || : )" "1"
printf '   \n\n' > "$rigTmp/update.stdin"
rigEmptyRun
rigAssert "arm 4: a body of spaces and newlines alone is sent as an empty body" "$rigSentBody" ""
rigAssert "arm 4: and neither body carries a word of the operation's own" \
	"$( printf '%s' "$rigSentBody" | LC_ALL=C grep -c 'keep' || : )" "0"
## The same two bodies through the `--body-storage-from-file` arm, on a file holding nothing and one
## holding a newline alone: those are the two files a full replace is called with on purpose.
: > "$rigTmp/empty.body"
printf '\n' > "$rigTmp/blank.body"
for rigEmptyFile in "$rigTmp/empty.body" "$rigTmp/blank.body" ; do
	rigUpdateFileRun "$rigEmptyFile"
	rigAssert "arm 4: $( basename "$rigEmptyFile" ) is sent as an empty body" "$rigSentBody" ""
	rigAssert "arm 4: and $( basename "$rigEmptyFile" ) answers 0, so nothing was refused" "$rigRc" "0"
done

## 5. THE VERSION THE CHANGE LOG NAMES WHEN IT IS ONE FIELD OF A COMMA LINE. R5 reads the last line
## as comma-separated fields and accepts a version in any of them, so the render reports from that
## same parse and not from a bare `<p>vN</p>`. The page check runs on the same body as the control:
## the report is tested against R5's own verdict, never against a shape built for the report.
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
rigAssert "arm 5: the second fixture renders" "$rigRc" "0"
rigAssert "arm 5: and its change log ends the render on the comma line" \
	"$( rigBlockFromEnd 1 "$rigOut" )" "<p>2026-12-01, v13, added the closing paragraph</p>"
rigLive="$rigOut"
rigRenderRun --source "$rigSource2" --page-id 5000000009
rigAssert "arm 5: a page whose change log names the version in a comma field is clean" "$rigRc" "0"
rigAssert "arm 5: and the report names the version that line holds" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'change log: last line names v13, page at v13, current version named: yes' || : )" "1"
## 6. A CLEAN PAGE PRINTS NO DIFFER LINE: both bodies are compared after the same strip, so a
## difference of whitespace alone reports nothing at all.
rigAssert "arm 6: a page matching its render prints no differ line" \
	"$( printf '%s\n' "$rigErr" | LC_ALL=C grep -c 'the live page and the render differ' || : )" "0"
## The control for arm 5: R5 passes that same body, so the render's report agrees with the rule.
cp "$rigTmp/out" "$rigTmp/pages/5000000009.body"
printf '# page 5000000009: title=RMM2 — the plan version=13 spaceId=4690313249 format=storage\n' > "$rigTmp/pages/5000000009.head"
AgentsToolsAtlassianCall(){ rigTransportList "$@" ; }
rigCheckRun 5000000009
rigAssert "arm 5: the page check passes that body's R5" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C awk -F'\t' '$1 == "5000000009" && $2 == "R5" { print "row" }' )" ""

printf '\n%s assertion(s) failed of %s\n' "$rigFail" "$(( rigPass + rigFail ))"
[ "$rigFail" -eq 0 ] || exit 1
exit 0
