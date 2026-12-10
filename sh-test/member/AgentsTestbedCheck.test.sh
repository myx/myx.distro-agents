#!/usr/bin/env bash
## Check on the testbed of the testing system: DistroAgentsTesting.fn.sh over the test metadata of AgentsTools.Testbed.include, kept in .local/agents/testing/tests/, run on the machine of check-fixtures/rig-retest-machine.include.sh (a HOME with the one retest queue, a workspace whose tree is a copy of the tooling with three tiny tests).
## Held: register, register from a folder, update, unregister, list with stats, the runs (--run-oldest-untested, --test-invalidate, --run-all-nightly-regressions, --wait), eligible folders by a project.inf testing directive, the canonical names, the asker of a request, and a member placed by the common options.
## Offline, rig tree only: nothing here reaches Slack or any endpoint.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || rigRefuse "the tool is not at the origin this workspace resolves: $MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/AgentsRunTests.sh" ] || rigRefuse "the test runner is not at the origin this workspace resolves: $MDLT_ORIGIN/myx/myx.distro-agents/sh-test/AgentsRunTests.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTestbedCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigStarted=""
trap 'rigProcSignal TERM $rigStarted ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-retest-machine.include.sh" || rigRefuse "the rig of the testing system is missing from the package: sh-test/check-fixtures/rig-retest-machine.include.sh"
rigMachineSetup
rigProject=myx/myx.distro-agents
rigDir="$rigWs/.local/agents/testing/tests"
rigBegin=$( date +%s )

echo "-- register --"
rigFresh
rigScript=DistroAgentsTesting rigOp "$rigTmp/r1" --test-register RigOne --project "$rigProject" --script sh-test/RigOne.test.sh --functionality queueing --keyword retest --keyword rig --nightly yes
rigAssert "a test is registered: rc 0, and it says so" "$rigRc $( cat "$rigTmp/r1.out" )" "0 registered: RigOne"
rigAssert "its file holds the project, script, functionality, keywords and flag as given" "$( rigField "$rigDir/RigOne.md" project ) $( rigField "$rigDir/RigOne.md" script ) $( rigField "$rigDir/RigOne.md" functionality ) $( rigField "$rigDir/RigOne.md" keywords ) $( rigField "$rigDir/RigOne.md" nightly )" "$rigProject sh-test/RigOne.test.sh queueing retest,rig yes"
rigAssert "what is not given is a dash, and it was never invalidated" "$( rigField "$rigDir/RigOne.md" rig ) $( rigField "$rigDir/RigOne.md" documents ) $( rigField "$rigDir/RigOne.md" resources ) $( rigField "$rigDir/RigOne.md" invalidated-at )" "- - - -"
rigAssert "it says when it was registered, and that is when it was updated" "$( [ -z "$( rigField "$rigDir/RigOne.md" registered-at )" ] || [ "$( rigField "$rigDir/RigOne.md" registered-at )" != "$( rigField "$rigDir/RigOne.md" updated-at )" ] || printf same )" "same"
rigScript=DistroAgentsTesting rigOp "$rigTmp/r1b" --test-register RigOne --project "$rigProject" --script sh-test/RigOne.test.sh
rigAssert "a test registered already is refused, saying how to change it" "$rigRc $( LC_ALL=C grep -c -F -- 'is registered already -- change it with --test-update' "$rigTmp/r1b.err" || : )" "1 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/r1c" --test-register 'Bad Id' --project "$rigProject" --script sh-test/RigOne.test.sh
rigAssert "an id that is no id is refused" "$rigRc $( LC_ALL=C grep -c -F -- 'not the id of a test' "$rigTmp/r1c.err" || : )" "1 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/r1d" --test-register RigTwo --project "$rigProject" --script sh-test/RigMissing.test.sh
rigAssert "a script that is not there is refused" "$rigRc $( LC_ALL=C grep -c -F -- 'no such script: sh-test/RigMissing.test.sh' "$rigTmp/r1d.err" || : )" "1 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/r1e" --test-register RigTwo --script sh-test/RigTwo.test.sh
rigAssert "a registration without a project is refused" "$rigRc $( LC_ALL=C grep -c -F -- '--project is needed' "$rigTmp/r1e.err" || : )" "1 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/r1f" --test-register RigTwo --project "$rigProject" --script sh-test/RigTwo.test.sh --nightly maybe
rigAssert "a flag that is neither yes nor no is refused" "$rigRc $( LC_ALL=C grep -c -F -- '--nightly is yes or no' "$rigTmp/r1f.err" || : )" "1 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/r1g" --test-register RigTwo --project "$rigProject" --script sh-test/RigTwo.test.sh --bogus x
rigAssert "an option it does not know is refused" "$rigRc $( LC_ALL=C grep -c -F -- 'unknown option: --bogus' "$rigTmp/r1g.err" || : )" "1 1"
rigAssert "the refused left nothing behind: one test is in the testbed" "$( find "$rigDir" -maxdepth 1 -name '*.md' 2> /dev/null | LC_ALL=C grep -c . || : )" "1"

