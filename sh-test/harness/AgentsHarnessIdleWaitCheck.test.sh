#!/usr/bin/env bash
## Behavioural check on `--idle-wait` of the model path (F10.5 gate B of the refactorings epic), run through the real core and the
## Anthropic Messages wire against a fake `curl` replaying canned streams, which records each request body, and through the real
## ThisSession operation (DistroAgentsSession.fn.sh --idle-wait) that the model's own Bash call makes. The call WRITES A REQUEST; the
## harness reads it at the end of the round, when the round is whole, waits there -- in its own process, as the Wait tool waits, so a
## dismissal, the seat and the review limit are the Wait tool's -- and on an arrival puts the conversation back to the run's checkpoint
## (`opening` where the run holds it, else `armed`) with the arrival as the next input. The model spends nothing while it waits, and its
## context does not grow by the rounds of the work it has done. Held:
##   1. an arrival returns the run to `armed`, and the request that follows is the first request through the end of the prefetch block,
##      byte for byte (the input token cache), the task block holding the task and the arrival
##   2. an arrival returns the run to `opening` where it holds it: the request that follows is the request at the checkpoint, byte for
##      byte, then the arrival as a user message; the work between is not in the conversation, the file it wrote is still there
##   3. the task block is the task itself and the one input of this cycle: a second return does not carry the first's (the new dispatch
##      of a rewind, `--executor-checkpoint-rewind --from-stdin`, given twice), for the init kind and for the count kind
##   4. a wait that comes back with no arrival because the CALL named a bound (a TIMEOUT) returns nothing: the model is told so, and
##      its conversation stays (the keepalive of no bound is item 8)
##   5. so does a wait that could not be made, and a wait of a session that is dismissed (the DISMISSED is the model's to read)
##   6. a run with no declared scan waits on the floor alone; a run with a scan waits on the floor and the scan
##   7. a run that holds no snapshot (after `exit`) takes the arrival as a message, and is told nothing was returned
##   8. a quiet round of the session's wait wakes the model with a keepalive: the conversation returns to the armed prefix and the
##      next turn is the first request through that prefix plus the keepalive, so the input cache stays alive
##   9. the spawner has given the run the report of its declared scan (it keeps the scan's pointer at that report): the first --idle-wait
##      does not wake on it. Without the pointer (1 to 7) the first --idle-wait wakes on the report the scan has
##  10. the prompt-cache line of round 1 (F10.7) is printed for round 1 of each leg -- the run's first, and the first after each rewind or wake --
##      and not for the rounds between, so that the last such line of a run's log is the cache's figure at its last wake: the work-duty's lifetime
##      reads it (a wake that read nothing from the cache ends the duty after 20 idle minutes, AgentsToolsScheduleDutyCache)
##  11. a message for the run in its session thread, with the wake marker its sender writes, wakes the idle-wait at once (within 5 s)
##  12. a duty's dispatch holds no scan text, so no request holds the scan of the start: not the first, and not the one after a rewind, for the
##      init kind and for the count kind
##  13. the duty sees its scan before the wait starts: where the wait returns on its declared scan alone, in its first poll round, the conversation is
##      NOT returned. The model is told its wait has not started and is given the lines of the scan that the view it was given lacks. That return
##      counts as the report given, so the next wait starts from it. A return with another source beside the scan, one in a later poll round, and
##      the third in a row, return the conversation as before
##  14. the idle wait decides its own return: the Wait it makes inside leaves no floor-rewind request behind (AgentsHarnessWaitFloorRewind), so a
##      duty whose last round is at or above half its restart threshold is not rewound a round after a seen return, nor a second time a round
##      after an ordinary idle arrival. The model's own Wait tool keeps its floor rewind on the same arrival
##  15. an open item of a work duty's list never holds its rewind once the duty declares it: a duty that holds a checkpoint and calls its idle wait
##      with the count of its pending items (checklist_pending_count, as a handback declares it), and has written its state note in the cycle, is
##      returned to the checkpoint at once, with no wait made, and the next input carries the open items. With no count, a wrong count, no state
##      note written, or an item in progress (work in hand), the items come back into the conversation, with one sentence that says what to do. The same list unchanged at the next idle wait
##      is returned as it was, with no second rewind. A list that changed is rewound again. Controls: a session that is no duty, a duty whose only
##      open item is the list's own wait item or one due later
##  16. the harness says once, on a tool result, when a duty's cycle has filled its context half-way: when the last round's prompt has grown to the
##      midpoint between the cycle's first round's prompt and the restart threshold. Once a cycle, again after a rewind. A session that is no duty is
##      told nothing, nor is a run whose provider reports no prompt sizes
##  17. a duty returned on a message takes the scan its routine declares again, so its scan file is the scan of this cycle (AgentsHarnessScanFill)
## Offline by construction: no socket, no credential; a call to anything but the model is refused and logged.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigSession="${rigHere%/sh-lib}/sh-scripts/DistroAgentsSession.fn.sh"
rigKind="${rigHere%/sh-lib}/skillset/magic-team/magic-team/magic-team.standalone.routine.md"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -f "$rigSession" ] || rigRefuse "ThisSession not found at the origin this workspace resolves: $rigSession"
[ -f "$rigKind" ] || rigRefuse "the standalone routine is not in the package: $rigKind"
[ -f "$rigHere/harness/AgentsHarnessCheckpoint.include" ] || rigRefuse "the checkpoint include is not in the package: $rigHere/harness/AgentsHarnessCheckpoint.include"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessIdleWaitCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home"
cp "$rigTest/check-fixtures/harness-idle-wait.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package: sh-test/check-fixtures/harness-idle-wait.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
[ "$( PATH="$rigTmp/bin:/usr/bin:/bin" command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigIn(){ ## text, needle -- yes where the text holds the needle
	case "$1" in
		*"$2"*) printf 'yes' ;;
		*) printf 'no' ;;
	esac
}
rigCount(){ ## file, text -- how many times the file holds the text
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C grep -o -F -- "$2" "$1" | awk 'END { print NR + 0 ; }'
}
rigSame(){ ## two files -- same or differs
	cmp -s "$1" "$2" 2> /dev/null && printf same || printf differs
}
rigUpTo(){ ## file, text -- the checksum of the file's bytes before the first place that holds the text
	local upToAt
	upToAt="$( LC_ALL=C grep -b -o -F -- "$2" "$1" 2> /dev/null | sed -n 1p | cut -d : -f 1 )"
	[ -n "$upToAt" ] || { printf 'no-such-place' ; return 0 ; }
	head -c "$upToAt" "$1" | cksum | cut -d ' ' -f 1
}

## The skillset of the rig: the team's files with the standalone kind routine, a member, and routines of one participant -- one that
## declares a scan, one that declares none; both allow the checkpoint operations. `--idle-wait` needs no allows: of its own.
rigSkills="$rigTmp/skills"
mkdir -p "$rigSkills/magic-team" "$rigSkills/rig-a"
printf 'RIG-TEAM-COMMON-LINE one two\n' > "$rigSkills/magic-team/magic-team.basic.md"
printf '# Nothing stops on its own\n\nRIG-TEAM-SECTION\n' > "$rigSkills/magic-team/magic-team.armed.md"
printf -- '---\nname: magic-team\n---\nteam skill\n' > "$rigSkills/magic-team/SKILL.md"
cp "$rigKind" "$rigSkills/magic-team/" || rigRefuse "the standalone routine could not be copied into the rig"
printf -- '---\nmaintainers: rig\n---\nRIG-A-BASIC own words\n' > "$rigSkills/rig-a/rig-a.basic.md"
printf -- '---\nstatus: rig\n---\nRIG-A-ARMED-BODY\n' > "$rigSkills/rig-a/rig-a.armed.md"
printf -- '---\nname: rig-a\n---\nmember skill\n' > "$rigSkills/rig-a/SKILL.md"
rigRoutine(){ ## short name, scan line ('' for none declared)
	{
		printf -- '---\ntype: routine\nexecutors: rig-a\nmaintainers: magic-coordinator\ninvitees: none\nrequires-session-kind: standalone\n'
		[ -z "$2" ] || printf 'input-scan-def: %s\n' "$2"
		printf 'access-control: executors:allow-tool:--executor-checkpoint-push,executors:allow-tool:--executor-checkpoint-rewind,executors:allow-tool:--executor-checkpoint-exit\n'
		printf -- '---\n# magic-team.%s.routine — the actual procedure\n\n# Summary\n\nA rig routine.\n\n# Opening steps\n\n1. **rig-open**: open.\n\n# Steps\n\n1. **rig-work**: work.\n\n# Closure steps\n\n1. **rig-close**: close.\n\n' "$1"
		printf "# Routine's local procedures\n\nNone.\n\n# Routine's local rules\n\nNone.\n\n# Routine-specific tooling\n\nNone.\n\n# Maintainer Notes\n\nNone.\n"
	} > "$rigSkills/magic-team/magic-team.$1.routine.md"
}
rigRoutine rigduty grooming
rigRoutine rigquiet ''

