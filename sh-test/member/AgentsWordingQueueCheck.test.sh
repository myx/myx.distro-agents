#!/usr/bin/env bash
## Behavioural check on wording comparisons through the team testing tools, offline on the machine of check-fixtures/rig-retest-machine.include.sh:
## AgentTestingTools --request-wording-comparison, AgentLibrarianTools --queue-test, the one retest queue's drain and result, and
## DistroAgentsTesting --retest-cancel. Held:
##   1. A MEMBER ASKS. A request with two arms, its reason, cases, presets and runs waits as a wording request and prints its id; a call
##      from no member, a missing reason, one arm, a bad arm name or an arm file that is not there, and runs of zero, are refused.
##   2. THE DRAIN RUNS IT. The batch runs the comparison after its tests through sh-test/spawn/AgentsWordingCompare.sh with the arms,
##      cases, presets and runs; the result carries the word, the report path and the line, and one note reaches the asker's inbox.
##   3. THE RESULT SAYS HOW IT ENDED. A finished comparison reads FINISHED-FULL, FINISHED-PARTIAL or FINISHED-EMPTY from its
##      scores.tsv, and its line says why it is not FULL. A comparison that faulted or was cancelled reads FINISHED-EMPTY. A
##      test request that waits for the same copy overtakes a running comparison: the comparison goes back to the queue and runs
##      after the test, and ends FINISHED-FULL. A request for another copy does not disturb it.
##   4. A SKILL EDIT. AgentLibrarianTools --queue-test puts the same comparison into the same queue: before is the skillset as it is,
##      after is the same with the edit; --queue-list and --request-result show its state and report.
##   5. THE ROUTE IS DESCRIBED. Help texts, MAGIC.md and docs/examples.md name the operations and the one queue.
set -u
rigHere="$( cd "${BASH_SOURCE%/*}" && pwd -P )"
rigPkg="$( cd "$rigHere/../.." && pwd -P )"
. "$rigPkg/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWordingQueueCheck )" || exit 1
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
. "$rigPkg/sh-test/check-fixtures/rig-retest-machine.include.sh" || exit 1
rigMachineSetup
rigProject=myx/myx.distro-agents
rigTests live RigOne RigTwo RigThree
## the rig copy's comparison: a stand-in that records its arguments, can hold, fail, and writes a report where --out says
mkdir -p "$rigLive/$rigProject/sh-test/spawn" "$rigTmp/stub"
cat > "$rigLive/$rigProject/sh-test/spawn/AgentsWordingCompare.sh" <<RIGCOMPARE
#!/usr/bin/env bash
out="" prev=""
for arg in "\$@" ; do [ "\$prev" = --out ] && out="\$arg" ; prev="\$arg" ; done
printf '%s\n' "\$*" >> "$rigTmp/stub/calls"
rm -f "$rigTmp/stub/before.text" "$rigTmp/stub/after.text"
for arg in "\$@" ; do
	case "\$arg" in
		before=*) cp -R "\${arg#before=}" "$rigTmp/stub/before.text" 2> /dev/null || : ;;
		after=*) cp -R "\${arg#after=}" "$rigTmp/stub/after.text" 2> /dev/null || : ;;
	esac
done
while [ -f "$rigTmp/stub/hold" ] && [ ! -f "$rigTmp/stub/let" ] ; do sleep 0.2 ; done
mkdir -p "\$out" || exit 1
printf 'report of %s\n' "\${out##*/}" > "\$out/report.txt"
printf 'rig-a\ts1\told\t1\t-\t10\t10\t10\t10\nrig-a\ts1\tnew\t1\t-\t10\t10\t10\t10\n' > "\$out/scores.tsv"
[ ! -f "$rigTmp/stub/fail" ] || exit 1
[ ! -f "$rigTmp/stub/marked" ] || { printf 'rig-a\ts1\told\t2\tcapped\t0\t0\t0\t0\n' >> "\$out/scores.tsv" ; exit 3 ; }
[ ! -f "$rigTmp/stub/empty" ] || { printf 'rig-a\ts1\told\t1\tcapped\t0\t0\t0\t0\nrig-a\ts1\tnew\t1\t-\t10\t10\t10\t10\n' > "\$out/scores.tsv" ; exit 3 ; }
[ ! -f "$rigTmp/stub/odd" ] || exit 5
exit 0
RIGCOMPARE
chmod +x "$rigLive/$rigProject/sh-test/spawn/AgentsWordingCompare.sh"
printf 'team old\n' > "$rigTmp/arm-old.md" ; printf 'team new\n' > "$rigTmp/arm-new.md"
rigHas(){ ## fixed text, file -- how many lines of the file hold it
	grep -c -F -- "$1" "$2" 2> /dev/null || :
}
rigFreshWording(){ ## -- the rig fresh, and the stand-in's record and holds cleared
	rigFresh
	rm -f "$rigTmp/stub/calls" "$rigTmp/stub/hold" "$rigTmp/stub/let" "$rigTmp/stub/fail" "$rigTmp/stub/marked" "$rigTmp/stub/empty" "$rigTmp/stub/odd"
}
rigQueueTest(){ ## result prefix, arguments of --request-wording-comparison... -- one call as rigAs; id in rigWordId, rc in rigRc
	local queueOut="$1" ; shift
	rigScript=AgentTestingTools
	rigOp "$queueOut" --request-wording-comparison "$@"
	rigScript=DistroAgentsTools
	rigWordId="$( LC_ALL=C sed -n 's/^\(retest-[0-9A-Za-z-]*\)$/\1/p' "$queueOut.out" | sed -n 1p )"
}
rigWordResult(){ ## id -- the result file of that request
	printf '%s\n' "$rigQueue/done/$1.result"
}
rigNoteFile(){ ## member -- the newest wording note of that member's inbox
	ls -t "$rigData/inboxes/$1/incoming" 2> /dev/null | LC_ALL=C grep '^note-.*-wording-' | sed -n 1p
}
rigBegin=$( date +%s )

