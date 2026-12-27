#!/usr/bin/env bash
## Behavioural check on summarise-and-restart, the one thing the three coherence checks beside it cannot see, because they read the sources and this one runs them: a fake `curl` first on PATH records each request body and replays a canned stream per round, so the real core and the real wire drive the scenarios (the threshold fires and the leg restarts, the threshold is disabled and every one of those assertions answers the other way, the summarise step produces nothing and the run fails loud, and the restart bound is spent).
## Offline by construction: no socket is opened, no credential is read, and nothing outlives the EXIT trap.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
for rigHarness in "$rigHere"/*/AgentsUniversalHarness.sh ; do break ; done
for rigScalewayHarness in "$rigHere"/*/AgentsScalewayHarness.sh ; do break ; done
[ -f "$rigHarness" ] || { echo "⛔ ERROR: harness not found at the origin this workspace resolves: $rigHarness" >&2 ; exit 1 ; }

## Refusing to report is this function's whole job: a rig that could not reach its subject must never reach its PASS lines, which read exactly like a result.
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessRestartCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

mkdir -p "$rigTmp/bin"
## The fake binaries this rig puts on PATH are real files under sh-test/check-fixtures and are copied, never carried here in a heredoc: a delimiter lost inside a body that is itself shell takes the rest of this check with it, and a check that stops checking still prints its PASS lines; a missing fixture refuses instead.
rigFixtures="$rigTest/check-fixtures"
cp "$rigFixtures/harness-restart-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigFixtures/harness-restart-check.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

## A provider stub's job, done here instead: the core refuses to start without these; the host is a reserved .invalid name that can never resolve and the token is a literal, so nothing in this rig can reach a service or spend a credential.
export HARNESS_PROVIDER_NAME="restart-check rig"
export HARNESS_SELF_NAME="AgentsHarnessRestartCheck.test.sh"
export HARNESS_ENDPOINT="https://harness-restart-check.invalid/v1/chat/completions"
export HARNESS_HOST="harness-restart-check.invalid"
export HARNESS_WIRE="OpenAiChat"
export HARNESS_CREDENTIAL_NAMES="none -- this check never reads one"
export HARNESS_MODEL_LIGHT="rig-light"
export HARNESS_MODEL_MAIN="rig-main"
export HARNESS_TOKEN_LIGHT="rig-not-a-credential"
export HARNESS_TOKEN_MAIN="rig-not-a-credential"

rigScenarioDir=""
rigStart(){ ## scenario directory name
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir"
	printf '0' > "$rigScenarioDir/round"
	printf 'RIG-TOOLRESULT-MARKER\n' > "$rigScenarioDir/read.txt"
}

## A round answering with one Read tool call, then the usage chunk the threshold reads; the trigger reads the round's prompt and the growth since the last one, so a canned round states its prompt tokens, and the number each scenario names is that prompt.
rigToolStream(){ ## canned-stream file, this round's prompt tokens
	printf 'data: {"choices":[{"index":0,"delta":{"tool_calls":[{"index":0,"id":"rig-call","type":"function","function":{"name":"Read","arguments":"{\\"path\\":\\"%s\\"}"}}]}}]}\n' "$rigScenarioDir/read.txt" > "$1"
	printf 'data: {"choices":[{"index":0,"delta":{},"finish_reason":"tool_calls"}],"usage":{"prompt_tokens":%s,"completion_tokens":1,"total_tokens":%s}}\n' "$2" "$(( $2 + 1 ))" >> "$1"
	printf 'data: [DONE]\n' >> "$1"
}

## A round answering with plain text and no tool call.
rigTextStream(){ ## canned-stream file, content, finish_reason, this round's prompt tokens
	printf 'data: {"choices":[{"index":0,"delta":{"content":"%s"},"finish_reason":"%s"}],"usage":{"prompt_tokens":%s,"completion_tokens":1,"total_tokens":%s}}\n' "$2" "$3" "$4" "$(( $4 + 1 ))" > "$1"
	printf 'data: [DONE]\n' >> "$1"
}