rigSpawn="rig-spawn-idle"
rigDir="" rigWs="" rigSandbox="" rigStore=""
rigScene(){ ## scene name, routine short name
	rigDir="$rigTmp/$1" ; rigWs="$rigTmp/ws-$1" ; rigSandbox="$rigDir/sandbox" ; rigStore="$rigWs/.local/agents/sessions/$rigSpawn"
	mkdir -p "$rigDir" "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned/rig" "$rigSandbox/input" "$rigSandbox/output"
	printf '0' > "$rigDir/round"
	printf -- '---\nspawn-id: %s\nsession-id: %s\nroutine: magic-team.%s.routine.md\nstatus: spawn-started\n---\n\n# Spawn session: %s\n' "$rigSpawn" "$rigSpawn" "$2" "$rigSpawn" > "$rigWs/.local/agents/spawned/rig/$rigSpawn.spawn.md"
	cp "$rigWs/.local/agents/spawned/rig/$rigSpawn.spawn.md" "$rigSandbox/$rigSpawn.spawn.md"
}
rigTextStream(){ ## canned-stream file, content
	{
		printf 'event: message_start\ndata: {"type":"message_start","message":{"id":"msg_rig2","type":"message","role":"assistant","content":[],"usage":{"input_tokens":60,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,"output_tokens":1}}}\n\n'
		printf 'event: content_block_start\ndata: {"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}\n\n'
		printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"%s"}}\n\n' "$2"
		printf 'event: content_block_stop\ndata: {"type":"content_block_stop","index":0}\n\n'
		printf 'event: message_delta\ndata: {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":5}}\n\n'
		printf 'event: message_stop\ndata: {"type":"message_stop"}\n\n'
	} > "$1"
}
rigEsc(){ ## a JSON text as a JSON string's content
	printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
}
rigToolStream(){ ## canned-stream file, then name and input JSON for each call of the turn
	local streamFile="$1" streamIndex=0
	shift
	{
		printf 'event: message_start\ndata: {"type":"message_start","message":{"id":"msg_rig1","type":"message","role":"assistant","content":[],"usage":{%s"output_tokens":1}}}\n\n' "$( [ "${rigPromptTokens:-}" = none ] || printf '"input_tokens":%s,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,' "${rigPromptTokens:-100}" )"
		while [ $# -ge 2 ] ; do
			printf 'event: content_block_start\ndata: {"type":"content_block_start","index":%s,"content_block":{"type":"tool_use","id":"toolu_RIG%s","name":"%s","input":{}}}\n\n' "$streamIndex" "$streamIndex" "$1"
			printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":%s,"delta":{"type":"input_json_delta","partial_json":"%s"}}\n\n' "$streamIndex" "$( rigEsc "$2" )"
			printf 'event: content_block_stop\ndata: {"type":"content_block_stop","index":%s}\n\n' "$streamIndex"
			streamIndex=$(( streamIndex + 1 )) ; shift 2
		done
		printf 'event: message_delta\ndata: {"type":"message_delta","delta":{"stop_reason":"tool_use"},"usage":{"output_tokens":40}}\n\n'
		printf 'event: message_stop\ndata: {"type":"message_stop"}\n\n'
	} > "$streamFile"
}
rigOp(){ ## operation word and arguments -- the Bash call that makes it, in the scene's folder
	printf '{"cwd":"%s","command":"bash \\"%s\\" %s"}' "$rigDir" "$rigSession" "$*"
}
rigOpText(){ ## text, operation word and arguments -- the Bash call that makes it with the text on its standard input
	printf '{"cwd":"%s","command":"printf %%s %s | bash \\"%s\\" %s"}' "$rigDir" "$1" "$rigSession" "${*:2}"
}
rigWorkJson(){ ## file name -- the Write call that makes a file of the run's own
	printf '{"file_path":"%s/%s","content":"RIG-WORK"}' "$rigDir" "$1"
}
rigPrefetch="on"
rigRun(){ ## further harness arguments
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_SESSION_ID="$rigSpawn" MDAT_SPAWN_AGENT=rig-a MDAT_SPAWN_SANDBOX_ROOT="$rigSandbox" MDAT_HARNESS_PREFETCH="$rigPrefetch" RIG_SCENARIO="$rigDir" \
MDAT_HARNESS_MAX_QUIET_ROUNDS="${MDAT_HARNESS_MAX_QUIET_ROUNDS:-20}" \
		HARNESS_PROVIDER_NAME="idle-wait rig" HARNESS_SELF_NAME="AgentsHarnessIdleWaitCheck.test.sh" HARNESS_WIRE="AnthropicMessages" HARNESS_CREDENTIAL_NAMES="none" \
		HARNESS_ENDPOINT="https://harness-idle-wait.invalid/v1/messages" HARNESS_HOST="harness-idle-wait.invalid" HARNESS_EXTRA_HEADERS="anthropic-version: 2023-06-01" \
		HARNESS_MODEL_LIGHT="rig-light" HARNESS_MODEL_MAIN="rig-main" HARNESS_TOKEN_LIGHT="rig-not-a-credential" HARNESS_TOKEN_MAIN="rig-not-a-credential" \
		HARNESS_OUTPUT_TOKENS_LIGHT="4101" HARNESS_OUTPUT_TOKENS_MAIN="4202" MDAT_HARNESS_CONTEXT_TOKENS="${rigContextTokens:-0}" MDAT_HARNESS_MAX_RESTARTS=1 \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 240 -- bash "$rigHarness" --agent rig-a --access-root "$rigDir" "$@" RIG-TASK-MARKER ${rigTaskExtra:+"$rigTaskExtra"} ) > "$rigDir/out" 2> "$rigDir/err"
	rigRunStatus=$?
	[ "$( cat "$rigDir/round" )" != 0 ] || rigRefuse "the harness issued no request at all -- its stderr: $( head -5 "$rigDir/err" )"
}
rigHeld(){ ## the names of the snapshots the run's store holds, in order, space-joined
	LC_ALL=C awk -F '\t' 'NF { printf "%s%s", sep, $1 ; sep = " " ; }' "$rigStore/snapshots" 2> /dev/null
}
rigOther(){ ## how many calls to anything but the model the rig refused
	[ -f "$rigDir/curl.other.log" ] && LC_ALL=C awk 'END { print NR + 0 ; }' "$rigDir/curl.other.log" || printf 0
}
rigArrival='state-and-lock (routine-grooming)'

echo "-- 1. an arrival returns the run to armed --"
rigScene to-armed rigduty
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait )"
rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun
rigAssert "the run ends normally, in two requests"                                       "$rigRunStatus:$( cat "$rigDir/round" )" 0:2
rigAssert "the arrival is the scan's report, and it is in the request after the return"   "$( rigCount "$rigDir/req.1" "$rigArrival" ):$( rigCount "$rigDir/req.2" "$rigArrival" )" 0:1
rigAssert "the request after the return is the first request, through the prefetch block, and has the arrival" "$( rigUpTo "$rigDir/req.1" RIG-TASK-MARKER ):$( rigUpTo "$rigDir/req.2" RIG-TASK-MARKER ):$( rigCount "$rigDir/req.2" "$rigArrival" )" "$( rigUpTo "$rigDir/req.1" RIG-TASK-MARKER ):$( rigUpTo "$rigDir/req.1" RIG-TASK-MARKER ):1"
rigAssert "the prefetch block, and the cache marker at its end, are in it as they were"    "$( rigCount "$rigDir/req.2" 'RIG-A-ARMED-BODY' ):$( rigCount "$rigDir/req.2" '"cache_control":{"type":"ephemeral"' ):$( rigCount "$rigDir/req.2" 'toolu_RIG' )" 1:3:0
rigAssert "the task is in it once, and nothing of the call that waited"                    "$( rigCount "$rigDir/req.2" RIG-TASK-MARKER ):$( rigCount "$rigDir/req.2" 'toolu_RIG' ):$( rigCount "$rigDir/req.2" 'OK: --idle-wait' )" 1:0:0
rigAssert "it says where the run is, and that the files are as the work left them"         "$( rigIn "$( cat "$rigDir/req.2" )" 'returned to its checkpoint armed' ):$( rigIn "$( cat "$rigDir/req.2" )" 'files' )" yes:yes
rigAssert "the Wait tool's own next step is not carried: it is not a Wait that goes on"     "$( rigCount "$rigDir/req.2" 'this message interrupts your wait' ):$( rigCount "$rigDir/req.2" 'WAIT-RESULT: RECEIVED' )" 0:1
rigAssert "the snapshots the run holds are as they were: armed, after the return"          "$( rigHeld ):$( rigCount "$rigDir/req.2" "$rigArrival" )" armed:1
rigAssert "the run says it waited and returned"                                           "$( rigIn "$( cat "$rigDir/err" )" 'idle-wait' ):$( rigIn "$( cat "$rigDir/err" )" 'rewound' )" yes:yes
rigAssert "a new leg of the kept context is opened"                                       "$( LC_ALL=C grep '"type":"context"' "$rigSandbox/context.jsonl" 2> /dev/null | LC_ALL=C grep -c '"leg":2,' )" 1
rigAssert "nothing but the model was called"                                              "$( rigOther )" 0
rigAssert "the cache line of round 1 is printed at the first request and again at the first request after the wake (10)" "$( rigCount "$rigDir/err" 'shared prefix -- round 1 ' )" 2

echo "-- 2. an arrival returns the run to opening, where it holds it --"
rigScene to-opening rigduty
rigToolStream "$rigDir/res.1" Bash "$( rigOp --executor-checkpoint-push opening )"
rigToolStream "$rigDir/res.2" Write "$( rigWorkJson work.txt )"
rigToolStream "$rigDir/res.3" Bash "$( rigOp --idle-wait )"
rigTextStream "$rigDir/res.4" RIG-DONE ; rigRun
rigAssert "four requests"                                                                 "$rigRunStatus:$( cat "$rigDir/round" )" 0:4
rigAssert "the snapshots, after the return: armed, opening (the stack is kept up to it)"   "$( rigHeld ):$( rigCount "$rigDir/req.4" "$rigArrival" )" "armed opening:1"
rigAssert "the work between is not in the conversation any more"                          "$( rigCount "$rigDir/req.3" 'RIG-WORK' ):$( rigCount "$rigDir/req.4" 'RIG-WORK' )" 1:0
rigAssert "but the file it wrote is still there: only the conversation returns"           "$( cat "$rigDir/work.txt" 2> /dev/null ):$( rigCount "$rigDir/req.4" "$rigArrival" )" RIG-WORK:1
rigAssert "the request after the return holds the checkpoint's whole conversation, then the arrival" "$( head -c "$(( $( wc -c < "$rigDir/req.2" ) - 8 ))" "$rigDir/req.2" | cksum | cut -d ' ' -f 1 ):$( rigCount "$rigDir/req.4" "$rigArrival" )" "$( head -c "$(( $( wc -c < "$rigDir/req.2" ) - 8 ))" "$rigDir/req.4" | cksum | cut -d ' ' -f 1 ):1"
rigAssert "the arrival says where the run is"                                             "$( rigIn "$( cat "$rigDir/req.4" )" 'returned to its checkpoint opening' )" yes

