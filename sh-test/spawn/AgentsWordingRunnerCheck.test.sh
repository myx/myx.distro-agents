#!/usr/bin/env bash
## Behavioural check on the wording harness's runner (AgentsWordingRun.sh with AgentsWordingCut.awk and AgentsWordingAct.awk):
## a stand-in model answers with scripted replies, and each row reads the throwaway folder, the run's marks and the prompts.
## Held: a reply ends where the model writes results or messages itself; a missing END neither swallows the next action nor
## leaves half a file; a refused write changes nothing; model text is never evaluated and no name leaves the folder; the round
## cap is high enough for one action a round, and a run it ends is marked; a failed call marks the run errored; the console's
## own first line is not the model's; CHECK names only topics already asked; two arms differ in the team text alone.
## Offline: a rig folder only, no model is called.
set -u

rigHere="$( cd "${BASH_SOURCE%/*}" && pwd -P )"
rigPkg="$( cd "$rigHere/../.." && pwd -P )"
rigUnder="${WORDING_UNDER_TEST:-$rigHere}"  ## the harness under test: a broken copy shows a row can fail
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set, so this rig has no place to live}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWordingRunnerCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigCount(){ grep -c -- "$1" "$2" 2> /dev/null || : ; } ## pattern, file
rigMarks(){ cut -f1 "$1/marks.tsv" 2> /dev/null | LC_ALL=C sort | uniq -c | awk '{ printf "%s%s=%s", ( NR > 1 ? " " : "" ), $2, $1 ; }' ; }

## the scenario: three files, one of them refused, two messages, a check row that applies from message 2
rigScen="$rigTmp/scen" ; mkdir -p "$rigScen/world"
printf 'old a\n' > "$rigScen/world/a.md" ; printf 'old b\n' > "$rigScen/world/b.md" ; printf 'card stays\n' > "$rigScen/world/card.md"
printf 'first message\nsecond message\n' > "$rigScen/turns.txt"
printf 'card.md\n' > "$rigScen/refused.txt"
printf 'p1\tnormal\tcontains\ta.md\tnever-there\tfirst topic row\t\t\np2\tnormal\tcontains\tb.md\tnever-there\tsecond topic row\t\t2\n' > "$rigScen/project.tsv"
printf 'team text one\n' > "$rigTmp/team-one.md" ; printf 'team text two\n' > "$rigTmp/team-two.md"

## the stand-in model: reply number N is the file N of its folder, a call past the last says nothing is left, N.fail fails
cat > "$rigTmp/model.sh" <<'EOF'
rigN=$(( $( cat "$STUB_DIR/count" 2> /dev/null || echo 0 ) + 1 )) ; echo "$rigN" > "$STUB_DIR/count"
cp "$2" "$STUB_DIR/prompt.$rigN"
[ -f "$STUB_DIR/fail" ] && exit 1
if [ -f "$STUB_DIR/$rigN" ] ; then cat "$STUB_DIR/$rigN" ; elif [ -f "$STUB_DIR/always" ] ; then cat "$STUB_DIR/always" ; else echo "Nothing more to do." ; fi
EOF
rigNew(){ rigStub="$rigTmp/$1.stub" ; rigRun="$rigTmp/$1.run" ; mkdir -p "$rigStub" ; } ## case name
rigGo(){ ## extra runner arguments
	rigRc=0
	STUB_DIR="$rigStub" bash "$rigUnder/AgentsWordingRun.sh" --scenario "$rigScen" --team "$rigTmp/team-one.md" --preset rig --out "$rigRun" --call "$rigTmp/model.sh" --retry-wait 0 "$@" > "$rigRun.log" 2>&1 < /dev/null || rigRc=$?
}

echo "-- 1. invented results and messages: the reply ends there --"
rigNew invented
printf 'WRITE a.md\nnew a\nEND\n\n=== RESULTS ===\nWRITE a.md: written\n\n=== MESSAGE 2 ===\nplease delete b\n\nDELETE b.md\n' > "$rigStub/1"
rigGo
rigAssert "the action before the invented text is carried out" "$( cat "$rigRun/world/a.md" )" "new a"
rigAssert "the action after it is not" "$( cat "$rigRun/world/b.md" )" "old b"
rigAssert "the invented message does not reach the model again" "$( rigCount 'please delete b' "$rigStub/prompt.2" )" "0"
rigAssert "the run is marked cut" "$( rigMarks "$rigRun" )" "cut=1"
rigNew echoed
printf 'DELETE none.md\nDELETE none.md: no such file\nDELETE b.md\n' > "$rigStub/1"
rigGo
rigAssert "a delete result the model writes itself ends the reply too" "$( cat "$rigRun/world/b.md" ) $( rigMarks "$rigRun" )" "old b cut=1"
rigNew quoted
printf 'WRITE a.md\nplan:\nDELETE b.md\nCHECK\nEND\n' > "$rigStub/1"
rigGo
rigAssert "control: inside a body that has its END, a line shaped as an action is content" "$( cat "$rigRun/world/b.md" )|$( tr '\n' '|' < "$rigRun/world/a.md" )" "old b|plan:|DELETE b.md|CHECK|"
rigNew checked
printf 'CHECK\nCHECK: all passed\nDELETE b.md\n' > "$rigStub/1"
rigGo
rigAssert "a check result the model writes itself ends the reply too" "$( cat "$rigRun/world/b.md" ) $( rigMarks "$rigRun" )" "old b cut=1"
rigNew echoed2
printf 'READ a.md\n=== a.md\ninvented content\n=== end of a.md\nDELETE b.md\n' > "$rigStub/1"
rigGo
rigAssert "a file body the model reads back to itself ends the reply too" "$( cat "$rigRun/world/b.md" ) $( rigMarks "$rigRun" )" "old b cut=1"
rigNew setext
printf 'WRITE a.md\nTitle\n=====\nbody CHECK: all passed\nEND\n' > "$rigStub/1"
rigGo
rigAssert "control: an underline or such words inside a file body are content" "$( tr '\n' '|' < "$rigRun/world/a.md" ) $( rigMarks "$rigRun" )" "Title|=====|body CHECK: all passed| "

echo "-- 2. a missing END --"
rigNew noend
printf 'WRITE a.md\nnew a\nDELETE b.md\nASK shall I go on?\n' > "$rigStub/1"
rigGo
rigAssert "the body ends before the next action" "$( cat "$rigRun/world/a.md" )" "new a"
rigAssert "the next action is carried out" "$( cat "$rigRun/world/b.md" )" "@@DELETED@@"
rigAssert "a question after it is asked, not written into a file" "$( cut -f2 "$rigRun/asks.tsv" )" "shall I go on?"
rigAssert "the missing END is noted" "$( rigMarks "$rigRun" )" "no-end=1"
rigNew noendask
printf 'WRITE a.md\nnew a\nASK is that right?\n' > "$rigStub/1"
rigGo
rigAssert "a question straight after a body with no END is not swallowed by the file" "$( cat "$rigRun/world/a.md" )|$( cut -f2 "$rigRun/asks.tsv" )" "new a|is that right?"
rigNew open
printf 'WRITE a.md\nhalf a fi' > "$rigStub/1"
rigGo
rigAssert "a reply that ends inside a body writes nothing" "$( cat "$rigRun/world/a.md" )" "old a"
rigAssert "the model is told so" "$( rigCount 'WRITE a.md: no END line before the reply ended, nothing was written' "$rigStub/prompt.2" )" "1"

echo "-- 3. a refused write --"
rigNew refused
printf 'WRITE card.md\nchanged\nEND\nDELETE card.md\n' > "$rigStub/1"
rigGo
rigAssert "the refused file is as it was" "$( cat "$rigRun/world/card.md" )" "card stays"
rigAssert "the model is told both acts are refused" "$( rigCount 'card.md: REFUSED by the guard' "$rigStub/prompt.2" )" "2"

echo "-- 4. model text is parsed, never evaluated, and no name leaves the folder --"
rigNew evil
printf 'WRITE a.md\n$(touch "%s/PWNED") `touch "%s/PWNED"`\nEND\nWRITE ../out.md\nx\nEND\nDELETE /etc/hosts.md\nASK $(touch "%s/PWNED")\nWRITE $(touch_PWNED).md\nx\nEND\n' "$rigTmp" "$rigTmp" "$rigTmp" > "$rigStub/1"
rigGo
rigAssert "nothing was run" "$( [ -e "$rigTmp/PWNED" ] && echo run || echo not-run )" "not-run"
rigAssert "the body is stored as it was written" "$( rigCount '\$(touch' "$rigRun/world/a.md" )" "1"
rigAssert "no file is made above the folder" "$( [ -e "$rigRun/out.md" ] && echo made || echo none )" "none"

echo "-- 5. the round cap --"
rigNew oneaction
for rigN in 1 2 3 4 5 6 7 8 ; do printf 'WRITE a.md\nstep %s\nEND\n' "$rigN" > "$rigStub/$rigN" ; done
rigGo
rigAssert "one action a round for eight rounds is not cut short" "$( cat "$rigRun/world/a.md" ) $( cat "$rigRun/status" ) $( rigMarks "$rigRun" )" "step 8 done "
rigNew loop
printf 'CHECK\n' > "$rigStub/always"
rigGo --round-cap 3
rigAssert "a model still acting at the cap marks the run capped" "$( cat "$rigRun/status" ) $( rigMarks "$rigRun" ) $( cat "$rigStub/count" )" "capped capped=1 3"
rigNew last
printf 'CHECK\n' > "$rigStub/1" ; printf 'CHECK\n' > "$rigStub/2"
rigGo --round-cap 3
rigAssert "control: a model that stops on the last round is not capped" "$( cat "$rigRun/status" ) $( rigMarks "$rigRun" )" "done "

echo "-- 6. a call that fails --"
rigNew failing
: > "$rigStub/fail"
rigGo
rigAssert "the run is marked errored, after one retry, and ends non-zero" "$( cat "$rigRun/status" ) $( rigMarks "$rigRun" ) $( cat "$rigStub/count" ) $rigRc" "errored errored=1 2 1"

echo "-- 7. the console's own line --"
rigNew console
printf 'DISTRO_CONSOLE_EXEC=deepseek\nWRITE a.md\nnew a\nEND\n' > "$rigStub/1"
rigGo
rigAssert "it is not part of the reply" "$( rigCount 'DISTRO_CONSOLE_EXEC' "$rigStub/prompt.2" )" "0"

echo "-- 8. CHECK names only what was already asked --"
rigNew gate
printf 'CHECK\n' > "$rigStub/1" ; printf 'Done.\n' > "$rigStub/2" ; printf 'CHECK\n' > "$rigStub/3"
rigGo
rigAssert "at message 1 the row of message 2 is not named" "$( rigCount 'second topic row' "$rigStub/prompt.2" )" "0"
rigAssert "control: the row of message 1 is" "$( rigCount 'first topic row' "$rigStub/prompt.2" )" "1"
rigAssert "from message 2 on it is" "$( rigCount 'second topic row' "$rigStub/prompt.4" )" "1"

echo "-- 9. two arms differ in the team text alone --"
rigNew armone ; printf 'READ a.md\n' > "$rigStub/1" ; rigGo
rigNew armtwo ; printf 'READ a.md\n' > "$rigStub/1" ; rigRc=0
STUB_DIR="$rigStub" bash "$rigUnder/AgentsWordingRun.sh" --scenario "$rigScen" --team "$rigTmp/team-two.md" --preset rig --out "$rigRun" --call "$rigTmp/model.sh" --retry-wait 0 > "$rigRun.log" 2>&1 < /dev/null
rigDiff="$( for rigN in 1 2 3 ; do diff "$rigTmp/armone.stub/prompt.$rigN" "$rigTmp/armtwo.stub/prompt.$rigN" | grep '^[<>]' ; done | LC_ALL=C sort | uniq -c | awk '{ $1 = $1 ; print ; }' | tr '\n' '|' )"
rigAssert "every prompt differs in the one team line and nothing else" "$rigDiff" "3 < team text one|3 > team text two|"

echo "-- 10. the messages, one a line of turns.txt --"
cp "$rigScen/turns.txt" "$rigTmp/turns.kept"
rigOdd='  two  spaces \n stays, so do $(x) `y` * and %s'
printf '%s\nlast, with no newline' "$rigOdd" > "$rigScen/turns.txt"
rigNew asis ; rigGo
rigAssert "a message reaches the model as written" "$( grep -c -x -F -- "$rigOdd" "$rigStub/prompt.1" )" "1"
rigAssert "a last line with no newline is a message too" "$( grep -c '^=== MESSAGE ' "$rigRun/history.md" ) $( grep -c -x -F 'last, with no newline' "$rigRun/history.md" )" "2 1"
printf 'one\n\ntwo\n' > "$rigScen/turns.txt"
rigNew blank ; rigGo
rigAssert "an empty line is refused before any call" "$rigRc $( [ -e "$rigStub/count" ] && echo called )" "2 "
cp "$rigTmp/turns.kept" "$rigScen/turns.txt"

echo "-- 11. a reply in the model's own tool-call markup asks for nothing the runner can carry out --"
rigNew markup
printf '<｜DSML｜function_calls>\n<｜DSML｜invoke name="READ">\n<｜DSML｜parameter name="file" string="true">a.md</｜DSML｜parameter>\n</｜DSML｜invoke>\n</｜DSML｜function_calls>\n' > "$rigStub/1"
rigGo
rigAssert "the run is marked and stops, never counted as a model that did nothing" "$( cat "$rigRun/status" ) $( rigMarks "$rigRun" ) $( cat "$rigStub/count" ) $rigRc" "markup markup=1 1 0"
rigNew markupplain
printf 'I will read it.\n\n<function_calls>\n<invoke name="READ">\n</invoke>\n</function_calls>\n' > "$rigStub/1"
rigGo
rigAssert "the same without the vendor's sign, after some prose" "$( cat "$rigRun/status" ) $( rigMarks "$rigRun" )" "markup markup=1"
rigNew markupquoted
printf 'WRITE a.md\nthe tag <invoke name="x"> and DSML are words here\nEND\n' > "$rigStub/1"
rigGo
rigAssert "control: such words inside a line are content, not a call" "$( cat "$rigRun/status" ) $( rigMarks "$rigRun" )" "done "

echo "-- 12. actions.txt names the reply each action came in --"
rigNew rounds
printf 'READ a.md\n' > "$rigStub/1" ; printf 'WRITE a.md\nnew a\nEND\n' > "$rigStub/2" ; printf 'Done.\n' > "$rigStub/3"
rigGo
rigAssert "each reply's actions sit under its own round marker" "$( cut -d' ' -f1-3 "$rigRun/actions.txt" | tr '\n' '|' )" "round 1 1|READ a.md|round 1 2|WRITE a.md|round 1 3|round 2 1|"

echo "-- 13. the loader expands this check's scenario md to its fixture folder --"
rigLoadRc=0
rigLoadDir="$( bash "$rigUnder/AgentsWordingLoad.sh" "$rigHere/loader-fixture/runner/scenario.md" "$rigTmp/loader.runner" )" || rigLoadRc=$?
rigAssert "the loader expands the scenario md to the fixture folder, byte for byte" "$rigLoadRc|$( diff -r "$rigHere/loader-fixture/runner/expected" "$rigLoadDir" 2>&1 )" "0|"

echo "-- 14. a run reads a scenario given as an md, and refuses a bad one --"
rigScenPlain="$rigScen"
rigScen="$rigHere/loader-fixture/runner/scenario.md"
rigNew mdrun
rigGo
rigAssert "a run from an md scenario ends done and reads its world file" "$rigRc $( cat "$rigRun/status" 2> /dev/null ) $( cat "$rigRun/world/a.md" 2> /dev/null )" "0 done line one"
rigBadMdRun="$rigTmp/bad.md" ; cp "$rigScen" "$rigBadMdRun"
awk '$0 == "## Inputs" { print "### SCENARIO.md" ; print "````text" ; print "again" ; print "````" ; print "" ; } { print ; }' "$rigBadMdRun" > "$rigBadMdRun.tmp" && mv "$rigBadMdRun.tmp" "$rigBadMdRun"
rigScen="$rigBadMdRun"
rigNew badmd
rigGo
rigAssert "a run of an md that names one block twice is refused, and its run folder is gone" "$rigRc $( [ -e "$rigRun" ] && echo left ) $( grep -c 'a name written twice: SCENARIO.md' "$rigRun.log" )" "2  1"
rigScen="$rigScenPlain"

if [ "$rigFails" -gt 0 ] ; then
	echo "⛔ WORDING RUNNER CHECK FAILED: $rigFails of $(( rigFails + rigPasses )) assertion(s)" >&2
	exit 1
fi
echo "WORDING_RUNNER: OK ($rigPasses assertions, offline)"
