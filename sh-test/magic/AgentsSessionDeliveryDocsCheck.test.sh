#!/usr/bin/env bash
## Behavioural check on the session-delivery pages: every source path, line number and function name a doc page
## cites still exists. A rename or a delete that leaves the docs lying turns this red. Run rather than read.
## Held:
##   1. control: a citation that names a file the tree holds reads as present, so the probe can answer OK
##   2. a citation naming a file the tree does not hold reads as missing, so the probe can answer MISSING
##   3. control: a line number inside its file reads as in range
##   4. a line number past its file's end reads as out of range
##   5. every page named below is present
##   6. every `path` citation of every page is present in the tree
##   7. every `path:NN` citation of every page is in range for that file, the bare `:NN` continuation included
##   8. every `Function` citation of every page is found in sh-lib or sh-scripts
##   9. every bare `Name.include:NN` citation resolves to exactly one file, and its line is in range there
##   10. a page line naming an `Agents*` symbol cites that symbol's own span first, so a citation cannot drift onto another
##       function's code while staying in range
## Offline: the pages and the source tree under the origin. No network, no store, no tooling state.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTreeList=""
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigPackage" ] || rigRefuse "the package is not at the origin this workspace resolves: $rigPackage"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The pages this check holds. A page added here is held by the same three assertions.
rigPages="docs/session-delivery.md docs/session-delivery-vocabulary.md"

## rc 0 when a cited path exists under the package.
rigPathPresent(){ ## relative path
	[ -e "$rigPackage/$1" ]
}

## The number of lines in a file, printed, or `0` for one that is not there.
rigLineCount(){ ## relative path
	if [ -f "$rigPackage/$1" ] ; then wc -l < "$rigPackage/$1" | tr -d ' ' ; else printf '0' ; fi
}

## Every citation of one page, one a line, as `<page line> C <path> <number>`: the full `path:NN` form, and the bare
## `:NN` continuation bound to the path cited before it on the same line.
rigCitations(){ ## page
	LC_ALL=C awk '
	{
		partCount = split($0, partList, "`")
		curPath = ""
		for (partIdx = 1 ; partIdx <= partCount ; partIdx++) {
			partText = partList[partIdx]
			if (partText ~ /^(sh-lib|sh-scripts)\/([A-Za-z0-9._\/-]+):[0-9]+$/) {
				pathText = partText ; sub(/:[0-9]+$/, "", pathText) ; lineNum = partText ; sub(/^.*:/, "", lineNum)
				curPath = pathText ; printf "%d C %s %s\n", NR, pathText, lineNum ; continue
			}
			if (partText ~ /^:[0-9]+$/ && curPath != "") { printf "%d C %s %s\n", NR, curPath, substr(partText, 2) ; }
		}
	}' "$rigPackage/$1"
}

## The first citation of each page line: `<page line> C <path> <number>`. A sentence's first citation gives the home of
## what it names, and the ones after it elaborate on it.
rigFirstCitations(){ ## page
	rigCitations "$1" | awk '$2 == "C" && $1 != seenLine { seenLine = $1 ; print ; }'
}

## Every `Agents*` symbol one page names in backticks, as `<page line> S <symbol>`.
rigSymbols(){ ## page
	LC_ALL=C awk '
	{
		partCount = split($0, partList, "`")
		for (partIdx = 1 ; partIdx <= partCount ; partIdx++) {
			if (partList[partIdx] ~ /^Agents[A-Za-z0-9]+$/) { printf "%d S %s\n", NR, partList[partIdx] ; }
		}
	}' "$rigPackage/$1"
}

## `<start> <end>` of one symbol in one file: the definition's own line down to its closing brace, and the header block
## that ends on the line above it. Empty where the file defines no such symbol.
rigSpan(){ ## relative path, symbol
	local spanDef spanEnd spanHead
	spanDef="$( LC_ALL=C grep -n "^$2()" "$rigPackage/$1" 2>/dev/null | sed -n 1p | LC_ALL=C cut -d: -f1 )"
	[ -n "$spanDef" ] || return 0
	spanEnd="$( awk -v defLine="$spanDef" 'NR > defLine && /^\}/ { print NR ; exit ; }' "$rigPackage/$1" )"
	[ -n "$spanEnd" ] || spanEnd="$( wc -l < "$rigPackage/$1" | tr -d ' ' )"
	spanHead="$spanDef"
	while [ "$spanHead" -gt 1 ] ; do
		LC_ALL=C sed -n "$(( spanHead - 1 ))p" "$rigPackage/$1" | grep -q '^##' || break
		spanHead=$(( spanHead - 1 ))
	done
	printf '%s %s' "$spanHead" "$spanEnd"
}

