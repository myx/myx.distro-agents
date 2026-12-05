#!/usr/bin/env bash
## Behavioural check on the plain agent's start and its batch (team-design items 14 and 15, AgentsTools.OpSpawnPlainAgent.include):
## one dispatch goes to a model with no member, and its answer alone comes back as the call's output. Held:
##   1. a call prints the model's answer, its thinking cut, and the record of plain-agent calls gains one line
##   1a. the run is a session of its own: it leaves one run record, of the plain-agent kind, ended well, which the console lists
##   2. a dispatch larger than the preset's context is refused, both sizes named, and nothing is started
##   3. a call that belongs to no session is refused, and nothing is started
##   4. a batch of three inputs writes three lines in the input's order, marks an answer outside --answer-form as failed,
##      and ends with the count line
##   5. a batch with an empty input file ends with a count of zero and exit 0
##   6. with no --thinking word the preset's effort decides (low, normal or high, its own or through PRESET_EXTEND, is not forced to none; none,
##      unset or nothing is none), on a call and on a batch; --thinking off is none and --thinking on is not none, whatever the preset states
## Offline: a rig workspace built here, whose DistroAgentsConsole.sh is a stand-in for the console, as the spawn checks use one:
## it reads the dispatch and answers with a thinking block and the dispatch's own first word, and records the effort it was started with.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigDispatcher="$rigPackage/sh-scripts/DistroAgentsDispatcher.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] && [ -f "$rigDispatcher" ] || rigRefuse "the tools are not at the origin this workspace resolves: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPlainAgentCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/sessions/rig-sess" "$rigWs/.local/temp" "$rigTmp/home" "$rigTmp/skills" "$rigTmp/bin"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl" ; chmod +x "$rigTmp/bin/curl"
## The stand-in console: counts its starts, and answers with the first word of the dispatch, behind a thinking block.
printf '#!/bin/sh\n## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)\necho start >> "$RIG_TMP/console.starts"\necho "effort=[${MDAT_SPAWN_EFFORT-}]" >> "$RIG_TMP/console.efforts"\nrigWord="$( head -1 | cut -d" " -f1 )"\nprintf "<think>rig thinking</think>\\nANSWER-%%s\\n" "$rigWord"\nexit 0\n' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigEnv(){ ## command... -- run in the rig workspace, in the rig's session unless RIG_NO_SESSION is set
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_TMP="$rigTmp" ${RIG_NO_SESSION:-MDAT_SESSION_ID=rig-sess} "$@" )
}
rigSet(){ ## preset, key, value
	rigEnv bash "$rigTool" --agents-config-option "preset-$1" --upsert "$2" "$3" > /dev/null 2>&1 < /dev/null || rigRefuse "the preset $1 did not take $2=$3"
}
rigStarts(){
	LC_ALL=C awk 'END { print NR + 0 ; }' "$rigTmp/console.starts" 2> /dev/null || printf 0
}
rigRecords(){
	LC_ALL=C awk 'END { print NR + 0 ; }' "$rigWs/.local/agents/plain-agent.log" 2> /dev/null || printf 0
}
rigSet rig-plain PRESET_CLI_SERVICE standard-v1
rigSet rig-plain PRESET_ENDPOINT_URL https://rig-plain.invalid/v1
rigSet rig-plain PRESET_MODEL_OR_MACRO rig-model
rigSet rig-plain PRESET_CONTEXT_MAX_SIZE 200
rigSet rig-effort PRESET_CLI_SERVICE standard-v1
rigSet rig-effort PRESET_ENDPOINT_URL https://rig-plain.invalid/v1
rigSet rig-effort PRESET_MODEL_OR_MACRO rig-model
rigSet rig-effort PRESET_CONTEXT_MAX_SIZE 200
rigSet rig-effort PRESET_EFFORT normal
rigSet rig-extend PRESET_EXTEND rig-effort
rigSet rig-none PRESET_CLI_SERVICE standard-v1
rigSet rig-none PRESET_ENDPOINT_URL https://rig-plain.invalid/v1
rigSet rig-none PRESET_MODEL_OR_MACRO rig-model
rigSet rig-none PRESET_CONTEXT_MAX_SIZE 200
rigSet rig-none PRESET_EFFORT none
rigEffortOf(){ ## preset, then any other words of the call -- the effort the stand-in console was started with: none, other, or not-started
	local rigEffortPreset="$1" rigEffortLine
	shift
	rm -f "$rigTmp/console.efforts"
	printf 'omega\n' | rigEnv bash "$rigDispatcher" --spawn-plain-agent --cli-preset "$rigEffortPreset" --from-stdin "$@" > /dev/null 2>&1
	rigEffortLine="$( LC_ALL=C tail -1 "$rigTmp/console.efforts" 2> /dev/null )"
	case "$rigEffortLine" in
		'effort=[none]') printf none ;;
		'effort=['*) printf other ;;
		*) printf not-started ;;
	esac
}
rigBatchEffortOf(){ ## preset -- the same, for a batch of one input and no --thinking word
	rm -f "$rigTmp/console.efforts"
	printf '{{input}}\n' | rigEnv bash "$rigDispatcher" --spawn-plain-agent --cli-preset "$1" --from-stdin --batch-from "$rigTmp/batch.in" --batch-to "$rigTmp/batch.effort.out" > /dev/null 2>&1
	case "$( LC_ALL=C tail -1 "$rigTmp/console.efforts" 2> /dev/null )" in
		'effort=[none]') printf none ;;
		'effort=['*) printf other ;;
		*) printf not-started ;;
	esac
}