## Publishes $rigRunStatus and $rigRoundCount for its caller, the way the core's own AgentsHarnessPathAllowed publishes $harnessResolvedPath.
rigRunStatus=0
rigRoundCount=0
rigSpawnRoot="" rigSpawnId=""
rigRun(){ ## MDAT_HARNESS_CONTEXT_TOKENS, MDAT_HARNESS_MAX_RESTARTS
	rigRunStatus=0
	## MMDAPP points at the scenario so the core's own PreToolUse hooks read no settings file and every tool call runs, which is what this rig is measuring; a scenario that sets rigSpawnRoot/rigSpawnId gives the run a sandbox and an id, so the restart marker it keeps beside the run record is written where this rig can read it.
	rigEnv=( RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir" \
		MDAT_HARNESS_CONTEXT_TOKENS="$1" MDAT_HARNESS_MAX_RESTARTS="$2" )
	[ -z "$rigSpawnRoot" ] || rigEnv+=( MDAT_SPAWN_SANDBOX_ROOT="$rigSpawnRoot" MDAT_SPAWN_SESSION_ID="$rigSpawnId" )
	[ -z "${rigDataRoot:-}" ] || rigEnv+=( MDAT_DATA_ROOT="$rigDataRoot" )
	env "${rigEnv[@]}" \
		"$rigHarness" ${rigAgent:+--agent "$rigAgent"} --access-root "$rigScenarioDir" RIG-TASK-MARKER \
		> "$rigScenarioDir/out" 2> "$rigScenarioDir/err" || rigRunStatus=$?
	rigRoundCount="$( cat "$rigScenarioDir/round" )"
	[ "$rigRoundCount" != 0 ] || rigRefuse "the harness issued no request at all, so this scenario exercised nothing"
}

rigPassCount=0
rigFailCount=0
rigScenarioCount=0
rigScenarioPass=0
rigScenarioFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigScenarioPass=$(( rigScenarioPass + 1 ))
	else
		rigScenarioFail=$(( rigScenarioFail + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}

## yes/no rather than a status, so both directions are values a failure can print; a request that was never made gets its own third value, since it is not the same finding as one made without the text and a bare `no` would read as though it were.
rigHolds(){ ## file, text
	[ -f "$1" ] || { printf 'no-such-request' ; return 0 ; }
	case "$( cat "$1" )" in
		*"$2"*) printf 'yes' ;;
		*)      printf 'no' ;;
	esac
}

rigVerdict(){ ## scenario title
	local verdictMark=PASS
	[ "$rigScenarioFail" = 0 ] || verdictMark=FAIL
	printf '  %s  %s -- %d of %d assertions\n' "$verdictMark" "$1" "$rigScenarioPass" "$(( rigScenarioPass + rigScenarioFail ))"
	rigPassCount=$(( rigPassCount + rigScenarioPass ))
	rigFailCount=$(( rigFailCount + rigScenarioFail ))
	rigScenarioCount=$(( rigScenarioCount + 1 ))
	rigScenarioPass=0
	rigScenarioFail=0
}

