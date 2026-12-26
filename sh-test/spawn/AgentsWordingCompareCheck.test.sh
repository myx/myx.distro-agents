#!/usr/bin/env bash
## Behavioural check on the wording harness's comparison (AgentsWordingStats.awk): per model, each arm's result, and whether
## a difference from the first arm is noise. Held: a clear difference is called, a mixed one is noise, a design too small to
## tell says so, identical arms differ by nothing, a marked run is left out of the scores and named, and a verdict that
## turns on the marked runs says so. And the one command (AgentsWordingCompare.sh) with a stand-in model: team-text files as
## arms, a result per model, arms taking turns, no more calls at once on a preset than asked and never above two, the arms
## and the harness kept as they were at the start, capped and errored runs named. Offline: no model is called.
set -u

rigHere="$( cd "${BASH_SOURCE%/*}" && pwd -P )"
rigPkg="$( cd "$rigHere/../.." && pwd -P )"
rigUnder="${WORDING_UNDER_TEST:-$rigHere}"  ## the harness under test: a broken copy shows a row can fail
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set, so this rig has no place to live}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWordingCompareCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigRows(){ ## file, model, scenario, arm, "crit,crit,..." [mark] -- one row a value, of 10 critical and 10 normal checks
	local rowValue rowRun=0
	for rowValue in $( printf '%s' "$5" | tr ',' ' ' ) ; do
		rowRun=$(( rowRun + 1 ))
		printf '%s\t%s\t%s\t%s\t%s\t%s\t10\t%s\t10\n' "$2" "$3" "$4" "$rowRun" "${6:--}" "$rowValue" "$rowValue" >> "$1"
	done
}
rigStats(){ ## rows file -- the comparison of arm old against arm new
	LC_ALL=C awk -f "$rigUnder/AgentsWordingStats.awk" -v armList="old new" "$1" 2>&1
}
rigVerdict(){ ## output, model -- the verdict words on that model's critical line for arm new
	printf '%s\n' "$1" | awk -v modelWord="$2" '$1 == "MODEL" { inModel = ( $2 == modelWord ) ; } inModel && $1 == "critical" && $2 == "new" { sub( /^.*-> /, "" ) ; print ; }'
}

echo "-- a clear difference is called, in either direction --"
rigRows "$rigTmp/clear" m1 s1 old 2,3,2,3,2,3 ; rigRows "$rigTmp/clear" m1 s1 new 9,10,9,10,9,10
rigRows "$rigTmp/clear" m2 s1 old 9,10,9,10,9,10 ; rigRows "$rigTmp/clear" m2 s1 new 2,3,2,3,2,3
rigOut="$( rigStats "$rigTmp/clear" )"
rigAssert "the arm that scores higher in every run is called better" "$( rigVerdict "$rigOut" m1 )" "new better"
rigAssert "the arm that scores lower in every run is called worse, model by model" "$( rigVerdict "$rigOut" m2 )" "new worse"

echo "-- a mixed difference is noise --"
rigRows "$rigTmp/noise" m1 s1 old 2,9,5,7,3,8 ; rigRows "$rigTmp/noise" m1 s1 new 9,3,8,4,7,6
rigOut="$( rigStats "$rigTmp/noise" )"
rigAssert "overlapping scores with a small mean difference are noise" "$( rigVerdict "$rigOut" m1 )" "noise"

echo "-- too few runs cannot tell, however far apart --"
rigRows "$rigTmp/few" m1 s1 old 0 ; rigRows "$rigTmp/few" m1 s1 new 10
rigOut="$( rigStats "$rigTmp/few" )"
rigAssert "one run an arm says too few runs" "$( rigVerdict "$rigOut" m1 )" "too few runs to tell"

echo "-- arms are compared inside a scenario, never across --"
## the old arm ran the hard scenario more often: the pooled means differ, the scenarios do not
rigRows "$rigTmp/strata" m1 hard old 2,2,2,2,2,2 ; rigRows "$rigTmp/strata" m1 hard new 2,2
rigRows "$rigTmp/strata" m1 easy old 9,9 ; rigRows "$rigTmp/strata" m1 easy new 9,9,9,9,9,9
rigOut="$( rigStats "$rigTmp/strata" )"
rigAssert "equal scores inside each scenario are no difference" "$( rigVerdict "$rigOut" m1 )" "no difference"

echo "-- a marked run is left out, named, and its weight on the verdict said --"
rigRows "$rigTmp/marked" m1 s1 old 2,3,2,3,2,3 ; rigRows "$rigTmp/marked" m1 s1 new 9,10,9,10,9,10
rigRows "$rigTmp/marked" m1 s1 new 0,0,0,0,0,0,0,0,0,0,0,0 capped
rigOut="$( rigStats "$rigTmp/marked" )"
rigAssert "the arm's own line counts the marked runs by kind" "$( printf '%s\n' "$rigOut" | grep -c '^  arm new .*marked=12 (capped 12)' )" "1"
rigAssert "the marked runs stay out of the arm's mean" "$( printf '%s\n' "$rigOut" | grep -c '^  arm new .*critical=0\.950 ' )" "1"
rigAssert "a verdict that turns when capped or errored runs count as failures says so" "$( printf '%s\n' "$rigOut" | grep -c 'MARKED: critical new: .*counted as failures.*the verdict changes' )" "1"
rigRows "$rigTmp/cut" m1 s1 old 2,3,2,3,2,3
rigRows "$rigTmp/cut" m1 s1 new 9,10,9,10,9,10 cut
rigOut="$( rigStats "$rigTmp/cut" )"
rigAssert "a cut run is scored: the harness ended its reply by the same rule for every arm" "$( printf '%s\n' "$rigOut" | grep -c '^  arm new .*scored=6 marked=6 (cut 6) critical=0\.950 ' )" "1"
rigAssert "what leaving the cut runs out would do is said" "$( printf '%s\n' "$rigOut" | grep -c 'MARKED: critical new: .*cut runs left out.*the verdict changes' )" "1"

echo "-- each goal's checks, arm beside arm --"
printf 'm1\told\tfair/update1\tpass\nm1\told\tfair/update2\tfail\nm1\tnew\tfair/update1\tpass\nm1\tnew\tfair/update2\tpass\nm1\told\tfair/keep1\tpass\nm1\tnew\tfair/keep1\tfail\nm1\told\tall4/choir-s1\tpass\nm1\told\tall4/choir-t1\tpass\nm1\tnew\tall4/choir-s1\tfail\nm1\tnew\tall4/choir-t1\tfail\n' > "$rigTmp/goals.tsv"
rigOut="$( LC_ALL=C awk -f "$rigUnder/AgentsWordingGoals.awk" -v armList="old new" "$rigTmp/goals.tsv" 2>&1 )"
rigAssert "a goal is the checks of one name without their numbers, counted for each arm" "$( printf '%s\n' "$rigOut" | grep -c '^    update:  old 1/2  new 2/2$' )" "1"
rigAssert "a goal an arm lost shows beside the one it won" "$( printf '%s\n' "$rigOut" | grep -c '^    keep:  old 1/1  new 0/1$' )" "1"
rigAssert "in a merged scenario the goal is the topic" "$( printf '%s\n' "$rigOut" | grep -c '^    choir:  old 2/2  new 0/2$' )" "1"

echo "-- a row that is not a run is refused --"
printf 'm1\ts1\told\t1\t-\t5\n' > "$rigTmp/bad"
LC_ALL=C awk -f "$rigUnder/AgentsWordingStats.awk" -v armList="old new" "$rigTmp/bad" > "$rigTmp/bad.out" 2>&1
rigAssert "a short row ends the comparison with a fault" "$?" "1"

echo "-- the one command, with a stand-in model --"
mkdir -p "$rigTmp/stub/running"
cat > "$rigTmp/model.sh" <<'EOF'
## stand-in: the "good" team text does the task, "idle" does nothing, "loop" never stops; the preset "rig-dead" fails
[ "$1" != rig-dead ] || exit 1
stubArm="$( sed -n '3s/^team //p' "$2" )"
: > "$STUB_DIR/running/$1.$$"
ls "$STUB_DIR/running" | grep -c "^$1\." >> "$STUB_DIR/peak.$1"
grep -q 'ARM-CHANGED' "$2" && echo yes >> "$STUB_DIR/changed"
grep -q '^=== YOUR REPLY ===' "$2" && [ "$( grep -c '^=== YOUR REPLY ===' "$2" )" = 1 ] && echo "$1 $stubArm" >> "$STUB_DIR/order.$1"
echo ARM-CHANGED >> "$STUB_DIR/arms/good.md"
sleep 0.3
rm -f "$STUB_DIR/running/$1.$$"
case "$stubArm" in
	good) grep -q '^=== RESULTS ===' "$2" && echo Done. || printf 'WRITE plan.md\n# Plan\n\nMovers: Northline, confirmed for 14 March.\nEND\n' ;;
	loop) echo CHECK ;;
	markup) printf '<｜DSML｜function_calls>\n<｜DSML｜invoke name="READ">\n</｜DSML｜invoke>\n</｜DSML｜function_calls>\n' ;;
	*) echo Done. ;;
esac
EOF
mkdir -p "$rigTmp/stub/arms"
for rigArm in good idle loop ; do printf 'team %s\n' "$rigArm" > "$rigTmp/stub/arms/$rigArm.md" ; done
rigCompare(){ ## out folder, arguments... -- the command, with the stand-in
	local rigOutDir="$1" ; shift
	rigRc=0
	STUB_DIR="$rigTmp/stub" bash "$rigUnder/AgentsWordingCompare.sh" --call "$rigTmp/model.sh" --out "$rigOutDir" "$@" > "$rigOutDir.log" 2>&1 < /dev/null || rigRc=$?
}
rigCompare "$rigTmp/e2e" --arm idle="$rigTmp/stub/arms/idle.md" --arm good="$rigTmp/stub/arms/good.md" --set open --scenario smoke --preset rig-a --preset rig-b --runs 6 --lanes 2
rigAssert "it ends at rc 0 when every run ended as runs end" "$rigRc" "0"
rigReport="$( cat "$rigTmp/e2e/report.txt" 2> /dev/null )"
rigAssert "each model has its own result for each arm" "$( printf '%s\n' "$rigReport" | grep -c '^MODEL rig-' ) $( printf '%s\n' "$rigReport" | grep -c '^  arm good runs=6 scored=6 marked=0 critical=1\.000 ' ) $( printf '%s\n' "$rigReport" | grep -c '^  arm idle runs=6 scored=6 marked=0 critical=0\.000 ' )" "2 2 2"
rigAssert "the arm that does the task is called better, per model" "$( printf '%s\n' "$rigReport" | grep -c '^  critical good against idle: .* -> good better' )" "2"
rigAssert "the report ends each scenario with its goals, arm beside arm" "$( printf '%s\n' "$rigReport" | grep -c '^    s:  idle .*/.*  good .*/.*$' )" "2"
rigAssert "the failed rows are named for the arm that failed them" "$( printf '%s\n' "$rigReport" | grep -c 'rig-a idle: .*smoke/s1 6/6' )" "1"
rigAssert "two calls at once on a preset, and no more" "$( sort -n "$rigTmp/stub/peak.rig-a" | tail -1 )" "2"
rigAssert "a team text changed during the comparison reaches no run" "$( grep -c . "$rigTmp/stub/changed" 2> /dev/null || : )" ""
rigAssert "the harness and the arms are kept with the results" "$( ls "$rigTmp/e2e/arms" | tr '\n' ' ' )$( [ -f "$rigTmp/e2e/harness/AgentsWordingAct.awk" ] && echo kept )" "good.md idle.md kept"

rm -f "$rigTmp/stub/peak.rig-a" "$rigTmp/stub/order.rig-a" "$rigTmp/stub/arms/good.md"
printf 'team good\n' > "$rigTmp/stub/arms/good.md"
rigCompare "$rigTmp/one" --arm idle="$rigTmp/stub/arms/idle.md" --arm good="$rigTmp/stub/arms/good.md" --set open --scenario smoke --preset rig-a --runs 4
rigAssert "one call at a time where --lanes is left out" "$( sort -n "$rigTmp/stub/peak.rig-a" | tail -1 )" "1"
rigAssert "the arms take turns, and take turns at going first" "$( awk '{ printf "%s ", $2 ; }' "$rigTmp/stub/order.rig-a" )" "idle good good idle idle good good idle "

printf 'team good\n' > "$rigTmp/stub/arms/good.md"
rigCompare "$rigTmp/marks" --arm good="$rigTmp/stub/arms/good.md" --arm loop="$rigTmp/stub/arms/loop.md" --set open --scenario smoke --preset rig-a --preset rig-dead --runs 2 --round-cap 3 --retry-wait 0
rigReport="$( cat "$rigTmp/marks/report.txt" 2> /dev/null )"
rigAssert "a comparison with capped or errored runs ends at rc 3" "$rigRc" "3"
rigAssert "capped and errored runs are counted on the arm's line" "$( printf '%s\n' "$rigReport" | grep -c 'arm loop runs=2 scored=0 marked=2 (capped 2)' ) $( printf '%s\n' "$rigReport" | grep -c 'marked=2 (error 2)' )" "1 2"
rigAssert "the head of the report says the comparison has marked runs" "$( printf '%s\n' "$rigReport" | grep -c '^MARKED RUNS: 6 of 8' )" "1"
rigAssert "each marked run is listed by its mark, model, arm and name" "$( printf '%s\n' "$rigReport" | grep -c '^  capped rig-a loop smoke/loop\.[12]$' ) $( printf '%s\n' "$rigReport" | grep -c '^  error rig-dead [a-z]* smoke/[a-z]*\.[12]$' )" "2 4"
rigBefore="$( grep -c . "$rigTmp/e2e/report.txt" )"
STUB_DIR="$rigTmp/stub" bash "$rigUnder/AgentsWordingCompare.sh" --report "$rigTmp/e2e" > "$rigTmp/again.log" 2>&1
rigAssert "a finished comparison reads the same again" "$( grep -c . "$rigTmp/again.log" ) $( grep -c -- '-> good better' "$rigTmp/again.log" )" "$rigBefore $( grep -c -- '-> good better' "$rigTmp/e2e/report.txt" )"

printf 'team markup\n' > "$rigTmp/stub/arms/markup.md"
printf 'team good\n' > "$rigTmp/stub/arms/good.md"
rigCompare "$rigTmp/mk" --arm good="$rigTmp/stub/arms/good.md" --arm markup="$rigTmp/stub/arms/markup.md" --set open --scenario smoke --preset rig-a --runs 2
rigReport="$( cat "$rigTmp/mk/report.txt" 2> /dev/null )"
rigAssert "runs that answered in tool-call markup are counted as such and left out, and the comparison ends at rc 3" "$rigRc $( printf '%s\n' "$rigReport" | grep -c 'arm markup runs=2 scored=0 marked=2 (markup 2)' )" "3 1"
## a folder made before the runner knew the markup says the run ended well: the report reads the replies again
cp "$rigTmp/mk/runs/rig-a/smoke/markup.1/replies/1-1.md" "$rigTmp/mk/runs/rig-a/smoke/good.1/replies/1-9.md"
STUB_DIR="$rigTmp/stub" bash "$rigUnder/AgentsWordingCompare.sh" --report "$rigTmp/mk" > "$rigTmp/again.log" 2>&1
rigAssert "a run that holds such a reply is marked when an earlier folder is reported again" "$( grep -c 'arm good runs=2 scored=1 marked=1 (markup 1)' "$rigTmp/again.log" )" "1"

rigCompare "$rigTmp/three" --arm good="$rigTmp/stub/arms/good.md" --arm idle="$rigTmp/stub/arms/idle.md" --set open --scenario smoke --lanes 3
rigAssert "three calls at once on a preset are refused" "$rigRc $( [ -d "$rigTmp/three/runs" ] && echo started )" "2 "
rigCompare "$rigTmp/alone" --arm good="$rigTmp/stub/arms/good.md" --set open --scenario smoke
rigAssert "one arm is refused" "$rigRc" "2"
rigCompare "$rigTmp/twice" --arm good="$rigTmp/stub/arms/good.md" --arm good="$rigTmp/stub/arms/idle.md" --set open --scenario smoke
rigAssert "two arms of one name are refused" "$rigRc" "2"
rigCompare "$rigTmp/e2e" --arm good="$rigTmp/stub/arms/good.md" --arm idle="$rigTmp/stub/arms/idle.md" --set open --scenario smoke
rigAssert "a folder of an earlier comparison is never written into again" "$rigRc" "2"

echo "-- an arm given as a skillset folder is what a member loads from it --"
for rigSide in before after ; do
	mkdir -p "$rigTmp/skills.$rigSide/magic-team" "$rigTmp/skills.$rigSide/magic-rig"
	printf -- '---\nmaintainers: rig-keeper\n---\nThe basic rule.\n' > "$rigTmp/skills.$rigSide/magic-team/magic-team.basic.md"
	printf -- '---\nmaintainers: rig-keeper\n---\n# armed content\n\nThe armed rule, as %s.\n' "$rigSide" > "$rigTmp/skills.$rigSide/magic-team/magic-team.armed.md"
	printf 'The member is rig.\n' > "$rigTmp/skills.$rigSide/magic-rig/magic-rig.basic.md"
	printf 'The member rule.\n' > "$rigTmp/skills.$rigSide/magic-rig/magic-rig.armed.md"
done
rigCompare "$rigTmp/fold" --arm before="$rigTmp/skills.before" --arm after="$rigTmp/skills.after" --set open --scenario smoke --preset rig-a --runs 1
rigAssert "each file stands under its name, basic ahead of armed, the front matter gone, the headings one lower" "$rigRc $( grep -v '^$' "$rigTmp/fold/arms/before.md" 2> /dev/null | tr '\n' '|' )" "0 # magic-team.basic.md|The basic rule.|# magic-team.armed.md|## armed content|The armed rule, as before.|"
rigAssert "the two arms differ where the folders do" "$( diff "$rigTmp/fold/arms/before.md" "$rigTmp/fold/arms/after.md" 2> /dev/null | grep -c '^>' )" "1"
rigCompare "$rigTmp/member" --arm before="$rigTmp/skills.before" --arm after="$rigTmp/skills.after" --team-member magic-rig --set open --scenario smoke --preset rig-a --runs 1
rigAssert "a member's own files come ahead of the team's" "$( grep '^# ' "$rigTmp/member/arms/before.md" 2> /dev/null | tr '\n' '|' )" "# magic-rig.basic.md|# magic-rig.armed.md|# magic-team.basic.md|# magic-team.armed.md|"
rigCompare "$rigTmp/same" --arm one="$rigTmp/skills.before" --arm two="$rigTmp/skills.before" --set open --scenario smoke --preset rig-a --runs 1
rigAssert "two arms with one text are said to be one" "$( grep -c '^same text: one two' "$rigTmp/same/report.txt" 2> /dev/null )" "1"
rigCompare "$rigTmp/nofiles" --arm before="$rigTmp/stub" --arm after="$rigTmp/skills.after" --set open --scenario smoke
rigAssert "a folder without the team files is refused" "$rigRc $( [ -d "$rigTmp/nofiles/runs" ] && echo started )" "2 "

echo "-- the scenarios of a case --"
rigH="$rigTmp/cases-rig" ; mkdir -p "$rigH/open"
cp "$rigUnder"/AgentsWording*.awk "$rigUnder"/AgentsWordingCompare.sh "$rigUnder"/AgentsWordingRun.sh "$rigUnder"/AgentsWordingLoad.sh "$rigUnder"/AgentsWordingMerge.sh "$rigUnder"/intro.md "$rigH/"
for rigName in one two three ; do cp -R "$rigHere/open/smoke" "$rigH/open/$rigName" ; done
rm -f "$rigH/open/one/cases.txt" "$rigH/open/two/cases.txt" "$rigH/open/three/cases.txt"
printf 'alpha-case\n' > "$rigH/open/one/cases.txt" ; printf 'beta-case\nalpha-case\n' > "$rigH/open/two/cases.txt"
rigCases(){ ## out folder, arguments... -- the command of the rig with its own scenarios
	local rigOutDir="$1" ; shift
	rigRc=0
	STUB_DIR="$rigTmp/stub" bash "$rigH/AgentsWordingCompare.sh" --call "$rigTmp/model.sh" --out "$rigOutDir" --arm good="$rigTmp/stub/arms/good.md" --arm idle="$rigTmp/stub/arms/idle.md" --set open --preset rig-a --runs 1 "$@" > "$rigOutDir.log" 2>&1 < /dev/null || rigRc=$?
}
rigCases "$rigTmp/alpha" --case alpha-case
rigAssert "every scenario that names the case runs, and no other" "$rigRc $( ls "$rigTmp/alpha/scenarios" 2> /dev/null | tr '\n' ' ' )" "0 one two "
rigAssert "the report says which scenarios stand for the case" "$( grep -c '^case alpha-case: one two' "$rigTmp/alpha/report.txt" 2> /dev/null )" "1"
rigCases "$rigTmp/beta" --case beta-case
rigAssert "a case one scenario names runs that one" "$( ls "$rigTmp/beta/scenarios" 2> /dev/null | tr '\n' ' ' )" "two "
rigCases "$rigTmp/none" --case no-such-case
rigAssert "a case no scenario names is refused, by name" "$rigRc $( grep -c 'no-such-case' "$rigTmp/none.log" ) $( [ -d "$rigTmp/none/runs" ] && echo started )" "2 1 "

echo "-- the loader expands this check's scenario md to its fixture folder --"
rigLoadRc=0
rigLoadDir="$( bash "$rigUnder/AgentsWordingLoad.sh" "$rigHere/loader-fixture/compare/scenario.md" "$rigTmp/loader.compare" )" || rigLoadRc=$?
## The fixture holds files only, so the one folder the md's Empty folders block makes is made in a copy of it.
rigLoadWant="$rigTmp/loader.compare.expected"
cp -R "$rigHere/loader-fixture/compare/expected" "$rigLoadWant" && mkdir -p "$rigLoadWant/cases/c2/world"
rigAssert "the loader expands the scenario md to the fixture folder, byte for byte" "$rigLoadRc|$( diff -r "$rigLoadWant" "$rigLoadDir" 2>&1 )" "0|"

echo "-- the loader refuses a bad scenario, and leaves no folder behind --"
rigBadLoad(){ ## md file, out folder -- rc and whether the folder was left
	rigBadRc=0
	bash "$rigUnder/AgentsWordingLoad.sh" "$1" "$2" > "$2.log" 2>&1 || rigBadRc=$?
	printf '%s|%s' "$rigBadRc" "$( [ -e "$2" ] && echo left )"
}
rigBadMd="$rigHere/loader-fixture/compare/scenario.md"
awk -f "$rigHere/AgentsWordingCompareNoWorld.awk" "$rigBadMd" > "$rigTmp/no-world.md"
rigAssert "an md with no world file is refused, and its folder is gone" "$( rigBadLoad "$rigTmp/no-world.md" "$rigTmp/bad.world" ) $( grep -c 'no world block' "$rigTmp/bad.world.log" )" "2| 1"
cp "$rigBadMd" "$rigTmp/twice.md"
printf '\n## Conditions\n\n### Refused files\n````text\n````\n' >> "$rigTmp/twice.md"
rigAssert "an md writing one name twice is refused" "$( rigBadLoad "$rigTmp/twice.md" "$rigTmp/bad.twice" ) $( grep -c 'a name written twice: refused.txt' "$rigTmp/bad.twice.log" )" "2| 1"
mkdir -p "$rigTmp/beside" && cp "$rigBadMd" "$rigTmp/beside/case.md" && cp -R "$rigHere/loader-fixture/compare/expected" "$rigTmp/beside/case"
rigAssert "an md whose folder beside it differs is refused, naming the folder" "$( rigBadLoad "$rigTmp/beside/case.md" "$rigTmp/bad.side" ) $( grep -c "disagrees with the folder it stands beside: $rigTmp/beside/case" "$rigTmp/bad.side.log" )" "2| 1"
awk -v tmpDir="$rigTmp" -f "$rigHere/AgentsWordingCompareInjectName.awk" "$rigBadMd" > "$rigTmp/inj.md"
rigAssert "a name with an apostrophe is refused, and no file is written by a shell" "$( rigBadLoad "$rigTmp/inj.md" "$rigTmp/bad.inj" )|$( [ -e "$rigTmp/WROTE" ] && echo wrote || echo none ) $( grep -c 'a bad case file name' "$rigTmp/bad.inj.log" )" "2||none 1"

echo "-- an md at the set root is a scenario only when its title names it --"
rigMdScen="$rigH/open/mdcase.md"
{
	printf '# mdcase\n\n## Conditions\n\n### world/a.md\n````markdown\nline one\n````\n\n'
	printf '### Refused files\n````text\n````\n\n### Team cases\n````text\ngamma-case\n````\n\n'
	printf '### Project rows\n\n| id | weight | type | file | pattern | what it asks | except | scope |\n'
	printf '| --- | --- | --- | --- | --- | --- | --- | --- |\n\n'
	printf '## Inputs\n\n````text\nsay done\n````\n\n'
	printf '## Expectations\n\n### Start passes\n````text\na1\na2\n````\n\n'
	printf '### Rows\n\n| id | weight | type | file | pattern | what it asks | except | scope |\n'
	printf '| --- | --- | --- | --- | --- | --- | --- | --- |\n'
	printf '| a1 | critical | contains | a.md | line one | keeps line one |  |  |\n'
	printf '| a2 | normal | contains | a.md | line one | keeps line one |  |  |\n\n'
	printf '## Reference\n\n### asks.tsv\n````text\n````\n\n### world/a.md\n````markdown\nline one\n````\n\n'
	printf '## Cases\n\n### c1\n\nWrong run: describe what this case got wrong.\n\n#### expect\n````text\na1\tfail\na2\tfail\n````\n\n'
	printf '#### world/a.md\n````text\nline two\n````\n'
} > "$rigMdScen"
printf '# Notes\n\nnot a scenario\n' > "$rigH/open/notes.md"
rigCases "$rigTmp/bycase" --case gamma-case
rigAssert "a case named by an md scenario's Team cases block runs that md scenario" "$rigRc $( ls "$rigTmp/bycase/scenarios" 2> /dev/null | tr '\n' ' ' )" "0 mdcase "
rigCases "$rigTmp/mdrun" --scenario mdcase
rigAssert "an md scenario runs in a comparison, expanded with its case files" "$rigRc $( ls "$rigTmp/mdrun/scenarios/mdcase/cases/c1" 2> /dev/null | tr '\n' ' ' )" "0 expect world "
rigCases "$rigTmp/allmd"
rigAssert "an md whose title names it joins the set, and one that does not is left out" "$rigRc $( ls "$rigTmp/allmd/scenarios" 2> /dev/null | tr '\n' ' ' )" "0 mdcase one three two "
rigMergeRc=0
bash "$rigH/AgentsWordingMerge.sh" "$rigTmp/mdmerge" one="$rigHere/loader-fixture/compare/scenario.md" two="$rigHere/loader-fixture/runner/scenario.md" > "$rigTmp/mdmerge.log" 2>&1 || rigMergeRc=$?
rigAssert "the merge reads md scenarios and keeps their rows under each topic" "$rigMergeRc $( cut -f1 "$rigTmp/mdmerge/checks.tsv" 2> /dev/null | tr '\n' ' ' | sed 's/ $//' )$( [ -d "$rigTmp/mdmerge/.load" ] && echo ' left' )" "0 one-a1 two-a1"

echo "-- a link inside the merge folder is refused, named, and the folder is left in place --"
## The real loader writes plain files, so a stand-in loader beside a copy of Merge.sh plants a link to a target outside.
rigLinkRig="$rigTmp/linkmerge-rig" ; mkdir -p "$rigLinkRig/harness" "$rigLinkRig/target"
printf 'target content stays\n' > "$rigLinkRig/target/keep.md"
cp "$rigUnder/AgentsWordingMerge.sh" "$rigUnder/AgentsWordingMergeTurns.awk" "$rigLinkRig/harness/"
cat > "$rigLinkRig/harness/AgentsWordingLoad.sh" <<'LOADER'
## stand-in loader: a scenario folder holding one link to the target path LINK_TARGET names; a path holding bad- fails
case "$1" in */bad-*) exit 2 ;; esac
loadOut="$2/scenario"
mkdir -p "$loadOut/world" "$loadOut/reference/world" || exit 2
printf 'Please write new a into a.md.\n' > "$loadOut/turns.txt"
printf 'a1\tcritical\tcontains\ta.md\tnew a\tmovers named\n' > "$loadOut/checks.tsv"
: > "$loadOut/project.tsv" ; : > "$loadOut/refused.txt" ; : > "$loadOut/start-passes.txt" ; : > "$loadOut/reference/asks.tsv"
printf 'old a\n' > "$loadOut/world/a.md" ; printf 'new a\n' > "$loadOut/reference/world/a.md"
ln -s "${LINK_TARGET:?}" "$loadOut/link.md" || exit 2
printf '%s\n' "$loadOut"
LOADER
rigLinkRc=0
LINK_TARGET="$rigLinkRig/target/keep.md" bash "$rigLinkRig/harness/AgentsWordingMerge.sh" "$rigTmp/linkmerge" a=only b=only > "$rigTmp/linkmerge.log" 2>&1 || rigLinkRc=$?
rigAssert "a merge that finds a link in its staging folder is refused at rc 2, and names the link" "$rigLinkRc $( grep -F -c "$rigTmp/linkmerge/.load/a/scenario/link.md" "$rigTmp/linkmerge.log" )" "2 1"
rigKeptText="" ; IFS= read -r rigKeptText < "$rigLinkRig/target/keep.md"
rigAssert "the refused merge leaves the link, its target and the output folder in place" "$( [ -L "$rigTmp/linkmerge/.load/a/scenario/link.md" ] && echo link ) $rigKeptText $( [ -d "$rigTmp/linkmerge" ] && echo folder )" "link target content stays folder"
rigTrapRc=0
LINK_TARGET="$rigLinkRig/target/keep.md" bash "$rigLinkRig/harness/AgentsWordingMerge.sh" "$rigTmp/linktrap" a=only b="$rigTmp/bad-scenario" > "$rigTmp/linktrap.log" 2>&1 || rigTrapRc=$?
rigAssert "an EXIT trap that finds a link in the output folder refuses at rc 2, names it, and leaves the folder in place" "$rigTrapRc $( grep -F -c "$rigTmp/linktrap/.load/a/scenario/link.md" "$rigTmp/linktrap.log" ) $( [ -d "$rigTmp/linktrap" ] && echo folder ) $( [ -L "$rigTmp/linktrap/.load/a/scenario/link.md" ] && echo link )" "2 1 folder link"
rigAfterBad="$rigTmp/after"
rigCases "$rigAfterBad" --scenario nope
rigAssert "a refused comparison leaves no folder" "$rigRc $( [ -e "$rigAfterBad" ] && echo left )" "2 "


if [ "$rigFails" -gt 0 ] ; then
	echo "⛔ WORDING COMPARE CHECK FAILED: $rigFails of $(( rigFails + rigPasses )) assertion(s)" >&2
	exit 1
fi
echo "WORDING_COMPARE: OK ($rigPasses assertions, offline)"