echo "-- 3. the task block is the task and the one input of this cycle --"
rigScene dispatch-init rigduty
rigToolStream "$rigDir/res.1" Bash "$( rigOpText 'DISPATCH-O$(printf N)E' --executor-checkpoint-rewind armed --from-stdin )"
rigToolStream "$rigDir/res.2" Bash "$( rigOpText 'DISPATCH-TW$(printf O)' --executor-checkpoint-rewind armed --from-stdin )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigAssert "the first dispatch is in the second request, with the task"                    "$( rigCount "$rigDir/req.2" DISPATCH-ONE ):$( rigCount "$rigDir/req.2" RIG-TASK-MARKER )" 1:1
rigAssert "the second return carries the second dispatch and not the first"               "$( rigCount "$rigDir/req.3" DISPATCH-TWO ):$( rigCount "$rigDir/req.3" DISPATCH-ONE ):$( rigCount "$rigDir/req.3" RIG-TASK-MARKER )" 1:0:1
rigAssert "both are the first request through the prefetch block"                         "$( rigUpTo "$rigDir/req.2" RIG-TASK-MARKER ):$( rigUpTo "$rigDir/req.3" RIG-TASK-MARKER ):$( rigCount "$rigDir/req.3" DISPATCH-TWO )" "$( rigUpTo "$rigDir/req.1" RIG-TASK-MARKER ):$( rigUpTo "$rigDir/req.1" RIG-TASK-MARKER ):1"
rigScene dispatch-count rigduty
rigToolStream "$rigDir/res.1" Bash "$( rigOp --executor-checkpoint-push opening )"
rigToolStream "$rigDir/res.2" Bash "$( rigOpText 'DISPATCH-O$(printf N)E' --executor-checkpoint-rewind opening --from-stdin )"
rigToolStream "$rigDir/res.3" Bash "$( rigOpText 'DISPATCH-TW$(printf O)' --executor-checkpoint-rewind opening --from-stdin )"
rigTextStream "$rigDir/res.4" RIG-DONE ; rigRun
rigAssert "the count kind: the dispatch is a message after the checkpoint, the second not carrying the first" "$( rigCount "$rigDir/req.3" DISPATCH-ONE ):$( rigCount "$rigDir/req.4" DISPATCH-TWO ):$( rigCount "$rigDir/req.4" DISPATCH-ONE )" 1:1:0
rigAssert "and the checkpoint's own conversation stays whole under it, and the file is spent" "$( head -c "$(( $( wc -c < "$rigDir/req.2" ) - 8 ))" "$rigDir/req.2" | cksum | cut -d ' ' -f 1 ):$( rigCount "$rigDir/req.4" DISPATCH-TWO ):$( [ -e "$rigStore/checkpoint.dispatch" ] && printf kept || printf spent )" "$( head -c "$(( $( wc -c < "$rigDir/req.2" ) - 8 ))" "$rigDir/req.4" | cksum | cut -d ' ' -f 1 ):1:spent"

echo "-- 4. a wait with no arrival returns nothing --"
rigScene quiet rigduty
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait )"
rigToolStream "$rigDir/res.2" Bash "$( rigOp --idle-wait --wait-timeout 1 )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigAssert "three requests, the second wait ended quiet"                                   "$rigRunStatus:$( cat "$rigDir/round" )" 0:3
rigAssert "the conversation stays: the call and its answer are in the request"            "$( rigCount "$rigDir/req.3" 'toolu_RIG0' ):$( rigCount "$rigDir/req.3" 'OK: --idle-wait' )" "2:1"
rigAssert "the model is told the wait ended with nothing and that nothing was returned"   "$( rigIn "$( cat "$rigDir/req.3" )" 'WAIT-RESULT: TIMEOUT' ):$( rigIn "$( cat "$rigDir/req.3" )" 'not returned' )" yes:yes
rigAssert "and how to go on waiting"                                                      "$( rigIn "$( cat "$rigDir/req.3" )" 'Call --idle-wait again' )" yes
rigAssert "a quiet wait is no wake: the line is printed at the first request and after the first wait's arrival, not after the quiet one (10)" "$( rigCount "$rigDir/err" 'shared prefix -- round 1 ' )" 2

echo "-- 5. what it waits on --"
rigScene floor rigquiet
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --wait-timeout 1 )"
rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun
rigAssert "a run with no declared scan waits on the floor alone, and says so"              "$( rigIn "$( cat "$rigDir/err" )" 'idle-wait -- waiting on the floor' ):$( rigIn "$( cat "$rigDir/err" )" 'scan:' )" yes:no
rigAssert "it ended with no arrival, and the conversation was not returned"               "$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigIn "$( cat "$rigDir/req.2" )" 'not returned' )" 2:yes
rigAssert "it reads the floor alone: no team channel is read for it, and none is reported unread to the model" "$( rigCount "$rigDir/req.2" 'WAIT-NEVER-READ' ):$( rigCount "$rigDir/err" 'slack-read' ):$( rigCount "$rigDir/req.2" 'WAIT-RESULT: TIMEOUT' )" "$( rigCount "$rigDir/req.1" 'WAIT-NEVER-READ' ):0:$(( $( rigCount "$rigDir/req.1" 'WAIT-RESULT: TIMEOUT' ) + 1 ))"
rigAssert "the run with a scan says the floor and the scan"                               "$( rigIn "$( cat "$rigTmp/to-armed/err" )" 'waiting on the floor and scan:grooming' )" yes

echo "-- 6. a wait that could not be made, and a session that is dismissed --"
rigScene dismissed rigduty
mkdir -p "$rigStore" ; printf 'rig-boss\n' > "$rigStore/dismissed"
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait )"
rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun
rigAssert "a dismissal is not an arrival: the conversation stays and the model reads it"   "$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigIn "$( cat "$rigDir/req.2" )" 'WAIT-RESULT: DISMISSED' ):$( rigIn "$( cat "$rigDir/req.2" )" 'you are dismissed' )" 2:yes:yes
rigAssert "and the arrival of the scan is not shown with it"                              "$( rigCount "$rigDir/req.2" 'WAIT-RESULT: DISMISSED' ):$( rigCount "$rigDir/req.2" "$rigArrival" )" 1:0

echo "-- 7. a run that holds no snapshot --"
rigScene nosnap rigduty
rigToolStream "$rigDir/res.1" Bash "$( rigOp --executor-checkpoint-exit )"
## The bound is a minute, not the speed of this machine: the scan of the routine is a real one, and the wait returns as soon as it has read it.
rigToolStream "$rigDir/res.2" Bash "$( rigOp --idle-wait --wait-timeout 60 )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigAssert "the arrival comes as a message; the conversation holds the calls before it"    "$( rigCount "$rigDir/req.3" "$rigArrival" ):$( rigCount "$rigDir/req.3" '"type":"tool_result"' )" 1:2
rigAssert "and the model is told no snapshot is held and nothing was returned"            "$( rigIn "$( cat "$rigDir/req.3" )" 'no snapshot is held' ):$( rigIn "$( cat "$rigDir/req.3" )" 'not returned' )" yes:yes
rigAssert "an arrival with no conversation returned is a wake too: the cache line of round 1 is printed again after it (10)" "$( rigCount "$rigDir/err" 'shared prefix -- round 1 ' )" 2

echo "-- 8. a quiet round wakes the model with a keepalive, and returns it to the armed prefix --"
rigScene loop rigquiet
printf 'WAIT_ROUND_SECONDS=2\n' > "$rigWs/.local/.agents/magic-team.agent.env"
## The dismissal comes after the second keepalive round, so what is held is the order of the rounds and not the speed of this machine.
## It lands once the third request is recorded, before the third wait starts: a two-second round can not end ahead of it.
( rigTries=0 ; until { [ "$( LC_ALL=C grep -c -F 'waking the model with a keepalive' "$rigDir/err" 2> /dev/null )" -ge 2 ] && [ -e "$rigDir/req.3" ] ; } || [ "$rigTries" -ge 2400 ] ; do sleep 0.1 ; rigTries=$(( rigTries + 1 )) ; done ; mkdir -p "$rigStore" ; printf 'rig-boss\n' > "$rigStore/dismissed" ) &
rigLater=$!
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait )"
rigToolStream "$rigDir/res.2" Bash "$( rigOp --idle-wait )"
rigToolStream "$rigDir/res.3" Bash "$( rigOp --idle-wait )"
rigTextStream "$rigDir/res.4" RIG-DONE ; rigRun
wait "$rigLater" 2> /dev/null
rigAssert "two quiet service rounds wake the model with a keepalive; the dismissal then ends the wait and the run"  "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/err" 'waking the model with a keepalive' ):$( rigIn "$( cat "$rigDir/req.2" )" 'made its keepalive round' ):$( rigIn "$( cat "$rigDir/req.3" )" 'made its keepalive round' ):$( rigIn "$( cat "$rigDir/req.4" )" 'WAIT-RESULT: DISMISSED' )" "0:4:2:yes:yes:yes"
rigAssert "each keepalive returns the conversation to armed: the request is the first through the armed prefix, the task above it"  "$( rigUpTo "$rigDir/req.2" 'RIG-TASK-MARKER' ):$( rigUpTo "$rigDir/req.1" 'RIG-TASK-MARKER' ):$( rigCount "$rigDir/req.2" 'tool_result' ):$( rigIn "$( cat "$rigDir/req.2" )" 'task above is the one you already worked' )" "$( rigUpTo "$rigDir/req.1" 'RIG-TASK-MARKER' ):$( rigUpTo "$rigDir/req.1" 'RIG-TASK-MARKER' ):0:yes"
rigAssert "the quiet TIMEOUT is not in the conversation; the keepalive text is"  "$(( $( rigCount "$rigDir/req.2" 'WAIT-RESULT: TIMEOUT' ) - $( rigCount "$rigDir/req.1" 'WAIT-RESULT: TIMEOUT' ) )):$( rigCount "$rigDir/req.2" 'keepalive round' )" "0:1"
rigAssert "each keepalive wake prints the cache line of a new leg (round 1)"    "$( [ "$( rigCount "$rigDir/err" 'shared prefix -- round 1 ' )" -ge 3 ] && printf yes )" yes