## `inside` or `outside`: whether one cited line sits in one symbol's span in one file. `no-symbol` where that file
## defines no such symbol, which is a sentence about another file or another symbol.
rigInspan(){ ## relative path, symbol, line number
	local spanNow
	spanNow="$( rigSpan "$1" "$2" )"
	[ -n "$spanNow" ] || { printf 'no-symbol' ; return 0 ; }
	[ "$3" -ge "${spanNow% *}" ] && [ "$3" -le "${spanNow#* }" ] && printf 'inside' || printf 'outside'
}

## Every backticked `:NN` citation of one page that is neither a path nor a `:NN` continuation of the path before it -- the bare
## `Name.include:NN` form, which the two assertions above read past.
rigBareCitations(){ ## page
	LC_ALL=C grep -oE '`[^`]+:[0-9]+`' "$rigPackage/$1" | tr -d '`' \
		| LC_ALL=C grep -vE '^((sh-lib|sh-scripts)/[A-Za-z0-9._/-]+)?:[0-9]+$' | LC_ALL=C sort -u
}

## The files of the tree, relative to the package, one a line: built once for the whole run, so a bare citation
## costs a lookup rather than a walk.
rigTreeFiles(){
	[ -n "${rigTreeList:-}" ] && { printf '%s\n' "$rigTreeList" ; return 0 ; }
	rigTreeList="$( find "$rigPackage/sh-lib" "$rigPackage/sh-scripts" -type f 2>/dev/null | while IFS= read -r treePath ; do printf '%s\n' "${treePath#$rigPackage/}" ; done )"
	printf '%s\n' "$rigTreeList"
}

## The files of the tree a bare citation's name matches, relative to the package, one a line.
rigNamed(){ ## bare name
	printf '%s\n' "$rigTreeList" | awk -v wantName="$1" 'wantName != "" && $0 ~ ( "/" wantName "$" ) { print ; }'
}

## Every backticked function name of one page that begins Agents, sorted and unique.
rigFunctions(){ ## page
	LC_ALL=C grep -oE '`Agents[A-Za-z0-9]+`' "$rigPackage/$1" \
		| tr -d '`' | LC_ALL=C sort -u
}

## `present` or `missing`, for a path the check would cite.
rigAnswerFor(){ ## relative path
	if [ -e "$rigPackage/$1" ] ; then printf 'present' ; else printf 'missing' ; fi
}

## `in-range`, `out-of-range` or `no-file`, for a cited path and line.
rigInRange(){ ## relative path, line number
	local count
	count="$( rigLineCount "$1" )"
	[ "$count" -gt 0 ] || { printf 'no-file' ; return 0 ; }
	[ "$2" -le "$count" ] && printf 'in-range' || printf 'out-of-range'
}

## --- 1 and 2: the path probe answers both ways ---
printf '%s\n' '## the path probe, both directions'
rigAssert "control: a path the tree holds reads present" \
	"$( rigAnswerFor sh-lib/harness/AgentsHarnessRun.decl.include )" "present"
rigAssert "a path the tree does not hold reads missing" \
	"$( rigAnswerFor sh-lib/harness/NoSuchFileAtAll.include )" "missing"

## --- 3 and 4: the line-range probe answers both ways ---
printf '%s\n' '## the line-range probe, both directions'
rigAssert "control: a line inside its file reads in range" \
	"$( rigInRange sh-lib/harness/AgentsHarnessRun.decl.include 757 )" "in-range"
rigAssert "a line past its file's end reads out of range" \
	"$( rigInRange sh-lib/harness/AgentsHarnessRun.decl.include 999999 )" "out-of-range"

## --- 5 and 6: the symbol-span probe answers both ways, before any page is read through it ---
printf '%s\n' '## the symbol-span probe, both directions'
rigAssert "control: a line inside its symbol's span reads inside" \
	"$( rigInspan sh-lib/session/AgentsTools.SessionTranscript.decl.include AgentsToolsSessionTranscriptReplyFloor 545 )" "inside"
rigAssert "a line outside its symbol's span reads outside" \
	"$( rigInspan sh-lib/session/AgentsTools.SessionTranscript.decl.include AgentsToolsSessionTranscriptReplyFloor 789 )" "outside"
rigAssert "a file defining no such symbol reads no-symbol" \
	"$( rigInspan sh-lib/session/AgentsTools.SessionChat.decl.include AgentsToolsSessionTranscriptReplyFloor 545 )" "no-symbol"

## --- 5 to 11: every page, and every citation of it ---
rigTreeFiles > /dev/null
for rigPage in $rigPages ; do
	printf '## %s\n' "$rigPage"
	rigAssert "the page is present" "$( rigPathPresent "$rigPage" && printf 'yes' || printf 'no' )" "yes"
	[ -f "$rigPackage/$rigPage" ] || continue

	rigMissing=""
	for rigRow in $( rigCitations "$rigPage" | LC_ALL=C tr ' ' ':' ) ; do
		rigPath="${rigRow#*:C:}" ; rigPath="${rigPath%:*}"
		rigPathPresent "$rigPath" || rigMissing="$rigMissing $rigPath"
	done
	rigAssert "every path citation is present" "${rigMissing:-none}" "none"

	rigOut=""
	for rigRow in $( rigCitations "$rigPage" | LC_ALL=C tr ' ' ':' ) ; do
		rigPath="${rigRow#*:C:}" ; rigNumber="${rigPath##*:}" ; rigPath="${rigPath%:*}"
		[ "$( rigInRange "$rigPath" "$rigNumber" )" = "in-range" ] || rigOut="$rigOut $rigPath:$rigNumber"
	done
	rigAssert "every line citation, bare continuation included, is in range" "${rigOut:-none}" "none"

	rigBare=""
	for rigCited in $( rigBareCitations "$rigPage" ) ; do
		rigPath="$( rigNamed "${rigCited%%:*}" )"
		case "$( printf '%s' "$rigPath" | grep -c . )" in
			1) [ "$( rigInRange "$rigPath" "${rigCited##*:}" )" = "in-range" ] || rigBare="$rigBare $rigCited" ;;
			*) rigBare="$rigBare $rigCited" ;;
		esac
	done
	rigAssert "every bare citation names one file, and is in range there" "${rigBare:-none}" "none"

	rigGone=""
	rigPatterns=""
	for rigCited in $( rigFunctions "$rigPage" ) ; do rigPatterns="$rigPatterns -e $rigCited" ; done
	## One tree pass gives the names that are there, so each name is answered against it and none is assumed found.
	rigFound=""
	[ -z "$rigPatterns" ] || rigFound="$( LC_ALL=C grep -rhoF $rigPatterns "$rigPackage/sh-lib" "$rigPackage/sh-scripts" 2>/dev/null | LC_ALL=C sort -u )"
	for rigCited in $( rigFunctions "$rigPage" ) ; do
		printf '%s\n' "$rigFound" | grep -qxF -- "$rigCited" || rigGone="$rigGone $rigCited"
	done
	rigAssert "every function citation is found in the tree" "${rigGone:-none}" "none"

	## A line that names a symbol and cites a file defining it cites that symbol's own line first, and that line sits
	## inside the symbol's span, header and body: a citation drifted onto another function's code is what this arm holds.
	## The page is read once here and each span is measured once, so the arm costs no process a citation.
	rigSyms="$( rigSymbols "$rigPage" )"
	rigSpans=""
	rigAway=""
	for rigRow in $( rigFirstCitations "$rigPage" | LC_ALL=C tr ' ' ':' ) ; do
		rigAt="${rigRow%%:C:*}" ; rigPath="${rigRow#*:C:}" ; rigNumber="${rigPath##*:}" ; rigPath="${rigPath%:*}"
		for rigSym in $( printf '%s\n' "$rigSyms" | awk -F'[ :]' -v atLine="$rigAt" '$1 == atLine && $2 == "S" { print $3 ; }' ) ; do
			rigSpanNow="${rigSpans##* $rigPath|$rigSym=}"
			[ "$rigSpanNow" = "$rigSpans" ] && rigSpanNow=""
			rigSpanNow="${rigSpanNow%% *}"
			if [ -z "$rigSpanNow" ] ; then
				rigSpanNow="$( rigSpan "$rigPath" "$rigSym" )"
				rigSpans="$rigSpans $rigPath|$rigSym=${rigSpanNow:-none} "
				[ -n "$rigSpanNow" ] || rigSpanNow=none
			fi
			[ "$rigSpanNow" = none ] && continue
			if [ "$rigNumber" -lt "${rigSpanNow% *}" ] || [ "$rigNumber" -gt "${rigSpanNow#* }" ] ; then
				rigAway="$rigAway $rigSym@$rigPath:$rigNumber"
			fi
		done
	done
	rigAssert "every named symbol's citation sits inside that symbol" "${rigAway:-none}" "none"
done

printf '\n# assertions: %s passed, %s failed\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" -eq 0 ] || { printf 'RESULT: FAIL (%s passed, %s failed)\n' "$rigPassCount" "$rigFailCount" ; exit 1 ; }
printf 'RESULT: PASS (%s assertions)\n' "$rigPassCount"