echo "-- 1. one call: the answer alone, and one record line --"
printf 'alpha is the word\n' | rigEnv bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin > "$rigTmp/one.out" 2> "$rigTmp/one.err"
rigAssert "the call ends at rc 0" "$?" "0"
rigAssert "it prints the answer, with no thinking text" "$( cat "$rigTmp/one.out" )" "ANSWER-alpha"
rigAssert "the stand-in console ran once" "$( rigStarts )" "1"
rigAssert "the record of plain-agent calls gained one line, naming the preset and an answer" "$( rigRecords ):$( LC_ALL=C grep -c -F -e 'preset=rig-plain' "$rigWs/.local/agents/plain-agent.log" 2> /dev/null ):$( LC_ALL=C grep -c -F -e 'answered=yes' "$rigWs/.local/agents/plain-agent.log" 2> /dev/null )" "1:1:1"

rigPlainRuns=0
for rigPlainRecord in "$rigWs"/.local/agents/spawned/*/*.spawn.md ; do
	[ -f "$rigPlainRecord" ] && LC_ALL=C grep -q -x 'start-context: plain-agent' "$rigPlainRecord" && LC_ALL=C grep -q -x 'status: spawn-succeeded' "$rigPlainRecord" && rigPlainRuns=$(( rigPlainRuns + 1 ))
done
rigAssert "the run is a session of its own: one run record of the plain-agent kind, ended well, which the console lists" "$rigPlainRuns" "1"
echo "-- 2. a dispatch over the preset's context is refused --"
rigBig="$( LC_ALL=C awk 'BEGIN { for ( at = 0 ; at < 400 ; at++ ) { printf "word " } ; print "" }' )"
printf '%s\n' "$rigBig" | rigEnv bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin > "$rigTmp/big.out" 2> "$rigTmp/big.err"
rigAssert "the call is refused at rc 1" "$?" "1"
rigAssert "the refusal names the dispatch's size and the preset's" "$( LC_ALL=C grep -c -E -e 'takes about [0-9]+ tokens' "$rigTmp/big.err" ):$( LC_ALL=C grep -c -F -e 'holds 200' "$rigTmp/big.err" )" "1:1"
rigAssert "and nothing was started" "$( rigStarts )" "1"

echo "-- 3. a call of no session is refused --"
printf 'beta\n' | RIG_NO_SESSION=RIG_NONE=1 rigEnv bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin > "$rigTmp/nosess.out" 2> "$rigTmp/nosess.err"
rigAssert "the call is refused at rc 1" "$?" "1"
rigAssert "the refusal says it belongs to no session" "$( LC_ALL=C grep -c -F -e 'belongs to no session' "$rigTmp/nosess.err" )" "1"
rigAssert "and nothing was started" "$( rigStarts )" "1"

echo "-- 4. a batch: one line an input, in order, the failed marked, the count last --"
printf 'gamma\tgamma first\ndelta\tdelta second\nomega\tomega third\n' > "$rigTmp/batch.in"
printf '{{input}}\n' | rigEnv bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin --batch-from "$rigTmp/batch.in" --batch-to "$rigTmp/batch.out" --answer-form '^ANSWER-(gamma|delta)$' > "$rigTmp/batch.std" 2> "$rigTmp/batch.err"
rigAssert "the batch ends at rc 0" "$?" "0"
rigAssert "three lines, in the input's order" "$( LC_ALL=C cut -f1 "$rigTmp/batch.out" 2> /dev/null | LC_ALL=C tr '\n' ' ' )" "gamma delta omega "
rigAssert "the two answers of the form are ok, the third is failed" "$( LC_ALL=C cut -f2 "$rigTmp/batch.out" 2> /dev/null | LC_ALL=C tr '\n' ' ' )" "ok ok failed "
rigAssert "each answer stands whole on its line" "$( LC_ALL=C cut -f3 "$rigTmp/batch.out" 2> /dev/null | LC_ALL=C sed -n 2p )" "ANSWER-delta"
rigAssert "the last line on stdout is the count" "$( LC_ALL=C tail -1 "$rigTmp/batch.std" )" "inputs 3, ok 2, failed 1"

echo "-- 5. a batch of no input ends with a count of zero --"
: > "$rigTmp/empty.in"
printf '{{input}}\n' | rigEnv bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin --batch-from "$rigTmp/empty.in" --batch-to "$rigTmp/empty.out" > "$rigTmp/empty.std" 2> "$rigTmp/empty.err"
rigAssert "the empty batch ends at rc 0" "$?" "0"
rigAssert "its count is zero" "$( LC_ALL=C tail -1 "$rigTmp/empty.std" )" "inputs 0, ok 0, failed 0"

echo "-- 6. no --thinking word: the preset's effort decides; the word wins over it --"
rigAssert "effort normal, no word: not forced to none" "$( rigEffortOf rig-effort )" "other"
rigAssert "effort normal through one PRESET_EXTEND step, no word: not forced to none" "$( rigEffortOf rig-extend )" "other"
rigAssert "control: no effort stated, no word: none" "$( rigEffortOf rig-plain )" "none"
rigAssert "control: effort none stated, no word: none" "$( rigEffortOf rig-none )" "none"
rigAssert "--thinking off on the effort preset: none" "$( rigEffortOf rig-effort --thinking off )" "none"
rigAssert "--thinking on on the preset with no effort: not none" "$( rigEffortOf rig-plain --thinking on )" "other"
rigAssert "a batch on the effort preset, no word: not forced to none" "$( rigBatchEffortOf rig-effort )" "other"
rigAssert "control: a batch on the preset with no effort, no word: none" "$( rigBatchEffortOf rig-plain )" "none"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PLAIN AGENT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PLAIN_AGENT: OK (%d assertions, offline, rig workspace only)\n' "$rigPassCount"