echo "-- 1. a member asks --"
rigFresh
rigQueueTest "$rigTmp/w0" --why 'no member' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigAssert "a call from no member is refused, and nothing is queued" "$rigRc $( rigHolds waiting )" "1 0"
rigAs=rig-member
rigQueueTest "$rigTmp/w1" --why 'two texts' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md" --case some-case --preset rig-a --runs 2
rigFile="$rigQueue/waiting/$rigWordId.request"
rigAssert "a member asks: rc 0, the id is the first line, and the request waits in the one queue" "$rigRc $( LC_ALL=C sed -n 1p "$rigTmp/w1.out" | LC_ALL=C grep -c -E '^retest-[0-9]{8}T[0-9]{6}Z-[0-9a-f-]+$' ) $( rigHolds waiting )" "0 1 1"
rigAssert "the request is a wording request: by, why, kind, the two arms, the case, the preset, the runs" "$( rigField "$rigFile" by )|$( rigField "$rigFile" why )|$( rigField "$rigFile" kind )|$( sed -n 's/^arm: //p' "$rigFile" | tr '\n' ' ' )|$( rigField "$rigFile" case )|$( rigField "$rigFile" preset )|$( rigField "$rigFile" runs )" "rig-member|two texts|wording|old=$rigTmp/arm-old.md new=$rigTmp/arm-new.md |some-case|rig-a|2"
rigFreshWording ; rigAs=rig-member
rigQueueTest "$rigTmp/w2" --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigQueueTest "$rigTmp/w3" --why 'one arm' --arm old="$rigTmp/arm-old.md"
rigQueueTest "$rigTmp/w4" --why 'bad name' --arm 'bad name=x' --arm new="$rigTmp/arm-new.md"
rigQueueTest "$rigTmp/w5" --why 'no text' --arm old="$rigTmp/nowhere.md" --arm new="$rigTmp/arm-new.md"
rigQueueTest "$rigTmp/w6" --why 'zero runs' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md" --runs 0
rigAssert "no reason, one arm, a bad arm name, a text that is not there and runs of zero are each refused, and nothing is queued" "$( [ "$rigRc" = 1 ] && printf refused ) $( rigHolds waiting )" "refused 0"
rigAssert "the refusals say what is wrong and nothing is queued" "$( rigHas '--why is required' "$rigTmp/w2.err" ) $( rigHas 'two or more --arm' "$rigTmp/w3.err" ) $( rigHas 'arm’s name' "$rigTmp/w4.err" ) $( rigHas 'no team text' "$rigTmp/w5.err" ) $( rigHas '--runs is a number above zero' "$rigTmp/w6.err" ) $( rigHolds waiting )" "1 1 1 1 1 0"