rigStart threshold-fires
rigToolStream "$rigScenarioDir/res.1" 5000
rigTextStream "$rigScenarioDir/res.2" RIG-SUMMARY-MARKER stop 20
rigTextStream "$rigScenarioDir/res.3" RIG-FINAL-MARKER stop 20
rigRun 1000 3
rigAssert "the run ends normally"                      "$rigRunStatus" 0
rigAssert "three rounds were requested"                "$rigRoundCount" 3
rigAssert "the threshold announced itself"             "$( rigHolds "$rigScenarioDir/err" 'context threshold reached' )" yes
rigAssert "the restart was announced as 1 of 3"        "$( rigHolds "$rigScenarioDir/err" 'summarising for restart 1 of 3' )" yes
rigAssert "the fresh leg announced itself"             "$( rigHolds "$rigScenarioDir/err" 'original task verbatim plus the summary above' )" yes
rigAssert "the fresh leg's own answer is the result"   "$( cat "$rigScenarioDir/out" )" RIG-FINAL-MARKER
rigAssert "round 1 offered the tools"                  "$( rigHolds "$rigScenarioDir/req.1" '"tool_choice":"auto"' )" yes
rigAssert "the summarise round withdrew the tools"     "$( rigHolds "$rigScenarioDir/req.2" '"tool_choice":"none"' )" yes
rigAssert "the summarise round asked for a handover"   "$( rigHolds "$rigScenarioDir/req.2" 'Write the handover a fresh leg needs' )" yes
rigAssert "the summarise round still held the history" "$( rigHolds "$rigScenarioDir/req.2" 'RIG-TOOLRESULT-MARKER' )" yes
rigAssert "the fresh leg carries the task verbatim"    "$( rigHolds "$rigScenarioDir/req.3" 'RIG-TASK-MARKER' )" yes
rigAssert "the fresh leg carries the summary"          "$( rigHolds "$rigScenarioDir/req.3" 'RIG-SUMMARY-MARKER' )" yes
rigAssert "the fresh leg dropped the old history"      "$( rigHolds "$rigScenarioDir/req.3" 'RIG-TOOLRESULT-MARKER' )" no
rigAssert "the fresh leg has its tools back"           "$( rigHolds "$rigScenarioDir/req.3" '"tool_choice":"auto"' )" yes
rigVerdict "the threshold fires and the leg restarts"

## The run record's own record of it: one line per restart, kept beside the record where the closer reads it into `restarts:` (AgentsHarnessRestartKeep, and AgentsToolsSpawnProxyCloseSandboxOnce); the marker is the harness's share of that, and the record header itself is the close's, tested beside the other record headers.
rigStart restart-recorded
rigSpawnRoot="$rigScenarioDir" rigSpawnId="rig-restart-run"
rigToolStream "$rigScenarioDir/res.1" 5000
rigTextStream "$rigScenarioDir/res.2" RIG-SUMMARY-MARKER stop 20
rigTextStream "$rigScenarioDir/res.3" RIG-FINAL-MARKER stop 20
rigRun 1000 3
rigSpawnRoot="" rigSpawnId=""
rigAssert "the restart was recorded beside the run record" "$( awk 'END { print NR + 0 ; }' "$rigScenarioDir/rig-restart-run.restarts" 2> /dev/null || printf 0 )" 1
rigAssert "with its number and the threshold it restarted at" "$( awk '{ print $1, $2 ; }' "$rigScenarioDir/rig-restart-run.restarts" 2> /dev/null )" "1 1000"
rigVerdict "each restart is kept beside the run record"