echo "-- 9. the first idle-wait does not wake on the report the spawner already gave --"
rigScene seeded rigduty
## The spawner's own run of the scan (AgentsToolsInputScanDefRun), for this member and this session, as it makes it at a start, acting as
## the member (a scan's text can depend on who runs it: grooming's roster section is the coordinator's). A scan's first run in a
## workspace stores what it keeps: the rig runs it once to settle that, and the run the run is given is the second, so the world between
## the spawner's run and the wait is the one that is quiet.
cat > "$rigTmp/spawner-run.sh" << 'RIG_SPAWNER_RUN'
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.InputScanDef.include"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.include"
DistroAgentsTools(){ bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ; }
AgentsToolsInputScanDefRun "grooming" rig-a "$RIG_SESSION" "$RIG_SESSION" "$RIG_OUT"
RIG_SPAWNER_RUN
for rigPass in settle given ; do
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-a RIG_SESSION="$rigSpawn" RIG_OUT="$rigDir/input-scan.md" bash "$rigTmp/spawner-run.sh" ) > "$rigDir/spawner.out" 2> "$rigDir/spawner.err"
done
rigAssert "control: the spawner gave the run the scan's report, and kept its pointer"          "$( LC_ALL=C grep -c -F "$rigArrival" "$rigDir/input-scan.md" ):$( LC_ALL=C cat "$rigWs/.local/agents/sessions/$rigSpawn/session.chat.pointers" "$rigWs/.local/agents/member-pointers/rig-a.pointers" 2> /dev/null | LC_ALL=C grep -c '^scan:grooming:rig-a' )" 1:1
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --wait-timeout 3 )"
rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun
rigAssert "the first idle-wait finds nothing new: it ends quiet, and the model is told so"     "$rigRunStatus:$( cat "$rigDir/round" ):$( rigIn "$( cat "$rigDir/req.2" )" 'ended with no arrival' )" 0:2:yes
rigAssert "the report already given did not wake it: no arrival, nothing returned"             "$( rigCount "$rigDir/req.2" "$rigArrival" ):$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigCount "$rigDir/req.2" 'OK: --idle-wait' )" 0:2:1

echo "-- 11. a watched message wakes the idle-wait at once --"
rigScene message rigquiet
## Two seconds after the wait's reader is set up, a member posts to the run in its session thread and writes its wake marker, as the send operation does.
( rigTries=0 ; until [ -s "$rigStore/session.chat.pointers" ] || [ "$rigTries" -ge 120 ] ; do sleep 1 ; rigTries=$(( rigTries + 1 )) ; done ; sleep 2 ; cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.include"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.WakeMarker.include"
	printf "RIG-WATCHED-MESSAGE for rig-a" | AgentsToolsSessionChatAppend "$1" magic-coordinator rig-a "$( date +%s ).000100" local slack > /dev/null
	AgentsToolsWakeTouch rig-a magic-coordinator
	date +%s > "$2/posted"' rig-post "$rigSpawn" "$rigDir" ) &
rigLater=$!
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --wait-timeout 30 )"
rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun
wait "$rigLater" 2> /dev/null
rigWoke="$( date -r "$rigDir/req.2" +%s 2> /dev/null )"
rigAssert "the message is the arrival: the run returns to armed with it"                       "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" 'RIG-WATCHED-MESSAGE' ):$( rigIn "$( cat "$rigDir/req.2" )" 'returned to its checkpoint armed' )" 0:2:1:yes
## The wake is a one-second tick, so on a calm machine it is within 5 s of the post. On a busy one (a load average above 8) every process of the harness
## runs slower, so the bound is 20 s: still far under the 30 s bound a wait that missed the marker would end on. The delay is printed.
rigBound=5
rigLoad="$( uptime | LC_ALL=C sed -n 's/.*load averages*: *\([0-9]*\).*/\1/p' )"
[ "${rigLoad:-0}" -le 8 ] 2> /dev/null || rigBound=20
printf '  measured: the wake came %ss after the post (bound %ss, load %s)\n' "$(( rigWoke - $( cat "$rigDir/posted" 2> /dev/null || echo 0 ) ))" "$rigBound" "${rigLoad:-?}"
rigAssert "it woke within $rigBound s of the post, not at the 30 s bound"                          "$( [ -n "$rigWoke" ] && [ -s "$rigDir/posted" ] && [ $(( rigWoke - $( cat "$rigDir/posted" ) )) -le "$rigBound" ] && printf yes )" yes

echo "-- 10. twenty quiet rounds end a duty's idling, and a plain reply then ends the run --"
rigScene quietstop rigquiet
printf 'WAIT_ROUND_SECONDS=1\n' > "$rigWs/.local/.agents/magic-team.agent.env"
## Twenty keepalive rounds, then the plain reply that follows them. Nothing is dismissed and nothing arrives, so the only
## thing that can end the idling is the count itself. One canned stream a round, so a run that never stops idling asks for a
## stream the rig does not have, and its own failure is the red this scenario must not report as a pass.
rigQuietRound=1
while [ "$rigQuietRound" -le 20 ] ; do
	rigToolStream "$rigDir/res.$rigQuietRound" Bash "$( rigOp --idle-wait )"
	rigQuietRound=$(( rigQuietRound + 1 ))
done
rigTextStream "$rigDir/res.21" RIG-DONE ; rigRun
rigAssert "the twenty-first round is the plain reply, and the run ends normally" "$rigRunStatus:$( cat "$rigDir/round" )" 0:21
rigAssert "twenty keepalive rounds were taken, and not one more" "$( rigCount "$rigDir/err" 'waking the model with a keepalive' )" 20
rigAssert "the run stopped asking for work: no idle-wait follows the twentieth" "$( rigCount "$rigDir/req.21" 'OK: --idle-wait' )" "$( rigCount "$rigDir/req.20" 'OK: --idle-wait' )"
rigAssert "its own answer is the result, as a finished run's is" "$( cat "$rigDir/out" )" RIG-DONE
rigAssert "nothing but the model was called" "$( rigOther )" 0

echo "-- 11. the quiet bound is a name, and naming another moves the stop --"
rigScene quietknob rigquiet
printf 'WAIT_ROUND_SECONDS=1\n' > "$rigWs/.local/.agents/magic-team.agent.env"
## The same shape as scenario 10 with the bound named at 3 instead of the default 20, so an assertion counting the
## keepalive rounds tells the knob's value from the built-in one. The rig passes its own environment through to the run.
## The fourth round asks to idle again at the bound, which the wait's own guard refuses, and its refusal is the proof the
## guard reads the name rather than a built-in 20.
rigQuietRound=1
while [ "$rigQuietRound" -le 4 ] ; do
	rigToolStream "$rigDir/res.$rigQuietRound" Bash "$( rigOp --idle-wait )"
	rigQuietRound=$(( rigQuietRound + 1 ))
done
rigTextStream "$rigDir/res.5" RIG-DONE
MDAT_HARNESS_MAX_QUIET_ROUNDS=3 rigRun
rigAssert "the fifth round is the plain reply, and the run ends normally" "$rigRunStatus:$( cat "$rigDir/round" )" 0:5
rigAssert "three keepalive rounds were taken, so the named bound moved the stop" "$( rigCount "$rigDir/err" 'waking the model with a keepalive' )" 3
rigAssert "the wait refuses to idle at the bound, naming the count it reached" "$( rigIn "$( cat "$rigDir/err" )" '3 quiet rounds in a row' )" yes
rigAssert "its own answer is the result" "$( cat "$rigDir/out" )" RIG-DONE

echo "-- 12. the dispatch of a duty holds no scan text, so no rewound request holds the scan of the start --"
rigScanFile="$rigTmp/scan-of-start.md"
printf '# Work duty input scan\n\nRIG-SCAN-OF-START-ONE the scan taken when the duty first started\nRIG-SCAN-OF-START-TWO and its second line\n' > "$rigScanFile"
rigTaskExtra="$( ( export MMDAPP="$rigTmp" MDLT_ORIGIN="$MDLT_ORIGIN" ; unset MDAT_SPAWN_SANDBOX_ROOT ; . "$rigHere/schedule/AgentsTools.WorkDutyDispatch.include" ; AgentsToolsWorkDutyDispatchVariables rig-spawn rig-spawn '2026-10-26 14:00 UTC' "$rigScanFile" rig-a ) )"
rigFixedLine="scan-result: $rigScanFile -- the current scan of this duty. The tooling brings this file current at the start of every cycle, and says in the return text when it could not. The first line of the file says when it was taken. The input of a cycle carries the scan, whole up to 300000 bytes, or says why not. The file holds the same report, for reading on from the line the input names"
rigScene scan-init rigduty
rigToolStream "$rigDir/res.1" Bash "$( rigOpText 'DISPATCH-O$(printf N)E' --executor-checkpoint-rewind armed --from-stdin )"
rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun
rigAssert "the first request names the file of the scan, once, and holds no line of the scan"      "$( rigCount "$rigDir/req.1" "$rigFixedLine" ):$( rigCount "$rigDir/req.1" RIG-SCAN-OF-START )" 1:0
rigAssert "the init kind: the request after the rewind holds no text of the scan of the start"    "$( rigCount "$rigDir/req.2" RIG-SCAN-OF-START ):$( rigCount "$rigDir/req.2" 'The input scan of this start' )" 0:0
rigAssert "and holds the task, the file's name and the dispatch"                                   "$( rigCount "$rigDir/req.2" RIG-TASK-MARKER ):$( rigCount "$rigDir/req.2" "$rigFixedLine" ):$( rigCount "$rigDir/req.2" DISPATCH-ONE )" 1:1:1
rigScene scan-count rigduty
rigToolStream "$rigDir/res.1" Bash "$( rigOp --executor-checkpoint-push opening )"
rigToolStream "$rigDir/res.2" Bash "$( rigOpText 'DISPATCH-O$(printf N)E' --executor-checkpoint-rewind opening --from-stdin )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigAssert "the count kind: the request after the rewind holds no text of the scan of the start"   "$( rigCount "$rigDir/req.3" RIG-SCAN-OF-START ):$( rigCount "$rigDir/req.3" 'The input scan of this start' )" 0:0
rigAssert "and holds the task, the file's name and the dispatch"                                   "$( rigCount "$rigDir/req.3" RIG-TASK-MARKER ):$( rigCount "$rigDir/req.3" "$rigFixedLine" ):$( rigCount "$rigDir/req.3" DISPATCH-ONE )" 1:1:1
rigTaskExtra=""