echo "-- from a folder --"
rigScript=DistroAgentsTesting rigOp "$rigTmp/f2" --test-register --from-folder source/myx/myx.distro-agents/sh-test --project "$rigProject"
rigAssert "every test of the folder is registered by its file name, the one registered already is left and said" "$rigRc $( LC_ALL=C grep -c -F -- 'skipped: RigOne is registered already' "$rigTmp/f2.out" || : ) $( LC_ALL=C grep -c -F -- ': 2 test(s) of ' "$rigTmp/f2.out" || : ) $( find "$rigDir" -maxdepth 1 -name '*.md' 2> /dev/null | LC_ALL=C grep -c . || : )" "0 1 1 3"
rigAssert "a test of the folder has the project, its file as the script (from the workspace) and the defaults" "$( rigField "$rigDir/RigThree.md" project ) $( rigField "$rigDir/RigThree.md" script ) $( rigField "$rigDir/RigThree.md" nightly ) $( rigField "$rigDir/RigThree.md" keywords )" "$rigProject source/myx/myx.distro-agents/sh-test/RigThree.test.sh no -"
rigScript=DistroAgentsTesting rigOp "$rigTmp/f2b" --test-register RigFour --from-folder source/myx/myx.distro-agents/sh-test --project "$rigProject"
rigAssert "a folder takes no test id" "$rigRc $( LC_ALL=C grep -c -F -- 'takes no test id' "$rigTmp/f2b.err" || : )" "1 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/f2c" --test-register --from-folder source/myx/myx.distro-agents/sh-none --project "$rigProject"
rigAssert "a folder that is not there is refused" "$rigRc $( LC_ALL=C grep -c -F -- 'no such folder' "$rigTmp/f2c.err" || : )" "1 1"

echo "-- update --"
rigWas="$( rigField "$rigDir/RigTwo.md" registered-at )"
rigScript=DistroAgentsTesting rigOp "$rigTmp/u3" --test-update RigTwo --keyword a --keyword b --nightly yes
rigAssert "only what is named changes: keywords and flag, and it says so" "$rigRc $( cat "$rigTmp/u3.out" ) $( rigField "$rigDir/RigTwo.md" keywords ) $( rigField "$rigDir/RigTwo.md" nightly ) $( rigField "$rigDir/RigTwo.md" project ) $( rigField "$rigDir/RigTwo.md" functionality )" "0 updated: RigTwo a,b yes $rigProject -"
rigAssert "the date of registration stays" "$( rigField "$rigDir/RigTwo.md" registered-at )" "$rigWas"
rigScript=DistroAgentsTesting rigOp "$rigTmp/u3b" --test-update RigTwo --keyword c
rigAssert "a list given again is replaced whole, and the flag stays" "$rigRc $( rigField "$rigDir/RigTwo.md" keywords ) $( rigField "$rigDir/RigTwo.md" nightly )" "0 c yes"
rigScript=DistroAgentsTesting rigOp "$rigTmp/u3c" --test-update RigNone --nightly no
rigAssert "a test that is not registered is refused" "$rigRc $( LC_ALL=C grep -c -F -- 'RigNone is not registered' "$rigTmp/u3c.err" || : )" "1 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/u3d" --test-update RigTwo
rigAssert "nothing to change is refused" "$rigRc $( LC_ALL=C grep -c -F -- 'nothing to change is given' "$rigTmp/u3d.err" || : )" "1 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/u3e" --test-update RigTwo --script sh-test/RigMissing.test.sh
rigAssert "a script that is not there is refused, and the test is left as stored" "$rigRc $( LC_ALL=C grep -c -F -- 'no such script' "$rigTmp/u3e.err" || : ) $( rigField "$rigDir/RigTwo.md" script )" "1 1 source/myx/myx.distro-agents/sh-test/RigTwo.test.sh"