## The state the run keeps on disk comes back with the handover: the fresh leg's first messages carry the run's CheckList file and the Decisions of its dispatch item, both kept by the tooling, so what was written down survives what the handover left out; the control beside it is a run with neither file, which gets the handover alone.
rigStart state-comes-back
rigSpawnRoot="$rigScenarioDir" rigSpawnId="rig-state-run" rigDataRoot="$rigScenarioDir/data" rigAgent=magic-coordinator
mkdir -p "$rigScenarioDir/.local/agents/sessions/rig-state-run"
printf -- '- [ ] RIG-CHECKLIST-MARKER an item still open\n' > "$rigScenarioDir/.local/agents/sessions/rig-state-run/magic-coordinator.checklist.md"
printf 'dispatch-rig-state.md\n' > "$rigScenarioDir/.local/agents/sessions/rig-state-run/dispatch-item"
rigOwnerData="$rigDataRoot" rigOwnerBoardWrite running "dispatch-rig-state.md" -- '---\ntype: dispatch\n---\n\n# Task\n\nRIG-TASK-BODY\n\n## Decisions\n- RIG-DECISION-MARKER his ruling\n'
rigToolStream "$rigScenarioDir/res.1" 5000
rigTextStream "$rigScenarioDir/res.2" RIG-SUMMARY-MARKER stop 20
rigTextStream "$rigScenarioDir/res.3" RIG-FINAL-MARKER stop 20
rigRun 1000 3
rigSpawnRoot="" rigSpawnId="" rigDataRoot="" rigAgent=""
rigAssert "the fresh leg carries the CheckList file under its own heading" "$( rigHolds "$rigScenarioDir/req.3" 'Your CheckList as the tooling keeps it now (magic-coordinator.checklist.md)' )" yes
rigAssert "and a line of that file" "$( rigHolds "$rigScenarioDir/req.3" 'RIG-CHECKLIST-MARKER' )" yes
rigAssert "the fresh leg carries the Decisions of its dispatch item under its own heading" "$( rigHolds "$rigScenarioDir/req.3" 'The Decisions of your dispatch item dispatch-rig-state.md, as recorded' )" yes
rigAssert "and a line of those Decisions" "$( rigHolds "$rigScenarioDir/req.3" 'RIG-DECISION-MARKER' )" yes
rigAssert "the handover is still there beside them" "$( rigHolds "$rigScenarioDir/req.3" 'RIG-SUMMARY-MARKER' )" yes
rigAssert "the item's text above the Decisions heading is not carried" "$( rigHolds "$rigScenarioDir/req.3" 'RIG-TASK-BODY' )" no
rigVerdict "the CheckList and the Decisions come back with the handover"

rigStart state-absent
rigToolStream "$rigScenarioDir/res.1" 5000
rigTextStream "$rigScenarioDir/res.2" RIG-SUMMARY-MARKER stop 20
rigTextStream "$rigScenarioDir/res.3" RIG-FINAL-MARKER stop 20
rigRun 1000 3
rigAssert "a run with no CheckList file gets no CheckList paragraph" "$( rigHolds "$rigScenarioDir/req.3" 'Your CheckList as the tooling keeps it now' )" no
rigAssert "a run with no dispatch item gets no Decisions paragraph" "$( rigHolds "$rigScenarioDir/req.3" 'The Decisions of your dispatch item' )" no
rigAssert "the handover alone is carried" "$( rigHolds "$rigScenarioDir/req.3" 'RIG-SUMMARY-MARKER' )" yes
rigVerdict "no state on disk, the handover alone"

## The negative control, and the reason a green run here cannot be a vacuous one: the same probes against the same canned rounds, with the threshold off.
rigStart threshold-disabled
rigToolStream "$rigScenarioDir/res.1" 5000
rigTextStream "$rigScenarioDir/res.2" RIG-SUMMARY-MARKER stop 20
rigRun 0 3
rigAssert "the run ends normally"            "$rigRunStatus" 0
rigAssert "two rounds were requested"        "$rigRoundCount" 2
rigAssert "no threshold was announced"       "$( rigHolds "$rigScenarioDir/err" 'context threshold reached' )" no
rigAssert "no fresh leg was announced"       "$( rigHolds "$rigScenarioDir/err" 'original task verbatim plus the summary above' )" no
rigAssert "round 2 kept its tools"           "$( rigHolds "$rigScenarioDir/req.2" '"tool_choice":"none"' )" no
rigAssert "no third round was requested"     "$( if [ -f "$rigScenarioDir/req.3" ] ; then printf yes ; else printf no ; fi )" no
rigVerdict "the threshold is disabled -- every restart assertion the other way"