echo "-- 13. the scan is seen before the wait starts --"
## The scene is given the report of the scan as the spawner gives it (as in 9), then the rig makes the scan differ from what the session was given: it
## takes the report's `state-and-lock` line out of the view kept for the session and moves the pointer of the scan, as a cycle's own work changes a scan.
rigSeedScene(){ ## the spawner's two runs of the scan (the first settles what a first run stores), as in 9
	local seedPass
	cp "$rigTmp/tamper.sh" "$rigDir/tamper.sh" 2> /dev/null || :
	for seedPass in settle given ; do
		( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
			MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-a RIG_SESSION="$rigSpawn" RIG_OUT="$rigDir/input-scan.md" bash "$rigTmp/spawner-run.sh" ) > "$rigDir/spawner.out" 2> "$rigDir/spawner.err"
	done
}
cat > "$rigTmp/tamper.sh" << 'RIG_TAMPER'
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.include"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.InputScanDef.include"
rigViewFile="$( AgentsToolsInputScanViewFile "$1" grooming rig-a )" || exit 1
[ -f "$rigViewFile" ] || exit 2
LC_ALL=C grep -v -F 'state-and-lock (routine-grooming)' "$rigViewFile" > "$rigViewFile.rig" ; mv -f "$rigViewFile.rig" "$rigViewFile"
AgentsToolsSessionChatPointerSet "$1" scan:grooming:rig-a 0-0
## The scan is read again at the next wait, though its last look is inside its TTL: a cycle of a duty is longer than that.
rm -f "$MMDAPP/.local/agents/sessions/$1/wait/probed" 2> /dev/null
## A stored wait holds the report it last returned as the baseline of its source, and a report the same as that is no arrival: the cycle's work made the next one differ.
rm -f "$MMDAPP/.local/agents/sessions/$1/wait/"base.* 2> /dev/null
RIG_TAMPER
rigTamperJson(){ printf '{"cwd":"%s","command":"bash \\"%s/tamper.sh\\" %s"}' "$rigDir" "$rigDir" "$rigSpawn" ; }
rigNoticeText='Your idle wait has not started'

rigScene seen-first rigduty
rigSeedScene
rigToolStream "$rigDir/res.1" Bash "$( rigTamperJson )" Bash "$( rigOp --idle-wait )"
rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun
rigAssert "a first-round return on the scan alone: two requests, and the conversation is not returned" "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigCount "$rigDir/req.2" 'toolu_RIG1' ):$( rigIn "$( cat "$rigDir/err" )" 'rewound' )" 0:2:2:2:no
rigAssert "the model is told its wait has not started, and is given the new line"           "$( rigCount "$rigDir/req.2" "$rigNoticeText" ):$( rigIn "$( cat "$rigDir/req.2" )" 'These lines are new' ):$( rigCount "$rigDir/req.2" "$rigArrival" )" 1:yes:1
rigAssert "the text says what to do with the lines, to call the wait again, and the lines are few"  "$( rigIn "$( cat "$rigDir/req.2" )" 'Act on any that is not your own work' ):$( rigIn "$( cat "$rigDir/req.2" )" 'call your idle wait again' ):$( rigIn "$( cat "$rigDir/req.2" )" 'More new lines' )" yes:yes:no
rigAssert "no part of it is the return to a checkpoint, and no snapshot is dropped"          "$( rigIn "$( cat "$rigDir/req.2" )" 'returned to its checkpoint' ):$( rigHeld )" no:armed
rigAssert "that return counts as the report given: the view kept holds the line again, and the pointer is not the rig's" "$( LC_ALL=C grep -c -F "$rigArrival" "$rigWs/.local/agents/sessions/$rigSpawn/scan-view.grooming.rig-a" 2> /dev/null ):$( LC_ALL=C cat "$rigWs/.local/agents/member-pointers/rig-a.pointers" 2> /dev/null | LC_ALL=C grep -c '^scan:grooming:rig-a.0-0$' )" 1:0
rigAssert "nothing but the model was called"                                                  "$( rigOther )" 0

## The decision alone, on the results of a wait as the Wait tool prints them (AgentsHarnessIdleSeen): which return is a scan seen before the wait starts.
rigSeenUnit(){ ## poll round, sources arrived on (space-separated), returns in a row so far, `yes` where a view is held, then `ready` or `same` for a report with a ready line or one the view holds whole (optional) -- the exit status, then the first words of the text
	local unitDir="$rigTmp/seen-unit" unitSource unitReady=""
	[ "${5:-}" != ready ] || unitReady=$'# ready: 2\n'
	rm -rf "$unitDir" ; mkdir -p "$unitDir"
	[ "$4" != yes ] || printf 'old line\n' > "$unitDir/idle.held.grooming"
	[ -z "${5:-}" ] || printf 'new line of scan:grooming\n' > "$unitDir/idle.held.grooming"
	[ "${5:-}" != ready ] || printf '# ready: 2\n' >> "$unitDir/idle.held.grooming"
	{
		printf 'WAIT-RESULT: RECEIVED\n# member: rig-a\n# sources: scan:grooming\n# waited: 0s of no bound, %s poll round(s) at 1s, baseline: fresh\n' "$1"
		for unitSource in $2 ; do printf '# arrived on: %s\n# --- what that source holds now follows ---\nnew line of %s\n%s# --- end ---\n' "$unitSource" "$unitSource" "$unitReady" ; done
		printf 'NEXT: go on\n'
	} > "$unitDir/result.txt"
	( export MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="$rigSpawn"
		harnessScratch="$unitDir" harnessSeenText=""
		. "$rigHere/session/AgentsTools.InputScanDef.include"
		. "$rigHere/harness/AgentsHarnessCheckpoint.include"
		AgentsHarnessReply(){ harnessReply="$2" ; }
		unitRc=0
		AgentsHarnessIdleSeen "$( cat "$unitDir/result.txt" )" "$3" > /dev/null 2>&1 || unitRc=$?
		printf '%s:%s' "$unitRc" "$( printf '%s' "$harnessSeenText" | head -n 1 | cut -c1-30 )" )
}
rigAssert "the scan alone, the first round, a view held, none before: seen before the wait starts"   "$( rigSeenUnit 1 scan:grooming 0 yes )" "0:$rigNoticeText"
rigAssert "the same as the second such return in a row"                                           "$( rigSeenUnit 1 scan:grooming 1 yes )" "0:$rigNoticeText"
rigAssert "the same as the third in a row: a return as before"                                     "$( rigSeenUnit 1 scan:grooming 2 yes )" "1:"
rigAssert "the scan and the floor of the session: a return as before"                               "$( rigSeenUnit 1 'scan:grooming chat:rig-spawn-idle' 0 yes )" "1:"
rigAssert "the scan and an inbox: a return as before"                                              "$( rigSeenUnit 1 'scan:grooming inbox:rig-a' 0 yes )" "1:"
rigAssert "the scan alone in the second poll round: a return as before"                            "$( rigSeenUnit 2 scan:grooming 0 yes )" "1:"
rigAssert "the scan alone, no view held before the wait: a return as before"                       "$( rigSeenUnit 1 scan:grooming 0 no )" "1:"
rigAssert "a report the view holds whole, nothing ready: seen before the wait starts, with no line new" "$( rigSeenUnit 1 scan:grooming 0 yes same )" "0:$rigNoticeText"
rigAssert "a report that says ready above 0 and holds no line the view lacks: a return as before, at once"  "$( rigSeenUnit 1 scan:grooming 0 yes ready )" "1:"
rigAssert "the same where two such returns came before: a return as before"                     "$( rigSeenUnit 1 scan:grooming 2 yes ready )" "1:"
rigAssert "no source arrived on: a return as before"                                               "$( rigSeenUnit 1 '' 0 yes )" "1:"

rigScene seen-late rigduty
rigSeedScene
## The scan differs only after the wait has begun: its arrival is in a later poll round, and the wake marker brings that pass forward.
( rigTries=0 ; until [ -s "$rigStore/session.chat.pointers" ] || [ "$rigTries" -ge 120 ] ; do sleep 1 ; rigTries=$(( rigTries + 1 )) ; done ; sleep 3 ; cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
	bash "$2/tamper.sh" "$1"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.include"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.WakeMarker.include"
	AgentsToolsWakeTouch rig-a magic-coordinator' rig-late "$rigSpawn" "$rigDir" "$rigTmp" ) &
rigLater=$!
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --wait-timeout 30 )"
rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun
wait "$rigLater" 2> /dev/null
rigAssert "a scan arrival in a later poll round: the conversation is returned to armed, as before" "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigIn "$( cat "$rigDir/req.2" )" 'returned to its checkpoint armed' ):$( rigCount "$rigDir/req.2" "$rigNoticeText" ):$( rigCount "$rigDir/req.2" "$rigArrival" )" 0:2:0:yes:0:1

rigScene seen-third rigduty
rigSeedScene
rigToolStream "$rigDir/res.1" Bash "$( rigTamperJson )" Bash "$( rigOp --idle-wait )"
rigToolStream "$rigDir/res.2" Bash "$( rigTamperJson )" Bash "$( rigOp --idle-wait )"
rigToolStream "$rigDir/res.3" Bash "$( rigTamperJson )" Bash "$( rigOp --idle-wait )"
rigTextStream "$rigDir/res.4" RIG-DONE ; rigRun
rigAssert "two returns in a row on the scan: the conversation grows by each, with the text of each"  "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" "$rigNoticeText" ):$( rigCount "$rigDir/req.3" "$rigNoticeText" )" 0:4:1:2
rigAssert "the third in a row returns the conversation to armed: the texts of the two are not in it" "$( rigCount "$rigDir/req.4" "$rigNoticeText" ):$( rigIn "$( cat "$rigDir/req.4" )" 'returned to its checkpoint armed' ):$( rigCount "$rigDir/req.4" 'toolu_RIG0' ):$( rigCount "$rigDir/req.4" "$rigArrival" )" 0:yes:0:1

