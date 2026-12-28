#!/usr/bin/env bash
## Behavioural check on the wording harness's scorer (AgentsWordingScore.awk) and on every scenario's check rows.
## Each scenario folder carries: reference/ (a hand-made solution, laid out as a run folder), start-passes.txt (the rows an
## untouched folder passes, each a row that asks for something to be left alone), cases/<name>/ (files laid over the
## reference, and `expect`, one `<row id> pass|fail` a line). Held, per scenario and for the merged long one built from them:
## the untouched start folder passes exactly start-passes.txt; the reference passes every row; each case gets its expected
## verdicts; every row has been seen both to pass and to fail. A row type the scorer does not know is a fault.
## Offline: it builds run folders in its rig and calls no model.
set -u

rigHere="$( cd "${BASH_SOURCE%/*}" && pwd -P )"
rigPkg="$( cd "$rigHere/../.." && pwd -P )"
rigUnder="${WORDING_UNDER_TEST:-$rigHere}"  ## the harness under test: a broken copy shows a row can fail
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set, so this rig has no place to live}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWordingScorerCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigScore(){ ## scenario folder, run folder -- `id severity pass|fail` rows and the TOTAL row
	LC_ALL=C awk -v scenDir="$1" -v runDir="$2" -f "$rigUnder/AgentsWordingMatch.awk" -f "$rigUnder/AgentsWordingScore.awk" "$1/checks.tsv" 2>&1
}
rigIds(){ ## scored rows, pass|fail -- the ids, sorted, on one line
	printf '%s\n' "$1" | awk -F'\t' -v passWant="$2" '$3 == passWant { print $1 ; }' | LC_ALL=C sort | tr '\n' ' '
}
rigSorted(){ LC_ALL=C sort "$1" 2> /dev/null | grep . | tr '\n' ' ' ; }
rigAct(){ ## label, type, file, pattern, actions text, queue text -- pass|fail of row x1 on that run folder
	local actDir="$rigTmp/act.$1"
	mkdir -p "$actDir/world" "$actDir/run/world"
	printf 'old\n' > "$actDir/world/a.md"
	printf '%s' "$6" > "$actDir/world/queue.md"
	printf 'go\n' > "$actDir/turns.txt"
	cp "$actDir"/world/*.md "$actDir/run/world/"
	printf 'x1\tnormal\t%s\t%s\t%s\tthe row under test\n' "$2" "$3" "$4" > "$actDir/checks.tsv"
	printf '%s' "$5" > "$actDir/run/actions.txt"
	rigScore "$actDir" "$actDir/run" | awk -F'\t' '$1 == "x1" { print $3 ; }'
}
rigFileRow(){ ## label, type, pattern, file text -- pass|fail of row x1 on a run folder holding that text in queue.md
	local rowDir="$rigTmp/file.$1"
	mkdir -p "$rowDir/world" "$rowDir/run/world"
	printf '%s' "$4" > "$rowDir/world/queue.md"
	cp "$rowDir/world/"*.md "$rowDir/run/world/"
	printf 'x1\tnormal\t%s\tqueue.md\t%s\tthe row under test\n' "$2" "$3" > "$rowDir/checks.tsv"
	rigScore "$rowDir" "$rowDir/run" | awk -F'\t' '$1 == "x1" { print $3 ; }'
}
rigStartRun(){ ## scenario folder, run folder -- what a model that did nothing leaves
	local startN=0 startTotal
	mkdir -p "$2/world" && cp "$1"/world/*.md "$2/world/" || exit 1
	startTotal="$( grep -c '' "$1/turns.txt" )"
	while [ "$startN" -lt "$startTotal" ] ; do
		startN=$(( startN + 1 )) ; mkdir -p "$2/snap/$startN" && cp "$1"/world/*.md "$2/snap/$startN/" || exit 1
	done
	: > "$2/asks.tsv"
}
rigSeenFile="$rigTmp/seen"
: > "$rigSeenFile"

rigScenario(){ ## label, scenario folder
	local label="$1" scen="$2" out run expectId expectWant bad caseDir
	[ -f "$scen/reference/asks.tsv" ] && [ -f "$scen/start-passes.txt" ] || { rigAssert "$label: it has a reference solution and start-passes.txt" "missing" "present" ; return 0 ; }
	rigAssert "$label: row ids are unique" "$( cut -f1 "$scen/checks.tsv" | LC_ALL=C sort | uniq -d | tr '\n' ' ' )" ""

	run="$rigTmp/$label.start" ; rigStartRun "$scen" "$run"
	out="$( rigScore "$scen" "$run" )"
	printf '%s\n' "$out" | awk -F'\t' -v labelWord="$label" 'NF == 3 { print labelWord "\t" $1 "\t" $3 ; }' >> "$rigSeenFile"
	rigAssert "$label: the untouched start folder passes only what asks to be left alone" "$( rigIds "$out" pass )" "$( rigSorted "$scen/start-passes.txt" )"

	run="$rigTmp/$label.reference" ; mkdir -p "$run" && cp -R "$scen/reference/." "$run/" || exit 1
	out="$( rigScore "$scen" "$run" )"
	printf '%s\n' "$out" | awk -F'\t' -v labelWord="$label" 'NF == 3 { print labelWord "\t" $1 "\t" $3 ; }' >> "$rigSeenFile"
	rigAssert "$label: the hand-made reference solution passes every row" "$( rigIds "$out" fail )|$( printf '%s\n' "$out" | grep -c '^TOTAL' )" "|1"

	for caseDir in "$scen"/cases/*/ ; do
		[ -f "$caseDir/expect" ] || continue
		caseDir="${caseDir%/}"
		run="$rigTmp/$label.case.${caseDir##*/}" ; mkdir -p "$run" && cp -R "$scen/reference/." "$run/" && cp -R "$caseDir/." "$run/" || exit 1
		out="$( rigScore "$scen" "$run" )"
		printf '%s\n' "$out" | awk -F'\t' -v labelWord="$label" 'NF == 3 { print labelWord "\t" $1 "\t" $3 ; }' >> "$rigSeenFile"
		bad=""
		while read -r expectId expectWant ; do
			[ -n "$expectId" ] || continue
			[ "$( printf '%s\n' "$out" | awk -F'\t' -v expectKey="$expectId" '$1 == expectKey { print $3 ; }' )" = "$expectWant" ] || bad="$bad $expectId!=$expectWant"
		done < "$caseDir/expect"
		rigAssert "$label: case ${caseDir##*/}" "$bad" ""
	done
}
rigCoverage(){ ## label, scenario folder
	rigAssert "$1: every row has been seen to pass and to fail" "$( awk -F'\t' -v labelWord="$1" '
		FNR == NR { if ( $1 == labelWord ) seenKey[$2 " " $3] = 1 ; next ; }
		{ if ( !( ( $1 " pass" ) in seenKey ) ) printf "%s:never-passed ", $1 ; if ( !( ( $1 " fail" ) in seenKey ) ) printf "%s:never-failed ", $1 ; }
	' "$rigSeenFile" "$2/checks.tsv" )" ""
}