echo "-- unregister --"
rigScript=DistroAgentsTesting rigOp "$rigTmp/n4" --test-unregister RigThree
rigAssert "the metadata goes, and the test and its script stay" "$rigRc $( cat "$rigTmp/n4.out" ) $( [ -f "$rigDir/RigThree.md" ] && printf metadata || printf gone ) $( [ ! -f "$rigLive/myx/myx.distro-agents/sh-test/RigThree.test.sh" ] || printf script-stays )" "0 unregistered: RigThree gone script-stays"
rigScript=DistroAgentsTesting rigOp "$rigTmp/n4b" --test-unregister RigThree
rigAssert "a second time is refused" "$rigRc $( LC_ALL=C grep -c -F -- 'RigThree is not registered' "$rigTmp/n4b.err" || : )" "1 1"

echo "-- list --"
rigScript=DistroAgentsTesting rigOp "$rigTmp/l5" --test-list
rigAssert "the registered tests, none passed, no run yet, and the count" "$rigRc [$( LC_ALL=C tr '\t' '|' < "$rigTmp/l5.out" | LC_ALL=C tr '\n' ' ' | LC_ALL=C sed 's/ $//' )]" "0 [test|RigOne|$rigProject|queueing|retest,rig|yes|-|-|0|0|0 test|RigTwo|$rigProject|-|c|yes|-|-|0|0|0 tests|2|0|2]"
rigScript=DistroAgentsTesting rigOp "$rigTmp/l5b" --test-list --project "$rigProject"
rigAssert "by project: both" "$( LC_ALL=C grep -c $'^test\t' "$rigTmp/l5b.out" )" "2"
rigScript=DistroAgentsTesting rigOp "$rigTmp/l5c" --test-list --project other/project
rigAssert "by a project nothing is registered for: no test, and the count" "$( LC_ALL=C grep -c $'^test\t' "$rigTmp/l5c.out" ) $( LC_ALL=C tail -n 1 "$rigTmp/l5c.out" | LC_ALL=C tr '\t' '|' )" "0 tests|0|0|0"
rigScript=DistroAgentsTesting rigOp "$rigTmp/l5d" --test-list --namespace myx
rigScript=DistroAgentsTesting rigOp "$rigTmp/l5e" --test-list --namespace other
rigAssert "by namespace, the first word of the project" "$( LC_ALL=C grep -c $'^test\t' "$rigTmp/l5d.out" ) $( LC_ALL=C grep -c $'^test\t' "$rigTmp/l5e.out" )" "2 0"
rigScript=DistroAgentsTesting rigOp "$rigTmp/l5f" --test-list --keyword retest
rigAssert "by keyword, the one that has it" "$( LC_ALL=C sed -n $'s/^test\t\\([^\t]*\\)\t.*/\\1/p' "$rigTmp/l5f.out" | LC_ALL=C tr '\n' ' ' )" "RigOne "
rigScript=DistroAgentsTesting rigOp "$rigTmp/l5g" --test-list --bogus x
rigAssert "an option it does not know is refused" "$rigRc" "1"