echo "-- 14. the idle wait decides its own return, and leaves no floor rewind behind --"
## A work-duty (its routine is named so) whose last round is at or above half its restart threshold: the threshold is 20000 tokens, a round of the rig is 10000, and its restart growth bound (8192) keeps the run from restarting; the stream of the rig
## reports that round, so the gate of AgentsHarnessWaitFloorRewind passes at an arrival on a scan. The last round of each scene is the model's plain
## reply, which ends the run once the session is dismissed, so the dismissal is made by the model's own call in the round before it.
rigRoutine work-duty grooming
rigContextTokens=20000 rigPromptTokens=10000
cat > "$rigTmp/leftover.sh" << 'RIG_LEFTOVER'
{ cat "$1/checkpoint.request" 2> /dev/null ; printf 'end-of-request\n' ; } > "$2/leftover.txt"
{ cat "$1/checkpoint.dispatch" 2> /dev/null ; printf 'end-of-dispatch\n' ; } > "$2/leftover.dispatch"
RIG_LEFTOVER
cat > "$rigTmp/dismiss.sh" << 'RIG_DISMISS'
mkdir -p "$1" ; printf 'rig-boss\n' > "$1/dismissed"
RIG_DISMISS
rigScriptJson(){ ## script name -- the Bash call that runs a script of the scene's folder on the scene's store and folder
	printf '{"cwd":"%s","command":"bash \\"%s/%s\\" \\"%s\\" \\"%s\\""}' "$rigDir" "$rigDir" "$1" "$rigStore" "$rigDir"
}
rigDutyScripts(){ cp "$rigTmp/leftover.sh" "$rigTmp/dismiss.sh" "$rigDir/" ; }
rigFloorText='You returned to your checkpoint at this floor wait'
rigDiag(){ ## a run that did not end normally names where its stderr stopped, so a failure of the rows below is read from the run
	[ "$rigRunStatus" = 0 ] || { printf '        the run ended with status %s, the tail of its stderr:\n' "$rigRunStatus" ; tail -n 14 "$rigDir/err" | LC_ALL=C cut -c1-220 | LC_ALL=C sed 's/^/        | /' ; }
}

rigScene duty-seen work-duty
rigSeedScene
rigDutyScripts
rigToolStream "$rigDir/res.1" Bash "$( rigTamperJson )" Bash "$( rigOp --idle-wait )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson leftover.sh )" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "a duty at half its threshold: a seen return, one more round, the run ends in three requests"  "$rigRunStatus:$( cat "$rigDir/round" )" 0:3
rigAssert "the seen return was a return on the scan: the model was told its wait has not started"     "$( rigCount "$rigDir/req.2" "$rigNoticeText" )" 1
rigAssert "the wait of the seen return left no rewind request and no dispatch behind it"                "$( rigCount "$rigDir/leftover.txt" 'rewind' ):$( rigCount "$rigDir/leftover.dispatch" 'floor wait' )" 0:0
rigAssert "one more round later the conversation is still not rewound"                                  "$( rigCount "$rigDir/err" 'to snapshot armed' ):$( rigCount "$rigDir/req.3" 'toolu_RIG0' ):$( rigCount "$rigDir/req.3" "$rigNoticeText" ):$( rigCount "$rigDir/req.3" "$rigFloorText" )" 0:4:1:0

rigScene duty-once work-duty
rigDutyScripts
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson leftover.sh )" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "a duty at half its threshold, an ordinary idle arrival: three requests"                        "$rigRunStatus:$( cat "$rigDir/round" )" 0:3
rigAssert "the idle wait rewound the conversation once, to armed, with the arrival"                      "$( rigIn "$( cat "$rigDir/req.2" )" 'returned to its checkpoint armed' ):$( rigCount "$rigDir/req.2" "$rigArrival" )" yes:1
rigAssert "it left no rewind request behind, so the round after it makes no second rewind"              "$( rigCount "$rigDir/leftover.txt" 'rewind' ):$( rigCount "$rigDir/err" 'to snapshot armed' ):$( rigCount "$rigDir/req.3" 'toolu_RIG0' ):$( rigCount "$rigDir/req.3" "$rigFloorText" )" 0:1:2:0

rigScene duty-own-wait work-duty
rigDutyScripts
rigToolStream "$rigDir/res.1" Wait '{"sources":"scan:grooming"}'
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "control: the model's own Wait tool on the same arrival still returns the duty to its checkpoint at the round's end" "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/err" 'to snapshot armed' ):$( rigCount "$rigDir/req.2" "$rigFloorText" ):$( rigCount "$rigDir/req.2" 'toolu_RIG0' )" 0:3:1:1:0
rigContextTokens="" rigPromptTokens=""

echo "-- 15. an open item of a duty's list never holds its rewind --"
## A work duty with no declared scan: its idle wait is made on the floor alone. The scene's list is written before the run, and by the scripts of
## the scene's folder while it runs. The checkpoint is `armed` (the run is prefetched). The last round of each scene is the model's plain reply, which
## ends the run once the model has dismissed the session in the round before it.
rigRoutine work-duty ''
rigListFile(){ printf '%s/.local/agents/spawned/rig/rig-a.checklist.md' "$rigWs" ; }
rigListSet(){ ## the list text -- the list the scene starts with
	printf '%s\n' "$1" > "$( rigListFile )"
}
rigListScript(){ ## script name, list text -- a script of the scene's folder that makes the list what the text says
	printf 'cat > "%s" << "RIG_LIST_END"\n%s\nRIG_LIST_END\n' "$( rigListFile )" "$2" > "$rigDir/$1"
}
rigListJson(){ ## script name -- the Bash call that runs a script of the scene's folder
	printf '{"cwd":"%s","command":"bash \\"%s/%s\\""}' "$rigDir" "$rigDir" "$1"
}
rigOpenIntro='Your cycle ended at your idle wait with work still open on your CheckList.'
rigOpenBack='The conversation is returned to its checkpoint armed, so none of the work after it is in front of you.'
rigOpenFiles='The files and the team state are as that work left them.'
rigOpenRead='Read the scan again by line range, then go on with these open items:'
rigIsoLater="$( date -u -r "$(( $( date +%s ) + 3600 ))" +%Y-%m-%dT%H:%M:%S 2> /dev/null || date -u -d "@$(( $( date +%s ) + 3600 ))" +%Y-%m-%dT%H:%M:%S )"

rigLockRecords(){ ## the scene's spawn records get a routine lock, so the session holds a state note
	local lockFile
	for lockFile in "$rigWs/.local/agents/spawned/rig/$rigSpawn.spawn.md" "$rigSandbox/$rigSpawn.spawn.md" ; do
		LC_ALL=C awk '{ print ; } /^status: / { print "routine-lock: inbox:rig-a:note-rig.md" ; }' "$lockFile" > "$lockFile.rig" && mv -f "$lockFile.rig" "$lockFile"
	done
}
rigStateScript(){ ## a script of the scene's folder that leaves the mark a written state note leaves (AgentsToolsRoutineSessionStateUpdate)
	printf 'mkdir -p "%s"\n: > "%s/routine-state.written"\n' "$rigStore" "$rigStore" > "$rigDir/state-written.sh"
}
rigSentence='write your state line, then call your idle wait with checklist_pending_count set to 1.'

echo "-- 15.1 a duty that declares its open items and has written its state ends its cycle: the conversation is returned at once --"
rigScene list-rewind work-duty
rigLockRecords
rigDutyScripts
rigStateScript
rigListSet '- [ ] RIG-OPEN-ONE'
rigToolStream "$rigDir/res.1" Bash "$( rigListJson state-written.sh )" Bash "$( rigOp --idle-wait --checklist-pending-count 1 )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "15.1 three requests, and the run ends normally"                                               "$rigRunStatus:$( cat "$rigDir/round" )" 0:3
rigAssert "15.1 the next input says the cycle ended, where the conversation is, and what to read and do"  "$( rigCount "$rigDir/req.2" "$rigOpenIntro" ):$( rigCount "$rigDir/req.2" "$rigOpenBack" ):$( rigCount "$rigDir/req.2" "$rigOpenFiles" ):$( rigCount "$rigDir/req.2" "$rigOpenRead" )" 1:1:1:1
rigAssert "15.1 it carries the open item, as the list prints it"                                           "$( rigCount "$rigDir/req.2" '- [ ] RIG-OPEN-ONE' )" 1
rigAssert "15.1 the work after the checkpoint is not in front of the model, and no answer of the old kind is" "$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigCount "$rigDir/req.2" 'Work or close them' ):$( rigCount "$rigDir/req.2" 'Finish or close them' )" 0:0:0
rigAssert "15.1 no wait was made: no Wait result beyond the tools' own text in the request, no keepalive round" "$(( $( rigCount "$rigDir/req.2" 'WAIT-RESULT' ) - $( rigCount "$rigDir/req.1" 'WAIT-RESULT' ) )):$( rigCount "$rigDir/err" 'waking the model with a keepalive' )" 0:0
rigAssert "15.1 the one return path was taken, once, to the snapshot the run holds, and the new cycle starts with no state mark" "$( rigCount "$rigDir/err" 'to snapshot armed' ):$( rigHeld ):$( [ -e "$rigStore/routine-state.written" ] && printf kept || printf cleared )" 1:armed:cleared

echo "-- 15.1p an item its parent set is carried across the rewind like its own, and never refuses the duty's idle wait --"
rigScene list-parent work-duty
rigLockRecords
rigDutyScripts
rigStateScript
rigListSet '- [ ] RIG-PARENT-ONE'
printf 'parent\tRIG-PARENT-ONE\n' > "$rigWs/.local/agents/spawned/rig/rig-a.checklist-sources.md"
rigToolStream "$rigDir/res.1" Bash "$( rigListJson state-written.sh )" Bash "$( rigOp --idle-wait --checklist-pending-count 1 )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "15.1p no refusal over the parent's item"                                                       "$( rigCount "$rigDir/req.2" 'mandatory item(s) its parent set' )" 0
rigAssert "15.1p the cycle ends: the conversation is returned once, carrying the parent's item"           "$( rigCount "$rigDir/err" 'to snapshot armed' ):$( rigCount "$rigDir/req.2" "$rigOpenIntro" ):$( rigCount "$rigDir/req.2" '- [ ] RIG-PARENT-ONE' )" 1:1:1
rm -f "$rigWs/.local/agents/spawned/rig/rig-a.checklist-sources.md"