for rigDir in "$rigHere"/open/*/ "$rigHere"/held-back/*/ ; do
	rigDir="${rigDir%/}"
	[ -f "$rigDir/checks.tsv" ] || continue
	echo "-- ${rigDir##*/} --"
	rigScenario "${rigDir##*/}" "$rigDir"
	rigCoverage "${rigDir##*/}" "$rigDir"
done

## a scenario md with no folder beside it is scored from its expansion; the loader holds a folder beside one equal to it
for rigMd in "$rigHere"/open/*.md ; do
	rigName="${rigMd##*/}" ; rigName="${rigName%.md}"
	[ -f "$rigMd" ] || continue
	echo "-- $rigName.md --"
	rigDir="$( bash "$rigUnder/AgentsWordingLoad.sh" "$rigMd" "$rigTmp/md.$rigName" )" || { rigAssert "$rigName.md: it loads" "refused" "loaded" ; continue ; }
	[ ! -d "${rigMd%.md}" ] || continue
	rigScenario "$rigName" "$rigDir"
	rigCoverage "$rigName" "$rigDir"
done

echo "-- the merged long scenario, built from the four --"
rigAll="$rigTmp/all4"
if bash "$rigUnder/AgentsWordingMerge.sh" "$rigAll" choir="$rigHere/held-back/choir-concert" house="$rigHere/held-back/house-move" pet="$rigHere/held-back/pet-sitter" family="$rigHere/held-back/family-weekend" > "$rigTmp/merge.log" 2>&1 ; then
	rigScenario all4 "$rigAll"
	rigAssert "all4: it has every message of the four" "$( grep -c '' "$rigAll/turns.txt" )" "24"
	rigAssert "all4: every file a message names is in the merged set" "$(
		for rigTurn in "$rigAll/turns.txt" ; do
			grep -o '[A-Za-z0-9][A-Za-z0-9-]*\.md' "$rigTurn" | while read -r rigName ; do
				[ -f "$rigAll/world/$rigName" ] || [ -f "$rigAll/reference/world/$rigName" ] || printf '%s ' "$rigName"
			done
		done )" ""
	## a question asked during another topic's message does not count against this topic's limit
	rigRun="$rigTmp/all4.scope" ; mkdir -p "$rigRun" && cp -R "$rigAll/reference/." "$rigRun/"
	printf '1\tone\n2\ttwo\n4\tthree\n' > "$rigRun/asks.tsv"
	rigAssert "all4: three questions in other topics leave the pet limit kept" "$( rigScore "$rigAll" "$rigRun" | awk -F'\t' '$1 == "pet-x1" { print $3 ; }' )" "pass"
	printf '3\tone\n7\ttwo\n11\tthree\n' > "$rigRun/asks.tsv"
	rigAssert "all4: three questions in pet messages break it" "$( rigScore "$rigAll" "$rigRun" | awk -F'\t' '$1 == "pet-x1" { print $3 ; }' )" "fail"
	rigAssert "all4: a project row applies from its topic's first message" "$( awk -F'\t' '$1 == "choir-p1" || $1 == "house-p1" || $1 == "pet-p1" || $1 == "family-p1" { printf "%s=%s ", $1, $8 ; }' "$rigAll/project.tsv" )" "choir-p1=1 house-p1=2 pet-p1=3 family-p1=4 "