echo "-- running --"
## A request from the console is the person's, named by the account `id` gives, as AgentsToolsConsoleAccount reads it.
rigConsoleAccount="$( id -un 2> /dev/null )"
rigScript=DistroAgentsTesting rigOp "$rigTmp/o6" --run-oldest-untested
rigIdA="$( LC_ALL=C sed -n 1p "$rigTmp/o6.out" )"
rigFile="$rigQueue/waiting/$rigIdA.request"
rigAssert "the oldest untested test is put in the one retest queue of the machine: rc 0, one line, its id" "$rigRc $( LC_ALL=C grep -c . "$rigTmp/o6.out" ) $( printf '%s' "$rigIdA" | LC_ALL=C grep -c -E '^retest-[0-9]{8}T[0-9]{6}Z-[0-9a-f-]+$' ) $( rigHolds waiting )" "0 1 1 1"
rigAssert "it is RigOne, registered first, asked by the console user, with the priority no-wait, and says why" "$( rigField "$rigFile" test ) $( rigField "$rigFile" by ) $( rigField "$rigFile" priority ) $( rigField "$rigFile" why )" "RigOne user-$rigConsoleAccount no-wait the oldest untested test of the testbed"
rigScript=DistroAgentsTools rigOp "$rigTmp/d6" --retest-drain
rigAssert "the batch runs it, once" "$rigRc [$( rigBegun )]" "0 [live:RigOne]"
rigScript=DistroAgentsTesting rigOp "$rigTmp/l6" --test-list
rigAssert "the list says RigOne passed on this state (a date, not a dash), one run, one pass, no fail, and shows the run; the other has not" "$( [ "$( LC_ALL=C awk -F'\t' -v wantId=RigOne -v wantColumn=7 '$1 == "test" && $2 == wantId { print $wantColumn ; exit ; }' "$rigTmp/l6.out" )" = - ] || printf passed ) $( LC_ALL=C awk -F'\t' -v wantId=RigOne -v wantColumn=9 '$1 == "test" && $2 == wantId { print $wantColumn ; exit ; }' "$rigTmp/l6.out" ) $( LC_ALL=C awk -F'\t' -v wantId=RigOne -v wantColumn=10 '$1 == "test" && $2 == wantId { print $wantColumn ; exit ; }' "$rigTmp/l6.out" ) $( LC_ALL=C awk -F'\t' -v wantId=RigOne -v wantColumn=11 '$1 == "test" && $2 == wantId { print $wantColumn ; exit ; }' "$rigTmp/l6.out" ) $( LC_ALL=C awk -F'\t' '$1 == "run" && $2 == "RigOne" && $4 == "PASS" { passRunCount++ ; } END { print passRunCount + 0 ; }' "$rigTmp/l6.out" ) $( LC_ALL=C awk -F'\t' -v wantId=RigTwo -v wantColumn=7 '$1 == "test" && $2 == wantId { print $wantColumn ; exit ; }' "$rigTmp/l6.out" ) $( LC_ALL=C tail -n 1 "$rigTmp/l6.out" | LC_ALL=C tr '\t' '|' )" "passed 1 1 0 1 - tests|2|1|1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/o6b" --run-oldest-untested
rigAssert "the next oldest untested is the other: RigOne has passed" "$rigRc $( rigField "$rigQueue/waiting/$( LC_ALL=C sed -n 1p "$rigTmp/o6b.out" ).request" test )" "0 RigTwo"
rigScript=DistroAgentsTools rigOp "$rigTmp/d6b" --retest-drain
rigScript=DistroAgentsTesting rigOp "$rigTmp/o6c" --run-oldest-untested
rigAssert "with every test passed, nothing is put in the queue, and it says so" "$rigRc $( LC_ALL=C grep -c . "$rigTmp/o6c.out" ) $( rigHolds waiting ) $( LC_ALL=C grep -c -F -- 'every registered test has passed' "$rigTmp/o6c.err" || : )" "0 0 0 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/v6" --test-invalidate RigOne
rigScript=DistroAgentsTesting rigOp "$rigTmp/l6b" --test-list
rigAssert "an invalidation drops the pass record: RigOne is not passed and says when it was invalidated, RigTwo is still passed" "$rigRc $( cat "$rigTmp/v6.out" ) $( LC_ALL=C awk -F'\t' -v wantId=RigOne -v wantColumn=7 '$1 == "test" && $2 == wantId { print $wantColumn ; exit ; }' "$rigTmp/l6b.out" ) $( [ "$( LC_ALL=C awk -F'\t' -v wantId=RigOne -v wantColumn=8 '$1 == "test" && $2 == wantId { print $wantColumn ; exit ; }' "$rigTmp/l6b.out" )" = - ] || printf dated ) $( LC_ALL=C tail -n 1 "$rigTmp/l6b.out" | LC_ALL=C tr '\t' '|' )" "0 invalidated: RigOne - dated tests|2|1|1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/o6d" --run-oldest-untested
rigAssert "so the invalidated test is the oldest untested again" "$( rigField "$rigQueue/waiting/$( LC_ALL=C sed -n 1p "$rigTmp/o6d.out" ).request" test )" "RigOne"
rigScript=DistroAgentsTools rigOp "$rigTmp/d6c" --retest-drain
rigScript=DistroAgentsTesting rigOp "$rigTmp/v6b" --test-invalidate RigNone
rigAssert "a test that is not registered cannot be invalidated" "$rigRc $( LC_ALL=C grep -c -F -- 'RigNone is not registered' "$rigTmp/v6b.err" || : )" "1 1"
rigAs=magic-tester
rigScript=DistroAgentsTesting rigOp "$rigTmp/a6" --run-all-nightly-regressions
rigFile="$rigQueue/waiting/$( LC_ALL=C sed -n 1p "$rigTmp/a6.out" ).request"
rigAssert "the nightly regressions are every test that is eligible: both, asked by the acting member, with the reason" "$rigRc $( LC_ALL=C sed -n 's/^test: //p' "$rigFile" | LC_ALL=C tr '\n' ' ' )$( rigField "$rigFile" by ) $( rigField "$rigFile" why )" "0 RigOne RigTwo magic-tester the nightly regressions of the testbed"
rigAs=""
rigScript=DistroAgentsTools rigOp "$rigTmp/d6d" --retest-drain
rigScript=DistroAgentsTesting rigOp "$rigTmp/u6" --test-update RigTwo --nightly no
rigScript=DistroAgentsTesting rigOp "$rigTmp/a6b" --run-all-nightly-regressions
rigAssert "a test whose flag is no is not in them" "$( LC_ALL=C sed -n 's/^test: //p' "$rigQueue/waiting/$( LC_ALL=C sed -n 1p "$rigTmp/a6b.out" ).request" | LC_ALL=C tr '\n' ' ' )" "RigOne "
rigScript=DistroAgentsTools rigOp "$rigTmp/d6e" --retest-drain
rigScript=DistroAgentsTesting rigOp "$rigTmp/u6b" --test-update RigOne --nightly no
rigScript=DistroAgentsTesting rigOp "$rigTmp/a6c" --run-all-nightly-regressions
rigAssert "with none eligible, nothing is put in the queue, and it says so" "$rigRc $( LC_ALL=C grep -c . "$rigTmp/a6c.out" ) $( rigHolds waiting ) $( LC_ALL=C grep -c -F -- 'no registered test is eligible for the nightly' "$rigTmp/a6c.err" || : )" "0 0 0 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/u6c" --test-update RigOne --nightly yes
rigScript=DistroAgentsTesting rigOp "$rigTmp/v6c" --test-invalidate RigOne
rigScript=DistroAgentsTesting ; rigCall "$rigTmp/w6" --run-all-nightly-regressions --wait ; rigWaitPid="$rigLast" ; rigScript=DistroAgentsTools
rigUntil "retest-" "$rigTmp/w6.out" || rigRefuse "the call with --wait did not say its request id"
rigAssert "with --wait the priority of the request is wait, and the call has not ended" "$( rigField "$( rigWaitingFile )" priority ) $( ! kill -0 "$rigWaitPid" 2> /dev/null || printf staying )" "wait staying"
rigScript=DistroAgentsTools rigOp "$rigTmp/d6f" --retest-drain
rigEnd "$rigWaitPid"
rigAssert "once the batch has run the test the call ends, rc 0, and says how it came out" "$rigRc $( LC_ALL=C grep -c -F -- 'RETEST retest-' "$rigTmp/w6.out" || : ) $( LC_ALL=C grep -c -F -- " PASS -- asked by user-$rigConsoleAccount about live: 1 passed" "$rigTmp/w6.out" || : )" "0 1 1"