echo "-- 2. the drain runs it --"
rigFreshWording ; rigAs=rig-member
rigQueueTest "$rigTmp/r1" --why 'two texts' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md" --case some-case --preset rig-a --runs 2
rigScript=DistroAgentsTools
rigOp "$rigTmp/r1d" --retest-drain
rigResult="$( rigWordResult "$rigWordId" )"
rigAssert "the drain runs the comparison and prints its line" "$rigRc $( LC_ALL=C grep -c "^WORDING $rigWordId FINISHED-FULL " "$rigTmp/r1d.out" )" "0 1"
rigAssert "the comparison was called with the arms, the case, the preset, the runs and an out folder under the workspace temp" "$( grep -c -F -- "--arm old=$rigTmp/arm-old.md --arm new=$rigTmp/arm-new.md --case some-case --preset rig-a --runs 2 --out $rigWs/.local/temp/wording/$rigWordId" "$rigTmp/stub/calls" )" "1"
rigAssert "the result carries FINISHED-FULL, the report path and the line with no reason against it" "$( rigField "$rigResult" verdict ) $( rigField "$rigResult" not-full ) $( rigField "$rigResult" report ) $( sed -n 's/^line: //p' "$rigResult" | grep -c "report: $rigWs/.local/temp/wording/$rigWordId/report.txt" ) $( rigHas 'not FULL' "$rigResult" ) $( [ -f "$rigWs/.local/temp/wording/$rigWordId/report.txt" ] && printf report )" "FINISHED-FULL - $rigWs/.local/temp/wording/$rigWordId/report.txt 1 0 report"
rigAssert "one note reaches the asker's inbox, naming the id, the word and the report path, with no reason against it" "$( sed -n 's/^from: //p' "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" ) $( sed -n 's/^owner: //p' "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" ) $( grep -c "^# Note: wording comparison $rigWordId FINISHED-FULL\$" "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" ) $( grep -c -F -- "$rigWs/.local/temp/wording/$rigWordId/report.txt" "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" ) $( rigHas 'Not FULL' "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" )" "magic-tester rig-member 1 1 0"

echo "-- 3. the result says how it ended --"
rigFreshWording ; rigAs=rig-member
: > "$rigTmp/stub/fail"
rigQueueTest "$rigTmp/f1" --why 'a failed comparison' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigScript=DistroAgentsTools ; rigOp "$rigTmp/f1d" --retest-drain
rigAssert "a comparison that faulted is FINISHED-EMPTY, its line and note say the harness faulted" "$( rigField "$( rigWordResult "$rigWordId" )" verdict ) $( rigField "$( rigWordResult "$rigWordId" )" not-full ) $( rigHas "ended FINISHED-EMPTY" "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" ) $( rigHas "Not FULL: the comparison harness faulted" "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" )" "FINISHED-EMPTY the comparison harness faulted 1 1"
rm -f "$rigTmp/stub/fail"

: > "$rigTmp/stub/marked"
rigQueueTest "$rigTmp/m1" --why 'runs with marks' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigScript=DistroAgentsTools ; rigOp "$rigTmp/m1d" --retest-drain
rigAssert "a comparison with some runs marked and both arms counted is FINISHED-PARTIAL, and says how many runs are marked" "$( rigField "$( rigWordResult "$rigWordId" )" verdict ) $( rigField "$( rigWordResult "$rigWordId" )" not-full ) $( rigHas "ended FINISHED-PARTIAL" "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" )" "FINISHED-PARTIAL 1 of 3 runs marked (capped 1, markup 0, error 0) 1"
rm -f "$rigTmp/stub/marked"

: > "$rigTmp/stub/empty"
rigQueueTest "$rigTmp/e1" --why 'an arm with no counted run' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigScript=DistroAgentsTools ; rigOp "$rigTmp/e1d" --retest-drain
rigAssert "a comparison where an arm has no counted run is FINISHED-EMPTY, and names the arm" "$( rigField "$( rigWordResult "$rigWordId" )" verdict ) $( rigField "$( rigWordResult "$rigWordId" )" not-full )" "FINISHED-EMPTY arm old has no counted run (1 of 2 runs marked: capped 1, markup 0, error 0)"
rm -f "$rigTmp/stub/empty"