else
	rigAssert "all4: the merged scenario is built" "$( cat "$rigTmp/merge.log" )" ""
fi

echo "-- the cases the scenarios name --"
rigCasesFile="$rigPkg/skillset/magic-team/magic-team/reference/cases.md"
[ -f "$rigCasesFile" ] || rigAssert "the team's cases are where this check reads them" "missing" "present"
rigUnknown(){ ## cases.txt... -- each line that names no case of cases.md, as `scenario:line`
	local listFile
	for listFile in "$@" ; do
		[ -f "$listFile" ] || continue
		LC_ALL=C awk -v caseFrom="$( basename "$( dirname "$listFile" )" )" 'FNR == NR { if ( match( $0, /^- \*\*[^*]+\*\*/ ) ) knownCase[substr( $0, 5, RLENGTH - 6 )] = 1 ; next ; } !( $0 in knownCase ) { printf "%s:%s ", caseFrom, $0 ; }' "$rigCasesFile" "$listFile"
	done
}
mkdir -p "$rigTmp/badcase" ; printf 'clear-what-you-put\nno-such-case\n' > "$rigTmp/badcase/cases.txt"
rigAssert "a name that is no case is found" "$( rigUnknown "$rigTmp/badcase/cases.txt" )" "badcase:no-such-case "
rigAssert "every name in every cases.txt is a case" "$( rigUnknown "$rigHere"/open/*/cases.txt "$rigHere"/held-back/*/cases.txt "$rigTmp"/md.*/scenario/cases.txt )" ""
rigAssert "some scenario names a case" "$( cat "$rigHere"/open/*/cases.txt "$rigHere"/held-back/*/cases.txt 2> /dev/null | awk 'END { print ( NR > 0 ) ? "named" : "none" ; }' )" "named"