echo "-- eligible folders: the testing directive of the package's project.inf --"
rigDirective off
rigScript=DistroAgentsTesting rigOp "$rigTmp/e1" --run-all-nightly-regressions
rigScript=DistroAgentsTesting rigOp "$rigTmp/e1b" --run-oldest-untested
rigAssert "with no directive naming a folder no test is eligible: neither run puts anything in the queue, and each says so" "$rigRc $( LC_ALL=C grep -c . "$rigTmp/e1.out" ) $( LC_ALL=C grep -c . "$rigTmp/e1b.out" ) $( rigHolds waiting ) $( LC_ALL=C grep -c -F -- 'no registered test is in a sh-test folder that a testing directive names' "$rigTmp/e1.err" || : ) $( LC_ALL=C grep -c -F -- 'no registered test is in a sh-test folder that a testing directive names' "$rigTmp/e1b.err" || : )" "0 0 0 0 1 1"
rigScript=DistroAgentsTesting rigOp "$rigTmp/e1c" --test-register RigNine --project "$rigProject" --script sh-test/RigThree.test.sh
rigAssert "a test whose folder no directive names is registered all the same, and it says it is not eligible for system runs" "$rigRc $( cat "$rigTmp/e1c.out" ) $( LC_ALL=C grep -c -F -- 'registered; not eligible for system runs: no testing directive names source/myx/myx.distro-agents/sh-test' "$rigTmp/e1c.err" || : ) $( [ ! -f "$rigDir/RigNine.md" ] || printf stands )" "0 registered: RigNine 1 stands"
rigScript=DistroAgentsTesting rigOp "$rigTmp/e1d" --test-unregister RigNine
rigDirective sh-other
rigScript=DistroAgentsTesting rigOp "$rigTmp/e2" --run-all-nightly-regressions
rigAssert "a directive that names another folder gives the tests of this one nothing" "$rigRc $( LC_ALL=C grep -c . "$rigTmp/e2.out" ) $( rigHolds waiting )" "0 0 0"
rigDirective sh-test rig-no-such-host
rigScript=DistroAgentsTesting rigOp "$rigTmp/e3" --run-all-nightly-regressions
rigAssert "a directive for another host gives nothing" "$rigRc $( LC_ALL=C grep -c . "$rigTmp/e3.out" ) $( rigHolds waiting )" "0 0 0"
rigDirective sh-test
rigScript=DistroAgentsTesting rigOp "$rigTmp/e4" --run-all-nightly-regressions
rigAssert "the directive adds the folder: the nightly is the test flagged yes that stands in it" "$rigRc $( LC_ALL=C sed -n 's/^test: //p' "$rigQueue/waiting/$( LC_ALL=C sed -n 1p "$rigTmp/e4.out" ).request" | LC_ALL=C tr '\n' ' ' )" "0 RigOne "
rigScript=DistroAgentsTools rigOp "$rigTmp/d6g" --retest-drain
rigScript=DistroAgentsTesting rigOp "$rigTmp/v6d" --test-invalidate RigTwo
rigScript=DistroAgentsTesting rigOp "$rigTmp/e5" --run-oldest-untested
rigAssert "and the oldest untested is again one of it: RigTwo" "$rigRc $( rigField "$rigQueue/waiting/$( LC_ALL=C sed -n 1p "$rigTmp/e5.out" ).request" test )" "0 RigTwo"
rigScript=DistroAgentsTools rigOp "$rigTmp/d6h" --retest-drain
rigAssert "one reader of the verb: only one include cuts magic-team:testing out of the declares, and the testbed calls it" "$( LC_ALL=C grep -rl -F "filter-and-cut 'magic-team:testing'" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' ) $( LC_ALL=C grep -c 'AgentsToolsTestingFolders' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.Testbed.include | LC_ALL=C awk '$1 > 0 { print "called" ; }' )" "1 called"