: > "$rigTmp/stub/odd"
rigQueueTest "$rigTmp/o1" --why 'another status' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigScript=DistroAgentsTools ; rigOp "$rigTmp/o1d" --retest-drain
rigAssert "a comparison that ended with another status than 0 or 3 is FINISHED-EMPTY, its line saying that status" "$( rigField "$( rigWordResult "$rigWordId" )" verdict ) $( rigField "$( rigWordResult "$rigWordId" )" not-full ) $( rigHas "Not FULL: the comparison ended with status 5" "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" )" "FINISHED-EMPTY the comparison ended with status 5 1"
rm -f "$rigTmp/stub/odd"

rigFreshWording ; rigAs=rig-member
: > "$rigTmp/stub/hold"
rigQueueTest "$rigTmp/i1" --why 'overtaken by a test' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigScript=DistroAgentsTools ; rigCall "$rigTmp/i1d" --retest-drain ; rigDrainPid=$!
rigUntil "wording" "$rigTmp/stub/calls" || rigRefuse "the comparison never started"
rigAs=rig-member ; rigScript=DistroAgentsTools ; rigOp "$rigTmp/i1t" --retest-queue --by rig-member --why 'a test waits' --wait RigOne
rm -f "$rigTmp/stub/hold"
rigEnd "$rigDrainPid"
rigAssert "a test request that waits overtakes the comparison: the test runs in that same batch, and the comparison is not lost" "$( rigField "$( rigWordResult "$rigWordId" )" verdict ) $( rigBegins RigOne live ) $( [ ! -f "$rigQueue/waiting/$rigWordId.request" ] && printf ran )" "FINISHED-FULL 1 ran"
rigAssert "the overtaken comparison was started again after the test, in the same drain" "$( grep -c -- "--out $rigWs/.local/temp/wording/$rigWordId$" "$rigTmp/stub/calls" )" "2"

rigFreshWording ; rigAs=rig-member
: > "$rigTmp/stub/hold"
rigQueueTest "$rigTmp/i2" --why 'another copy does not disturb it' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigScript=DistroAgentsTools ; rigCall "$rigTmp/i2d" --retest-drain ; rigDrainPid=$!
rigUntil "wording" "$rigTmp/stub/calls" || rigRefuse "the comparison never started"
rigOp "$rigTmp/i2t" --retest-queue --by rig-member --about rig-scratch-a --why 'a test for another copy' RigOne
sleep 5
rm -f "$rigTmp/stub/hold"
rigEnd "$rigDrainPid"
rigAssert "a test request for another copy does not interrupt the comparison, which ends FINISHED-FULL" "$( rigField "$( rigWordResult "$rigWordId" )" verdict ) $( rigHolds waiting )" "FINISHED-FULL 1"

rigFreshWording ; rigAs=rig-member
## The cap of ten drain rounds: each round a new test request overtakes the comparison, and in the tenth it must keep waiting, like a test request at the cap.
: > "$rigTmp/stub/hold"
rigQueueTest "$rigTmp/k1" --why 'kept waiting at the cap' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigWordCapId="$rigWordId"
rigScript=DistroAgentsTools ; rigCall "$rigTmp/k1d" --retest-drain ; rigDrainPid=$!
rigCapLeft=300
for rigCapRound in 1 2 3 4 5 6 7 8 9 10 ; do
	while [ "$rigCapLeft" -gt 0 ] ; do
		rigCapSeen="$( grep -c -- "--out $rigWs/.local/temp/wording/$rigWordCapId\$" "$rigTmp/stub/calls" 2> /dev/null || : )"
		rigCapSeen="${rigCapSeen:-0}"
		[ "$rigCapSeen" -lt "$rigCapRound" ] || break
		sleep 0.2 ; rigCapLeft=$(( rigCapLeft - 1 ))
	done
	[ "$rigCapSeen" -ge "$rigCapRound" ] || rigRefuse "the comparison was not started at round $rigCapRound"
	rigScript=DistroAgentsTools
	rigOp "$rigTmp/kt$rigCapRound" --retest-queue --by rig-member --why "overtake $rigCapRound" RigOne
	rigCapLeft=300
done
## The comparison stays held until the drain has seen the last overtake request (its poll wakes every 2 s), then it runs to the cap.
sleep 4
rm -f "$rigTmp/stub/hold"
rigEnd "$rigDrainPid"
rigAssert "a comparison overtaken at the cap of ten rounds stays waiting and has no result" "$( [ -f "$rigQueue/waiting/$rigWordCapId.request" ] && printf waiting ) $( [ ! -f "$rigQueue/done/$rigWordCapId.result" ] && printf noresult ) $( rigHas 'stopped ten times' "$rigTmp/k1d.err" )" "waiting noresult 1"