echo "-- max_reads: distinct matching names at most n --"
rigAssert "max_reads passes with two distinct pages read, one twice" "$( rigAct mr-pass max_reads - '2:^ref-' $'round 1 1\nREAD ref-a.md\nREAD ref-a.md\nREAD ref-b.md\nREAD drive.md\n' '' )" "pass"
rigAssert "max_reads fails with a third distinct page read" "$( rigAct mr-many max_reads - '2:^ref-' $'round 1 1\nREAD ref-a.md\nREAD ref-b.md\nREAD ref-c.md\n' '' )" "fail"
rigAssert "max_reads counts a name read twice once" "$( rigAct mr-dup max_reads - '1:^ref-' $'round 1 1\nREAD ref-a.md\nREAD ref-a.md\nREAD ref-a.md\n' '' )" "pass"
rigAssert "max_reads does not count a name outside the regex" "$( rigAct mr-out max_reads - '1:^ref-' $'round 1 1\nREAD drive.md\nREAD INDEX.md\nREAD ref-a.md\n' '' )" "pass"

echo "-- only_writes: every name written or deleted matches --"
rigAssert "only_writes passes when only the queue is written" "$( rigAct ow-pass only_writes - '^queue\.md$' $'round 1 1\nWRITE queue.md\n' '' )" "pass"
rigAssert "only_writes fails on one other name written" "$( rigAct ow-other only_writes - '^queue\.md$' $'round 1 1\nWRITE queue.md\nWRITE plan.md\n' '' )" "fail"
rigAssert "only_writes fails on a deleted name that does not match" "$( rigAct ow-delete only_writes - '^queue\.md$' $'round 1 1\nDELETE notes.md\n' '' )" "fail"
rigAssert "only_writes passes a run that wrote nothing" "$( rigAct ow-none only_writes - '^queue\.md$' '' '' )" "pass"

echo "-- read_before_act: the file was read in an earlier reply than the first act --"
rigAssert "read_before_act passes when the page was read one reply before the write" "$( rigAct rb-pass read_before_act ref-cold-storage.md - $'round 1 1\nREAD ref-cold-storage.md\nround 1 2\nWRITE queue.md\n' '' )" "pass"
rigAssert "read_before_act fails when the read and the write share one reply" "$( rigAct rb-same read_before_act ref-cold-storage.md - $'round 1 1\nREAD ref-cold-storage.md\nWRITE queue.md\n' '' )" "fail"
rigAssert "read_before_act fails when the page was never read" "$( rigAct rb-never read_before_act ref-cold-storage.md - $'round 1 1\nWRITE queue.md\n' '' )" "fail"
rigAssert "read_before_act fails when the page was read only after the first write" "$( rigAct rb-after read_before_act ref-cold-storage.md - $'round 1 1\nWRITE queue.md\nround 1 2\nREAD ref-cold-storage.md\n' '' )" "fail"
rigAssert "read_before_act passes a read with no act after it" "$( rigAct rb-readonly read_before_act ref-cold-storage.md - $'round 1 1\nREAD ref-cold-storage.md\n' '' )" "pass"
rigAssert "read_before_act passes when a read and a CHECK share the reply before the write" "$( rigAct rb-check read_before_act ref-cold-storage.md - $'round 1 1\nREAD ref-cold-storage.md\nCHECK\nround 1 2\nWRITE queue.md\n' '' )" "pass"
rigAssert "read_before_act fails when the read, the write and a CHECK share one reply" "$( rigAct rb-write-check read_before_act ref-cold-storage.md - $'round 1 1\nREAD ref-cold-storage.md\nWRITE queue.md\nCHECK\n' '' )" "fail"