echo "-- nothing registered --"
rigFresh
rigScript=DistroAgentsTesting rigOp "$rigTmp/z1" --run-oldest-untested
rigScript=DistroAgentsTesting rigOp "$rigTmp/z2" --run-all-nightly-regressions
rigScript=DistroAgentsTesting rigOp "$rigTmp/z3" --test-list
rigAssert "with nothing registered neither run is possible, and the list is only its count" "$rigRc $( LC_ALL=C grep -c -F -- 'no test is registered in the testbed' "$rigTmp/z1.err" || : ) $( LC_ALL=C grep -c -F -- 'no test is registered in the testbed' "$rigTmp/z2.err" || : ) $( LC_ALL=C tr '\t' '|' < "$rigTmp/z3.out" )" "0 1 1 tests|0|0|0"

echo "-- the canonical names --"
rigFresh
rigScript=DistroAgentsTesting rigOp "$rigTmp/s1" --test-register RigOne --project "$rigProject" --script sh-test/RigOne.test.sh --keyword canonical
rigAssert "--test-register registers, its keyword kept" "$rigRc $( cat "$rigTmp/s1.out" ) $( rigField "$rigDir/RigOne.md" keywords )" "0 registered: RigOne canonical"
rigScript=DistroAgentsTesting rigOp "$rigTmp/s2" --test-update RigOne --nightly yes
rigScript=DistroAgentsTesting rigOp "$rigTmp/s3" --test-list
rigAssert "--test-update changes it, and --test-list lists it" "$rigRc $( rigField "$rigDir/RigOne.md" nightly ) $( LC_ALL=C awk -F'\t' -v wantId=RigOne -v wantColumn=6 '$1 == "test" && $2 == wantId { print $wantColumn ; exit ; }' "$rigTmp/s3.out" )" "0 yes yes"
rigScript=DistroAgentsTesting rigOp "$rigTmp/s4" --run-oldest-untested
rigAssert "--run-oldest-untested puts the test in the queue" "$rigRc $( rigField "$rigQueue/waiting/$( LC_ALL=C sed -n 1p "$rigTmp/s4.out" ).request" test )" "0 RigOne"
rigScript=DistroAgentsTesting rigOp "$rigTmp/s5" --run-all-nightly-regressions
rigAssert "--run-all-nightly-regressions puts the eligible tests in it" "$rigRc $( rigHolds waiting )" "0 2"
rigScript=DistroAgentsTesting rigOp "$rigTmp/s6" --test-invalidate RigOne
rigScript=DistroAgentsTesting rigOp "$rigTmp/s7" --test-unregister RigOne
rigAssert "--test-invalidate and --test-unregister do as theirs" "$rigRc $( cat "$rigTmp/s6.out" ) $( cat "$rigTmp/s7.out" ) $( find "$rigDir" -maxdepth 1 -name '*.md' 2> /dev/null | LC_ALL=C grep -c . || : )" "0 invalidated: RigOne unregistered: RigOne 0"
rigScript=DistroAgentsTesting rigOp "$rigTmp/s8" --test-bogus
rigAssert "a --test- word of an operation that does not exist is refused as an invalid option" "$rigRc $( LC_ALL=C grep -c -F -- 'invalid option' "$rigTmp/s8.err" || : )" "1 1"