rigStart summary-empty
rigSpawnRoot="$rigScenarioDir" rigSpawnId="rig-summary-empty" rigAgent=magic-coordinator
mkdir -p "$rigScenarioDir/.local/agents/sessions/rig-summary-empty"
printf -- '- [x] RIG-SUMMARY-CHECKLIST-MARKER a step this run already finished\n' > "$rigScenarioDir/.local/agents/sessions/rig-summary-empty/magic-coordinator.checklist.md"
rigToolStream "$rigScenarioDir/res.1" 5000
rigTextStream "$rigScenarioDir/res.2" "" length 20
rigRun 1000 3
rigSpawnRoot="" rigSpawnId="" rigAgent=""
rigAssert "the run ends cut short and reported"             "$rigRunStatus" 3
rigAssert "two rounds were requested"                       "$rigRoundCount" 2
rigAssert "the handback names the empty summarise step"     "$( rigHolds "$rigScenarioDir/out" 'the summarise step produced no text' )" yes
rigAssert "the handback names the finish reason"            "$( rigHolds "$rigScenarioDir/out" 'finish_reason=length' )" yes
rigAssert "the handback names the state on disk"            "$( rigHolds "$rigScenarioDir/out" 'Your CheckList as the tooling keeps it now (magic-coordinator.checklist.md)' )" yes
rigAssert "the handback carries the checklist"              "$( rigHolds "$rigScenarioDir/out" 'RIG-SUMMARY-CHECKLIST-MARKER' )" yes
rigAssert "the empty summarise step is not an error"        "$( grep -c '^⛔ ERROR' "$rigScenarioDir/err" || : )" 0
rigVerdict "the summarise step produces nothing -- the run hands back the state on disk"

rigStart restart-bound
rigToolStream "$rigScenarioDir/res.1" 5000
rigTextStream "$rigScenarioDir/res.2" RIG-SUMMARY-MARKER stop 20
rigToolStream "$rigScenarioDir/res.3" 5000
rigTextStream "$rigScenarioDir/res.4" RIG-FINAL-MARKER stop 20
rigRun 1000 1
rigAssert "the run ends cut-short-but-reported"      "$rigRunStatus" 3
rigAssert "four rounds were requested"               "$rigRoundCount" 4
rigAssert "the one restart was announced as 1 of 1"  "$( rigHolds "$rigScenarioDir/err" 'summarising for restart 1 of 1' )" yes
rigAssert "the fresh leg was announced"              "$( rigHolds "$rigScenarioDir/err" 'original task verbatim plus the summary above' )" yes
rigAssert "the spent budget was announced"           "$( rigHolds "$rigScenarioDir/err" 'with no restart left' )" yes
rigAssert "the closing round withdrew the tools"     "$( rigHolds "$rigScenarioDir/req.4" '"tool_choice":"none"' )" yes
rigAssert "the closing round's answer is the result" "$( cat "$rigScenarioDir/out" )" RIG-FINAL-MARKER
rigVerdict "the restart bound is spent -- closing round, exit 3"

## No bound set, so no bound: four restarts. The default is 12, so this scenario names 0, and its assertions stand.
rigStart restart-unbounded
for rigLeg in 1 3 5 7 ; do
	rigToolStream "$rigScenarioDir/res.$rigLeg" 5000
	rigTextStream "$rigScenarioDir/res.$(( rigLeg + 1 ))" RIG-SUMMARY-MARKER stop 20
done
rigTextStream "$rigScenarioDir/res.9" RIG-FINAL-MARKER stop 20
rigRun 1000 0
rigAssert "the run ends normally"                    "$rigRunStatus" 0
rigAssert "nine rounds were requested"               "$rigRoundCount" 9
rigAssert "the fourth restart was announced"         "$( rigHolds "$rigScenarioDir/err" 'summarising for restart 4' )" yes
rigAssert "no restart was counted against a bound"   "$( rigHolds "$rigScenarioDir/err" 'summarising for restart 1 of' )" no
rigAssert "no budget was announced as spent"         "$( rigHolds "$rigScenarioDir/err" 'with no restart left' )" no
rigAssert "the fresh leg's own answer is the result" "$( cat "$rigScenarioDir/out" )" RIG-FINAL-MARKER
rigVerdict "no restart bound unless one is set"