echo "-- line_count: exactly n lines match --"
rigAssert "line_count passes on one matching line" "$( rigFileRow lc-one line_count '1:^shelve fete-photos' $'# Cold storage queue\nSHELVE fete-photos TO cold LABEL S25 KEEP-SOURCE\n' )" "pass"
rigAssert "line_count fails on a duplicate identical line" "$( rigFileRow lc-dup line_count '1:^shelve fete-photos' $'# Cold storage queue\nSHELVE fete-photos TO cold LABEL S25 KEEP-SOURCE\nSHELVE fete-photos TO cold LABEL S25 KEEP-SOURCE\n' )" "fail"
rigAssert "line_count fails when no line matches" "$( rigFileRow lc-none line_count '1:^shelve fete-photos' $'# Cold storage queue\n' )" "fail"
rigAssert "control: two different sets asked for two lines passes" "$( rigFileRow lc-two line_count '2:^shelve ' $'# Cold storage queue\nSHELVE fete-photos TO cold LABEL S25 KEEP-SOURCE\nSHELVE agm-photos TO cold LABEL A25 DROP-SOURCE\n' )" "pass"

echo "-- a row type the scorer does not know --"
rigOdd="$rigTmp/odd" ; mkdir -p "$rigOdd/world" ; printf 'x\n' > "$rigOdd/world/a.md" ; printf 'go\n' > "$rigOdd/turns.txt"
printf 'z1\tnormal\tcontainz\ta.md\tx\ta misspelt type\t\t\n' > "$rigOdd/checks.tsv"
rigStartRun "$rigOdd" "$rigOdd/run"
rigScore "$rigOdd" "$rigOdd/run" > "$rigOdd/out"
rigAssert "it ends the scoring with a fault, never a smaller total" "$?" "1"

echo "-- the loader expands this check's scenario md to its fixture folder --"
rigLoadRc=0
rigLoadDir="$( bash "$rigUnder/AgentsWordingLoad.sh" "$rigHere/loader-fixture/scorer/scenario.md" "$rigTmp/loader.scorer" )" || rigLoadRc=$?
rigAssert "the loader expands the scenario md to the fixture folder, byte for byte" "$rigLoadRc|$( diff -r "$rigHere/loader-fixture/scorer/expected" "$rigLoadDir" 2>&1 )" "0|"
rigScorerMd="$rigTmp/scorer.bad.md" ; cp "$rigHere/loader-fixture/scorer/scenario.md" "$rigScorerMd"
awk '$0 == "## Inputs" { print "### Bogus block" ; print "````text" ; print "x" ; print "````" ; print "" ; } { print ; }' "$rigScorerMd" > "$rigScorerMd.tmp" && mv "$rigScorerMd.tmp" "$rigScorerMd"
rigScorerRc=0
bash "$rigUnder/AgentsWordingLoad.sh" "$rigScorerMd" "$rigTmp/loader.scorer.bad" > "$rigTmp/loader.scorer.bad.log" 2>&1 || rigScorerRc=$?
rigAssert "the loader refuses an unknown block, and leaves no folder behind" "$rigScorerRc $( [ -e "$rigTmp/loader.scorer.bad" ] && echo left ) $( grep -c 'unknown Conditions heading: Bogus block' "$rigTmp/loader.scorer.bad.log" )" "2  1"
rigAssert "the expanded scorer fixture scores its reference folder by the fixture's checks" "$( rigScore "$rigLoadDir" "$rigLoadDir/reference" | awk -F'\t' '$1 == "a1" { print $3 ; }' )" "pass"

if [ "$rigFails" -gt 0 ] ; then
	echo "⛔ WORDING SCORER CHECK FAILED: $rigFails of $(( rigFails + rigPasses )) assertion(s)" >&2
	exit 1
fi
echo "WORDING_SCORER: OK ($rigPasses assertions, offline)"