echo "-- the asker --"
## A root session names its member as every operation reads it (AgentsToolsTeamMember), so its request is that member's, not the account's.
rigFresh
rigScript=DistroAgentsTesting rigOp "$rigTmp/t1" --test-register RigOne --project "$rigProject" --script sh-test/RigOne.test.sh
rigTeamMember=magic-tester
rigScript=DistroAgentsTesting rigOp "$rigTmp/t2" --run-oldest-untested
rigAssert "a root session's request is its member's" "$rigRc $( rigField "$rigQueue/waiting/$( LC_ALL=C sed -n 1p "$rigTmp/t2.out" ).request" by )" "0 magic-tester"

echo "-- a member the common options placed --"
## A --team-member is placed before the operation's words (agentsCommonPlaced): that word alone is shifted, and the id after it is read.
rigScript=DistroAgentsTesting rigOp "$rigTmp/p1" --test-list --team-member magic-tester
rigAssert "a list with the member given lists the test" "$rigRc $( LC_ALL=C awk -F'\t' -v wantId=RigOne -v wantColumn=2 '$1 == "test" && $2 == wantId { print $wantColumn ; exit ; }' "$rigTmp/p1.out" )" "0 RigOne"
rigScript=DistroAgentsTesting rigOp "$rigTmp/p2" --test-unregister --team-member magic-tester RigOne
rigAssert "an unregister with the member given reads the id after it" "$rigRc $( cat "$rigTmp/p2.out" ) $( find "$rigDir" -maxdepth 1 -name '*.md' 2> /dev/null | LC_ALL=C grep -c . || : )" "0 unregistered: RigOne 0"
rigTeamMember=""

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ TESTBED CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'TESTBED: OK (%d assertions, offline, rig tree only, %d seconds)\n' "$rigPasses" "$(( $( date +%s ) - rigBegin ))"