rigFreshWording ; rigAs=rig-member
## Two comparisons at the cap: the one overtaken goes back to waiting, and the other, never started, also waits and has no result.
: > "$rigTmp/stub/hold"
rigQueueTest "$rigTmp/k2a" --why 'first at the cap' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigWordCapA="$rigWordId"
rigQueueTest "$rigTmp/k2b" --why 'second at the cap' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigWordCapB="$rigWordId"
rigScript=DistroAgentsTools ; rigCall "$rigTmp/k2d" --retest-drain ; rigDrainPid=$!
for rigCapRound in 1 2 3 4 5 6 7 8 9 10 ; do
	rigCapLeft=600
	while [ "$rigCapLeft" -gt 0 ] ; do
		rigCapSeen="$( grep -c -- "--out $rigWs/.local/temp/wording/" "$rigTmp/stub/calls" 2> /dev/null || : )"
		rigCapSeen="${rigCapSeen:-0}"
		[ "$rigCapSeen" -lt "$rigCapRound" ] || break
		sleep 0.2 ; rigCapLeft=$(( rigCapLeft - 1 ))
	done
	[ "$rigCapSeen" -ge "$rigCapRound" ] || rigRefuse "no comparison was started at round $rigCapRound"
	rigScript=DistroAgentsTools
	rigOp "$rigTmp/k2t$rigCapRound" --retest-queue --by rig-member --why "overtake two $rigCapRound" RigOne
done
sleep 4
rm -f "$rigTmp/stub/hold"
rigEnd "$rigDrainPid"
rigAssert "two comparisons at the cap of ten rounds: neither has a result, and each waits for the next batch" "$( [ -f "$rigQueue/waiting/$rigWordCapA.request" ] && printf waiting || printf lost ) $( [ -f "$rigQueue/waiting/$rigWordCapB.request" ] && printf waiting || printf lost ) $( ls "$rigQueue/done" 2> /dev/null | grep -c "$rigWordCapA\|$rigWordCapB" || : )" "waiting waiting 0"

rigFreshWording ; rigAs=rig-member
rigQueueTest "$rigTmp/c1" --why 'cancelled while it waits' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigScript=DistroAgentsTools ; rigOp "$rigTmp/c1x" --retest-cancel "$rigWordId"
rigAssert "a waiting comparison is cancelled at once: FINISHED-EMPTY, its note filed, nothing waits" "$rigRc $( rigField "$( rigWordResult "$rigWordId" )" verdict ) $( rigField "$( rigWordResult "$rigWordId" )" not-full ) $( rigHas "ended FINISHED-EMPTY" "$rigData/inboxes/rig-member/incoming/$( rigNoteFile rig-member )" ) $( rigHolds waiting )" "0 FINISHED-EMPTY cancelled while it waited 1 0"
rigFreshWording ; rigAs=rig-member
: > "$rigTmp/stub/hold"
rigQueueTest "$rigTmp/c2" --why 'cancelled while it runs' --arm old="$rigTmp/arm-old.md" --arm new="$rigTmp/arm-new.md"
rigScript=DistroAgentsTools ; rigCall "$rigTmp/c2d" --retest-drain ; rigDrainPid=$!
rigUntil "wording" "$rigTmp/stub/calls" || rigRefuse "the comparison never started"
rigOp "$rigTmp/c2x" --retest-cancel "$rigWordId"
rigAssert "--retest-cancel on a running comparison says CANCELLING" "$rigRc $( rigHas 'CANCELLING' "$rigTmp/c2x.out" )" "0 1"
rigEnd "$rigDrainPid"
rigAssert "the stopped comparison ends FINISHED-EMPTY, with cancelled as the reason" "$( rigField "$( rigWordResult "$rigWordId" )" verdict ) $( rigField "$( rigWordResult "$rigWordId" )" not-full )" "FINISHED-EMPTY cancelled while it ran"
rm -f "$rigTmp/stub/hold"
rigOp "$rigTmp/c2y" --retest-cancel "$rigWordId"
rigAssert "a finished request is not cancelled again" "$rigRc $( rigHas 'FINISHED' "$rigTmp/c2y.out" )" "0 1"