## The Scaleway leaf's own declared window, 256000, reached through the real leaf: the fake curl first on PATH is what keeps its real endpoint unreached, and both credential names are literals so a real key in this environment never enters the process.
rigScalewayRun(){ ## this round's total_tokens, a preset threshold in PRESET_CONTEXT_MAX_SIZE (optional)
	rigToolStream "$rigScenarioDir/res.1" "$1"
	rigTextStream "$rigScenarioDir/res.2" RIG-SUMMARY-MARKER stop 20
	rigTextStream "$rigScenarioDir/res.3" RIG-FINAL-MARKER stop 20
	rigRunStatus=0
	env RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir" MDAT_HARNESS_CONTEXT_TOKENS="" \
		HARNESS_MODEL_LIGHT="" HARNESS_MODEL_MAIN="" \
		SCALEWAY_API_KEY="rig-not-a-credential" ${2:+PRESET_CONTEXT_MAX_SIZE="$2"} \
		"$rigScalewayHarness" --access-root "$rigScenarioDir" RIG-TASK-MARKER \
		> "$rigScenarioDir/out" 2> "$rigScenarioDir/err" || rigRunStatus=$?
	rigRoundCount="$( cat "$rigScenarioDir/round" )"
	[ "$rigRoundCount" != 0 ] || rigRefuse "the Scaleway leaf issued no request at all, so this scenario exercised nothing"
}
rigStart scaleway-under-window
## The boundary moves with the growth reserve: the trigger fires at the prompt plus the growth one round adds, and the threshold is capped 5% of the window under the window less the output: on this 256000 window with a 32768 output that is 210432, so the prompt that trips it is 210432 less 8192 (HARNESS_SUMMARY_TOKENS) = 202240.
rigScalewayRun 202239
rigAssert "a round just under the growth reserve does not trip"  "$( rigHolds "$rigScenarioDir/err" 'context threshold reached' )" no
rigAssert "the Scaleway leaf is the one that ran"    "$( rigHolds "$rigScenarioDir/err" 'Scaleway' )" yes
rigStart scaleway-at-window
rigScalewayRun 202240
rigAssert "a round at the reserve plus one round's growth trips"  "$( rigHolds "$rigScenarioDir/err" 'at or over 210432' )" yes
rigAssert "and the leg restarted onto its summary"   "$( cat "$rigScenarioDir/out" )" RIG-FINAL-MARKER
rigVerdict "the Scaleway leaf's own 256000 window governs, not a chosen 900000"

## The preset's own number is the threshold: PRESET_CONTEXT_MAX_SIZE set here to 1000 on a leaf whose window is 256000, a round at 1000 must trip, and the start must say both numbers because the run will restart early.
rigStart scaleway-preset-threshold
rigScalewayRun 1000 1000
rigAssert "the preset's 1000, not the leaf's 256000, is the threshold" "$( rigHolds "$rigScenarioDir/err" 'at or over 1000' )" yes
rigAssert "a round well under the window still restarts"              "$( rigHolds "$rigScenarioDir/err" 'original task verbatim plus the summary above' )" yes
rigAssert "the early restart was warned of at start"                  "$( rigHolds "$rigScenarioDir/err" 'restart threshold far below the service' )" yes
rigAssert "with both numbers named"                                   "$( rigHolds "$rigScenarioDir/err" '1000 tokens against 256000' )" yes
rigAssert "and what it costs, in words"                               "$( rigHolds "$rigScenarioDir/err" 'will summarise-and-restart early' )" yes
rigVerdict "the preset's context size is the restart threshold, and a far-below one is warned of"
rigStart scaleway-preset-normal
rigScalewayRun 100000 100000
rigAssert "a preset threshold under half the window warns"            "$( rigHolds "$rigScenarioDir/err" 'restart threshold far below the service' )" yes
rigVerdict "a preset threshold under half the window is warned of"
rigStart scaleway-no-preset
rigScalewayRun 223232
rigAssert "with no preset value the leaf's window governs, and no warning" "$( rigHolds "$rigScenarioDir/err" 'restart threshold far below the service' )" no
rigVerdict "with no preset value the leaf's window governs, and nothing warns"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ RESTART CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_RESTART: OK (%d scenarios, %d assertions, offline)\n' "$rigScenarioCount" "$rigPassCount"