echo "-- 15.2 the same list, unchanged, at the next idle wait: no second rewind, the items are returned --"
rigScene list-same work-duty
rigDutyScripts
rigListSet '- [ ] RIG-OPEN-ONE'
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --checklist-pending-count 1 )"
rigToolStream "$rigDir/res.2" Bash "$( rigOp --idle-wait --checklist-pending-count 1 )"
rigToolStream "$rigDir/res.3" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.4" RIG-DONE ; rigRun
rigDiag
rigAssert "15.2 four requests, and one return only"                                                       "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/err" 'to snapshot armed' )" 0:4:1
rigAssert "15.2 the conversation of the second cycle is kept: its call is in the request, under the first return" "$( rigCount "$rigDir/req.3" "$rigOpenIntro" ):$( rigCount "$rigDir/req.3" 'toolu_RIG0' )" 1:2
rigAssert "15.2 the items come back in it, as they do for a wait that is not made, with no sentence added" "$( rigCount "$rigDir/req.3" 'Finish or close them before you wait for DISMISSED' ):$( rigCount "$rigDir/req.3" '- [ ] RIG-OPEN-ONE' ):$( rigCount "$rigDir/req.3" 'your conversation was not returned' ):$( rigCount "$rigDir/req.3" "$rigSentence" )" 1:2:1:0

echo "-- 15.3 a list that changed between is rewound again --"
rigScene list-changed work-duty
rigDutyScripts
rigListSet '- [ ] RIG-OPEN-ONE'
rigListScript list-b.sh '- [x] RIG-OPEN-ONE
- [ ] RIG-OPEN-TWO'
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --checklist-pending-count 1 )"
rigToolStream "$rigDir/res.2" Bash "$( rigListJson list-b.sh )" Bash "$( rigOp --idle-wait --checklist-pending-count 1 )"
rigToolStream "$rigDir/res.3" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.4" RIG-DONE ; rigRun
rigDiag
rigAssert "15.3 four requests, and two returns"                                                           "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/err" 'to snapshot armed' )" 0:4:2
rigAssert "15.3 the second return carries the new item and not the closed one, and none of the cycle's work" "$( rigCount "$rigDir/req.3" "$rigOpenIntro" ):$( rigCount "$rigDir/req.3" '- [ ] RIG-OPEN-TWO' ):$( rigCount "$rigDir/req.3" 'RIG-OPEN-ONE' ):$( rigCount "$rigDir/req.3" 'toolu_RIG' )" 1:1:0:0

echo "-- 15.6 no count declared, or a count that differs: the items come back, and the sentence names the count --"
rigScene list-nocount work-duty
rigDutyScripts
rigListSet '- [ ] RIG-OPEN-ONE'
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "15.6 no count: the open item is answered at the call, in the same conversation, with the sentence, and nothing is returned" "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigCount "$rigDir/req.2" 'Work or close them, then run --idle-wait again' ):$( rigCount "$rigDir/req.2" "$rigSentence" ):$( rigCount "$rigDir/req.2" "$rigOpenIntro" ):$( rigCount "$rigDir/err" 'to snapshot' )" 0:3:2:1:1:0:0
rigScene list-wrongcount work-duty
rigDutyScripts
rigListSet '- [ ] RIG-OPEN-ONE'
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --checklist-pending-count 2 )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "15.6 a count that differs: the same answer, and the sentence names the list's own count"      "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigCount "$rigDir/req.2" "$rigSentence" ):$( rigCount "$rigDir/req.2" "$rigOpenIntro" ):$( rigCount "$rigDir/err" 'to snapshot' )" 0:3:2:1:0:0

echo "-- 15.7 the right count and no state note written in this cycle: no rewind, and the sentence says to write it --"
rigScene list-nostate work-duty
rigLockRecords
rigDutyScripts
rigStateScript
rigListSet '- [ ] RIG-OPEN-ONE'
rigStateSentence='Write your state line first, then call your idle wait again.'
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --checklist-pending-count 1 )"
rigToolStream "$rigDir/res.2" Bash "$( rigListJson state-written.sh )" Bash "$( rigOp --idle-wait --checklist-pending-count 1 )"
rigToolStream "$rigDir/res.3" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.4" RIG-DONE ; rigRun
rigDiag
rigAssert "15.7 four requests"                                                                            "$rigRunStatus:$( cat "$rigDir/round" )" 0:4
rigAssert "15.7 with no state note written the conversation is kept, the items are in it, and the sentence says what to do first" "$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigCount "$rigDir/req.2" '- [ ] RIG-OPEN-ONE' ):$( rigCount "$rigDir/req.2" "$rigStateSentence" ):$( rigCount "$rigDir/req.2" "$rigOpenIntro" )" 2:1:1:0
rigAssert "15.7 with the state note written the same call ends the cycle: the conversation is returned, once"  "$( rigCount "$rigDir/err" 'to snapshot armed' ):$( rigCount "$rigDir/req.3" "$rigOpenIntro" ):$( rigCount "$rigDir/req.3" 'toolu_RIG' ):$( rigCount "$rigDir/req.3" "$rigStateSentence" )" 1:1:0:0

echo "-- 15.8 an item in progress is work in hand: no rewind, even with the count declared and the state written, and the sentence says to finish or close it --"
rigScene list-progress work-duty
rigLockRecords
rigDutyScripts
rigStateScript
rigListSet '- [~] RIG-WORK-ONE'
rigProgressSentence='Finish or close the item you have in progress, then call your idle wait again.'
rigToolStream "$rigDir/res.1" Bash "$( rigListJson state-written.sh )" Bash "$( rigOp --idle-wait --checklist-pending-count 0 )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "15.8 three requests, and the run ends normally"                                                "$rigRunStatus:$( cat "$rigDir/round" )" 0:3
rigAssert "15.8 the conversation is kept, nothing is returned, and the model is not told to go on with an empty list" "$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigCount "$rigDir/req.2" "$rigOpenIntro" ):$( rigCount "$rigDir/req.2" 'go on with these open items' ):$( rigCount "$rigDir/err" 'to snapshot' )" 2:0:0:0
rigAssert "15.8 the sentence says to finish or close the item in progress and call the idle wait again, once"   "$( rigCount "$rigDir/req.2" "$rigProgressSentence" )" 1

echo "-- 15.4 control: a session that is no duty is answered as it was --"
rigScene list-noduty rigduty
rigListSet '- [ ] RIG-OPEN-ONE'
rigListScript list-close.sh '- [x] RIG-OPEN-ONE'
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait )"
rigToolStream "$rigDir/res.2" Bash "$( rigListJson list-close.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigAssert "15.4 three requests, and the run ends normally"                                                "$rigRunStatus:$( cat "$rigDir/round" )" 0:3
rigAssert "15.4 the open item is answered at the call, in the same conversation, with no sentence added, and nothing is returned"  "$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigCount "$rigDir/req.2" 'Work or close them, then run --idle-wait again' ):$( rigCount "$rigDir/req.2" "$rigOpenIntro" ):$( rigCount "$rigDir/err" 'to snapshot' ):$( rigCount "$rigDir/req.2" 'checklist_pending_count set to' )" 2:1:0:0:0

echo "-- 15.5 control: the list's own wait item and an item due later hold nothing --"
rigScene list-waititem work-duty
rigDutyScripts
rigListSet '- [ ] wait for more: run `ThisSession`, operation `idle-wait`.'
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --wait-timeout 1 )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "15.5 the wait item alone: the wait is made as before, and the conversation is not returned"  "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigIn "$( cat "$rigDir/req.2" )" 'ended with no arrival' ):$( rigCount "$rigDir/req.2" "$rigOpenIntro" )" 0:3:2:yes:0
rigScene list-later work-duty
rigDutyScripts
rigListSet "- [ ] RIG-LATER-ITEM (due: $rigIsoLater)"
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --wait-timeout 1 )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
rigDiag
rigAssert "15.5 an item due later: the wait is made as before, and the conversation is not returned"      "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" 'toolu_RIG0' ):$( rigIn "$( cat "$rigDir/req.2" )" 'ended with no arrival' ):$( rigCount "$rigDir/req.2" "$rigOpenIntro" )" 0:3:2:yes:0

echo "-- 16. a duty's long cycle is said once --"
rigLongText='CYCLE-LONG: this cycle'"'"'s context is half-way to the size at which the run is restarted.'
rigLongLine='CYCLE-LONG: this cycle'"'"'s context is half-way to the size at which the run is restarted. Finish the task in hand, take no new one, write your state line, and call your idle wait with the count of the items you leave open: the conversation rewinds and they come back as the next cycle'"'"'s input.'

echo "-- 16.7 when the cycle's prompt has grown to the midpoint between its first round's size and the restart threshold --"
## The threshold is 40000 tokens. The first round of the cycle reads 22000, which is above half the threshold already, so the size alone says nothing. The midpoint is 31000.
## The rounds read 22000, 22000, 25000, 28000 and 31000 tokens: the line is due at the result of the fifth. The restart growth bound (8192) keeps the run from restarting before it.
rigContextTokens=40000
rigScene long-prompt work-duty
rigDutyScripts
rigPromptTokens=22000 ; rigToolStream "$rigDir/res.1" Write "$( rigWorkJson work.txt )"
rigPromptTokens=22000 ; rigToolStream "$rigDir/res.2" Write "$( rigWorkJson work.txt )"
rigPromptTokens=25000 ; rigToolStream "$rigDir/res.3" Write "$( rigWorkJson work.txt )"
rigPromptTokens=28000 ; rigToolStream "$rigDir/res.4" Write "$( rigWorkJson work.txt )"
rigPromptTokens=31000 ; rigToolStream "$rigDir/res.5" Write "$( rigWorkJson work.txt )"
rigPromptTokens=31000 ; rigToolStream "$rigDir/res.6" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.7" RIG-DONE ; rigRun
rigDiag
rigAssert "16.7 a first round above half the threshold says nothing, nor do the rounds under the midpoint" "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" "$rigLongText" ):$( rigCount "$rigDir/req.3" "$rigLongText" ):$( rigCount "$rigDir/req.4" "$rigLongText" ):$( rigCount "$rigDir/req.5" "$rigLongText" )" 0:7:0:0:0:0
rigAssert "16.7 at the midpoint the result of that round says it, as the line the result ends with, and the later request holds that line once" "$( rigCount "$rigDir/req.6" "$rigLongLine" ):$( rigCount "$rigDir/req.6" '\nCYCLE-LONG: this cycle' ):$( rigCount "$rigDir/req.7" "$rigLongText" )" 1:1:1
rigAssert "16.7 the line names no count of rounds" "$( rigCount "$rigDir/req.6" 'CYCLE-LONG: this cycle has run' )" 0
rigScene long-prompt-flat work-duty
rigDutyScripts
rigPromptTokens=23000
for rigRound in 1 2 3 4 ; do rigToolStream "$rigDir/res.$rigRound" Write "$( rigWorkJson work.txt )" ; done
rigToolStream "$rigDir/res.5" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.6" RIG-DONE ; rigRun
rigDiag
rigAssert "16.7 control: a prompt that stays above half the threshold from the first round, and does not grow, says nothing" "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.6" "$rigLongText" )" 0:6:0