echo "-- 4. a skill edit --"
rigFreshWording ; rigAs=rig-member
mkdir -p "$rigWs/.local/agents" "$rigSkills/magic-librarian"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-librarian/magic-librarian.basic.md"
printf '# rig armed\n' > "$rigSkills/magic-librarian/magic-librarian.armed.md"
printf '# magic-librarian\n' > "$rigSkills/magic-librarian/SKILL.md"
printf 'rig-member\t%s\tsource-symlink\trig/skillset/rig-member\t%s\n' "$rigWs" "$rigSkills/rig-member" > "$rigWs/.local/agents/members.registry"
rigScript=AgentLibrarianTools ; rigOp "$rigTmp/u1" --request-update --kind skill --target 'rig-member:rig-member.armed.md' --why 'a rule change' --old '# rig armed' --new '# rig armed again' ; rigScript=DistroAgentsTools
rigUpdateName="$( LC_ALL=C sed -n 1p "$rigTmp/u1.out" )"
rigAs=magic-librarian ; rigScript=AgentLibrarianTools
rigOp "$rigTmp/u2" --queue-test "$rigUpdateName"
rigScript=DistroAgentsTools
rigWordId="$( LC_ALL=C sed -n 1p "$rigTmp/u2.out" )"
rigAssert "the librarian asks for a comparison of a queued skill edit, and it is the same one queue" "$rigRc $( rigHolds waiting ) $( rigField "$rigQueue/waiting/$rigWordId.request" update-request ) $( rigField "$rigQueue/waiting/$rigWordId.request" by )" "0 1 $rigUpdateName magic-librarian"
rigAssert "--queue-list shows the comparison’s state in its last column" "$( rigScript=AgentLibrarianTools ; rigOp "$rigTmp/u3" --queue-list ; LC_ALL=C grep "^$rigUpdateName" "$rigTmp/u3.out" | LC_ALL=C cut -f7 )" "waiting"
rigOp "$rigTmp/u4" --retest-drain
rigAssert "the drain runs it: before is the skillset as it is, after is the same with the edit" "$( rigField "$( rigWordResult "$rigWordId" )" verdict ) $( grep -c '^# rig armed$' "$rigTmp/stub/before.text/rig-member/rig-member.armed.md" ) $( grep -c '^# rig armed again$' "$rigTmp/stub/after.text/rig-member/rig-member.armed.md" )" "FINISHED-FULL 1 1"
rigScript=AgentLibrarianTools ; rigOp "$rigTmp/u5" --request-result "$rigUpdateName"
rigAssert "--request-result shows the comparison’s state and report" "$( grep -c "^  comparison $rigWordId FINISHED-FULL $rigWs/.local/temp/wording/$rigWordId/report.txt" "$rigTmp/u5.out" )" "1"
rigScript=DistroAgentsTools ; rigOp "$rigTmp/u6" --retest-result "$rigWordId"
rigAssert "--retest-result reads it by its id: FINISHED-FULL and the report path" "$( LC_ALL=C sed -n 1p "$rigTmp/u6.out" | grep -c "^WORDING $rigWordId FINISHED-FULL " ) $( grep -c '^  report .*report\.txt$' "$rigTmp/u6.out" )" "1 1"

echo "-- 5. the route is described --"
rigAssert "both testing tools and the librarian tool name their operations in their help" "$( grep -c -F -- '--request-wording-comparison' "$rigPkg/sh-lib/help/Help.AgentTestingTools.help.md" ) $( grep -c -F -- '--queue-test' "$rigPkg/sh-lib/help/Help.AgentLibrarianTools.help.md" ) $( grep -c -F -- '--retest-cancel' "$rigPkg/sh-lib/help/Help.DistroAgentsTesting.help.md" )" "2 2 2"
rigAssert "the one queue keeps one drain and one result" "$( grep -c -E '^📘 syntax: DistroAgentsTesting.fn.sh --retest-drain ' "$rigPkg/sh-lib/help/Help.DistroAgentsTesting.help.md" ) $( grep -c -E '^📘 syntax: DistroAgentsTesting.fn.sh --retest-result ' "$rigPkg/sh-lib/help/Help.DistroAgentsTesting.help.md" ) $( grep -c -F -- '--request-wording-comparison' "$rigPkg/docs/examples.md" ) $( grep -c -F -- 'a wording comparison' "$rigPkg/MAGIC.md" )" "1 1 1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ WORDING QUEUE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'WORDING_QUEUE: OK (%d assertions, offline, rig tree only, %d seconds)\n' "$rigPasses" "$(( $( date +%s ) - rigBegin ))"