echo "-- 16.7 and again, once, in the next cycle after a rewind --"
## The rounds read 22000, 25000, 28000 and 31000 (the line is due at the fourth), 31000 and 31000 (the rewind), then 22000, 25000, 28000 and 31000 in the new cycle.
rigScene long-prompt-rewind work-duty
rigDutyScripts
rigPromptTokens=22000 ; rigToolStream "$rigDir/res.1" Write "$( rigWorkJson work.txt )"
rigPromptTokens=25000 ; rigToolStream "$rigDir/res.2" Write "$( rigWorkJson work.txt )"
rigPromptTokens=28000 ; rigToolStream "$rigDir/res.3" Write "$( rigWorkJson work.txt )"
rigPromptTokens=31000 ; rigToolStream "$rigDir/res.4" Write "$( rigWorkJson work.txt )"
rigPromptTokens=31000 ; rigToolStream "$rigDir/res.5" Write "$( rigWorkJson work.txt )"
rigPromptTokens=31000 ; rigToolStream "$rigDir/res.6" Bash "$( rigOpText 'DISPATCH-O$(printf N)E' --executor-checkpoint-rewind armed --from-stdin )"
rigPromptTokens=22000 ; rigToolStream "$rigDir/res.7" Write "$( rigWorkJson work.txt )"
rigPromptTokens=25000 ; rigToolStream "$rigDir/res.8" Write "$( rigWorkJson work.txt )"
rigPromptTokens=28000 ; rigToolStream "$rigDir/res.9" Write "$( rigWorkJson work.txt )"
rigPromptTokens=31000 ; rigToolStream "$rigDir/res.10" Write "$( rigWorkJson work.txt )"
rigPromptTokens=31000 ; rigToolStream "$rigDir/res.11" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.12" RIG-DONE ; rigRun
rigDiag
rigAssert "16.7 twelve requests, and one return"                                                           "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/err" 'to snapshot armed' )" 0:12:1
rigAssert "16.7 nothing under the midpoint, and the line at the fourth round, once in that cycle"            "$( rigCount "$rigDir/req.2" "$rigLongText" ):$( rigCount "$rigDir/req.3" "$rigLongText" ):$( rigCount "$rigDir/req.4" "$rigLongText" ):$( rigCount "$rigDir/req.5" "$rigLongText" ):$( rigCount "$rigDir/req.6" "$rigLongText" )" 0:0:0:1:1
rigAssert "16.7 the rewind drops the cycle and its line: the requests after it hold none under the midpoint" "$( rigCount "$rigDir/req.7" "$rigLongText" ):$( rigCount "$rigDir/req.8" "$rigLongText" ):$( rigCount "$rigDir/req.9" "$rigLongText" ):$( rigCount "$rigDir/req.10" "$rigLongText" )" 0:0:0:0
rigAssert "16.7 after the rewind the line appears again, once, at the midpoint of the new cycle"           "$( rigCount "$rigDir/req.11" "$rigLongLine" ):$( rigCount "$rigDir/req.12" "$rigLongText" )" 1:1

echo "-- 16.8 control: a session that is no duty is told nothing --"
rigScene long-noduty rigduty
rigPromptTokens=22000 ; rigToolStream "$rigDir/res.1" Write "$( rigWorkJson work.txt )"
rigPromptTokens=22000 ; rigToolStream "$rigDir/res.2" Write "$( rigWorkJson work.txt )"
rigPromptTokens=25000 ; rigToolStream "$rigDir/res.3" Write "$( rigWorkJson work.txt )"
rigPromptTokens=28000 ; rigToolStream "$rigDir/res.4" Write "$( rigWorkJson work.txt )"
rigPromptTokens=31000 ; rigToolStream "$rigDir/res.5" Write "$( rigWorkJson work.txt )"
rigTextStream "$rigDir/res.6" RIG-DONE ; rigRun
rigAssert "16.8 the prompt grows to the midpoint as in 16.7, and no request holds the line"                 "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.6" "$rigLongText" )" 0:6:0

echo "-- 16.9 control: a run whose provider reports no prompt sizes is told nothing --"
rigScene long-nosizes work-duty
rigDutyScripts
rigPromptTokens=none
for rigRound in 1 2 3 4 5 6 ; do rigToolStream "$rigDir/res.$rigRound" Write "$( rigWorkJson work.txt )" ; done
rigToolStream "$rigDir/res.7" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.8" RIG-DONE ; rigRun
rigDiag
rigAssert "16.9 eight requests with no reported prompt size, and none holds the line"                      "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.8" "$rigLongText" )" 0:8:0
rigContextTokens="" rigPromptTokens=""

echo "-- 17. a duty returned on a message takes its declared scan again, in the harness's own process --"
## The scene is given the report of the scan as in 9, and the run's file of the start is made old. A message of the floor is the arrival, so no scan report came with it.
## The routine of this scene declares the scan, as the one of 13 does: the list scenes above leave the routine with none declared.
rigRoutine work-duty grooming
rigScene duty-refresh work-duty
rigSeedScene
rigDutyScripts
mkdir -p "$rigSandbox/input/$rigSpawn"
printf 'RIG-SCAN-OF-START-REFRESH the scan taken when the duty first started\n' > "$rigSandbox/input/$rigSpawn/input-scan.md"
chmod -R a-w "$rigSandbox/input/$rigSpawn"
( rigTries=0 ; until [ -s "$rigStore/session.chat.pointers" ] || [ "$rigTries" -ge 120 ] ; do sleep 1 ; rigTries=$(( rigTries + 1 )) ; done ; sleep 2 ; cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.include"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.WakeMarker.include"
	printf "RIG-WATCHED-REFRESH for rig-a" | AgentsToolsSessionChatAppend "$1" magic-coordinator rig-a "$( date +%s ).000100" local slack > /dev/null
	AgentsToolsWakeTouch rig-a magic-coordinator' rig-post "$rigSpawn" ) &
rigLater=$!
rigToolStream "$rigDir/res.1" Bash "$( rigOp --idle-wait --wait-timeout 30 )"
rigToolStream "$rigDir/res.2" Bash "$( rigScriptJson dismiss.sh )"
rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun
wait "$rigLater" 2> /dev/null
rigDiag
rigAssert "the message is the arrival: the run returns to armed with it, once"                          "$rigRunStatus:$( cat "$rigDir/round" ):$( rigCount "$rigDir/req.2" 'RIG-WATCHED-REFRESH' ):$( rigIn "$( cat "$rigDir/req.2" )" 'returned to its checkpoint armed' )" 0:3:1:yes
rigAssert "the run's scan file holds the scan taken for the return, and no longer the scan of the start"  "$( LC_ALL=C grep -c -F "$rigArrival" "$rigSandbox/input/$rigSpawn/input-scan.md" ):$( LC_ALL=C grep -c -F 'RIG-SCAN-OF-START-REFRESH' "$rigSandbox/input/$rigSpawn/input-scan.md" )" 1:0
rigAssert "the text names that file, and says it was taken for this cycle"                               "$( rigCount "$rigDir/req.2" "Your scan file, $rigSandbox/input/$rigSpawn/input-scan.md, was taken just now for this cycle" )" 1
rigAssert "the harness says the scan was taken for the return, and nothing but the model was called"       "$( rigCount "$rigDir/err" 'scan grooming taken for this return' ):$( rigOther )" 1:0
rigAssert "the input of the return ends with the scan's heading and its first lines, once"                 "$( rigCount "$rigDir/req.2" '## Your scan file' ):$( rigCount "$rigDir/req.2" "$rigArrival" )" 1:1
## The first round after the return, as the request holds it: what is before the arrival is the cached prefix, byte for byte the first request's, and what is after it is new.
rigTotal="$( wc -c < "$rigDir/req.2" | tr -d ' ' )"
rigPrefix="$( LC_ALL=C grep -b -o -F -- 'Your --idle-wait returned' "$rigDir/req.2" | sed -n 1p | cut -d : -f 1 )"
rigScanAt="$( LC_ALL=C grep -b -o -F -- '## Your scan file' "$rigDir/req.2" | sed -n 1p | cut -d : -f 1 )"
printf '  measured: the request after the return is %s bytes. Cached prefix %s bytes (about %s tokens), new input %s bytes, of which the scan block is %s bytes (about %s tokens)\n' "$rigTotal" "$rigPrefix" "$(( rigPrefix / 4 ))" "$(( rigTotal - rigPrefix ))" "$(( rigTotal - rigScanAt ))" "$(( ( rigTotal - rigScanAt ) / 4 ))"
printf '  measured: prefix share of the request: %s%% with the scan block, %s%% without it (the request as it was before this change)\n' "$(( rigPrefix * 100 / rigTotal ))" "$(( rigPrefix * 100 / rigScanAt ))"
chmod -R u+rwx "$rigSandbox" 2> /dev/null

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS IDLE WAIT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_IDLE_WAIT: OK (%d assertions, offline)\n' "$rigPassCount"
