#!/usr/bin/env bash
## Behavioural check on the universal harness's kept model context (AgentsHarnessContext.decl.include):
## context.jsonl is the exact array the harness sent; a resume from it appends the corrections
## and keeps the request prefix byte for byte; an ineligible resume refuses before any request
## and the proxy falls back to a new process; the transcript rendered from it matches the lines
## the per-call hooks write and is merged by time with the live lines; the event-track feed
## collects its lines into one open post, sent 7 s after its first line with no further line, and
## sent early by no line (an error, a refusal or a session event waits with the rest), against a fake
## Slack, one send at a time and in order, and keeps on disk only what is not yet posted; and a resume of a
## run that died inside a tool round gives each call the result it never had.
## Offline and self-contained: MMDAPP, the team-data store (a temp git repository), HOME and
## the sandbox are fixtures; the model rounds come from a fake curl first on PATH; every live
## session id, data root and calls log is unset, so nothing reaches the real team data.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigAwk=( -f "$rigHere/harness/AgentsHarnessJsonField.awk" -f "$rigHere/transcript/AgentsSessionTranscriptFormat.awk" -f "$rigHere/harness/AgentsHarnessContextTranscript.awk" )

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found: $rigHarness"
command -v git > /dev/null || rigRefuse "git is not installed"

## A process this rig starts and signals later is noted with when it began, and is signalled only while its pid is still that process.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsToolsHarnessResume )" || exit 1
trap '[ -n "${RIG_KEEP:-}" ] || rm -rf -- "$rigTmp"' EXIT
rigTmp="$( cd "$rigTmp" && pwd -P )"
export GIT_AUTHOR_NAME=rig GIT_AUTHOR_EMAIL=rig@example.invalid GIT_COMMITTER_NAME=rig GIT_COMMITTER_EMAIL=rig@example.invalid
rigWs="$rigTmp/ws"
rigStore="$rigTmp/store"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigTmp/home" "$rigTmp/bin" "$rigStore"
git -C "$rigStore" init -q && printf 'seed\n' > "$rigStore/README.md" && git -C "$rigStore" add -A && git -C "$rigStore" commit -q -m seed || rigRefuse "could not seed the temp store"
## Nothing live is inherited: no session id, no data root, no calls log, no sandbox.
unset CLAUDE_CODE_SESSION_ID MDAT_SPAWN_SESSION_ID MDAT_SPAWN_AGENT MDAT_MCP_SERVED_MARKER MDAT_MCP_CALLS_LOG MDAT_SESSION_ID MDAT_SESSION_THREAD \
	MDAT_SPAWN_SANDBOX_ROOT MDAT_SPAWN_SANDBOX_ROOT_REAL MDAT_SPAWN_CALLER_WAITS MDAT_HARNESS_RESUME_CONTEXT MDAT_HARNESS_RESUME_MARKER MDAT_SPAWN_LAUNCH_MARKER harnessSessionId
export MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigStore" MDLT_ORIGIN HOME="$rigTmp/home"
case "$MDAT_DATA_ROOT" in "$rigTmp"/*) ;; *) rigRefuse "the data root is not the temp store" ;; esac

cp "$rigTest/check-fixtures/harness-mcp-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"

export HARNESS_PROVIDER_NAME="context-check rig" HARNESS_SELF_NAME="AgentsToolsHarnessResume.test.sh"
export HARNESS_ENDPOINT="https://harness-context-check.invalid/v1/messages" HARNESS_HOST="harness-context-check.invalid"
export HARNESS_WIRE="AnthropicMessages" HARNESS_EXTRA_HEADERS="anthropic-version: 2023-06-01" HARNESS_CREDENTIAL_NAMES="none"
export HARNESS_MODEL_LIGHT="rig-light" HARNESS_MODEL_MAIN="rig-main" HARNESS_TOKEN_LIGHT="rig-not-a-credential" HARNESS_TOKEN_MAIN="rig-not-a-credential"
export HARNESS_OUTPUT_TOKENS_LIGHT="4101" HARNESS_OUTPUT_TOKENS_MAIN="4202"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHas(){ ## file, fixed text -- 1 when some line holds it
	grep -c -F -- "$2" "$1" 2> /dev/null | awk '{ print ( $1 > 0 ) ? 1 : 0 ; }'
}
## A transcript's lines with the timestamp, duration, size and paths taken out, in order.
rigNorm(){ ## file
	LC_ALL=C sed -e "s|$rigDirFirst|DIR|g" -e "s|$rigHook|DIR|g" -e 's| [0-9]*B/| NB/|' -e 's/^[0-9-]*T[0-9:]*Z //' -e '/^START /d' "$1" | LC_ALL=C sed -E -e 's/ ([0-9.]+m?s|[0-9]+m[0-9]{2}s)( \||$)/ DUR\2/'
}

. "$rigHere/session/AgentsTools.SessionTranscript.decl.include"
. "$rigHere/session/AgentsTools.SessionTranscriptToolDone.decl.include"
. "$rigHere/session/AgentsTools.SessionTranscriptReplyFinish.decl.include"
. "$rigHere/session/AgentsTools.SessionTranscriptLife.decl.include"

rigToolStream(){ ## file, scenario dir
	{
		printf 'event: message_start\ndata: {"type":"message_start","message":{"id":"msg_rig1","type":"message","role":"assistant","content":[],"usage":{"input_tokens":100,"cache_creation_input_tokens":5000,"cache_read_input_tokens":0,"output_tokens":1}}}\n\n'
		printf 'event: content_block_start\ndata: {"type":"content_block_start","index":0,"content_block":{"type":"thinking","thinking":"","signature":""}}\n\n'
		printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"RIG-THINK-MARKER\\n"}}\n\n'
		printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":0,"delta":{"type":"signature_delta","signature":"RIG-SIGNATURE-MARKER"}}\n\n'
		printf 'event: content_block_stop\ndata: {"type":"content_block_stop","index":0}\n\n'
		printf 'event: content_block_start\ndata: {"type":"content_block_start","index":1,"content_block":{"type":"text","text":""}}\n\n'
		printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"Listing the rig."}}\n\n'
		printf 'event: content_block_stop\ndata: {"type":"content_block_stop","index":1}\n\n'
		printf 'event: content_block_start\ndata: {"type":"content_block_start","index":2,"content_block":{"type":"tool_use","id":"toolu_RIG","name":"Glob","input":{}}}\n\n'
		printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":2,"delta":{"type":"input_json_delta","partial_json":"{\\"pattern\\": \\"*.txt\\", \\"path\\": \\"%s\\"}"}}\n\n' "$2"
		printf 'event: content_block_stop\ndata: {"type":"content_block_stop","index":2}\n\n'
		printf 'event: message_delta\ndata: {"type":"message_delta","delta":{"stop_reason":"tool_use"},"usage":{"output_tokens":40}}\n\n'
		printf 'event: message_stop\ndata: {"type":"message_stop"}\n\n'
	} > "$1"
}
rigTextStream(){ ## file, text
	{
		printf 'event: message_start\ndata: {"type":"message_start","message":{"id":"msg_rig2","type":"message","role":"assistant","content":[],"usage":{"input_tokens":60,"cache_creation_input_tokens":200,"cache_read_input_tokens":5100,"output_tokens":1}}}\n\n'
		printf 'event: content_block_start\ndata: {"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}\n\n'
		printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"%s"}}\n\n' "$2"
		printf 'event: content_block_stop\ndata: {"type":"content_block_stop","index":0}\n\n'
		printf 'event: message_delta\ndata: {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":5}}\n\n'
		printf 'event: message_stop\ndata: {"type":"message_stop"}\n\n'
	} > "$1"
}

rigSandbox="$rigWs/.local/agents/spawned/rig-sandbox"
mkdir -p "$rigSandbox"
rigCtx="$rigSandbox/context.jsonl"
## One harness run as a spawned session: scenario dir, session id, then extra env assignments, then argv.
rigRun(){ ## scenario dir, session id, env assignments... -- prompt...
	local runDir="$1" runSid="$2" runEnv=()
	shift 2
	while [ $# -gt 0 ] && [ "$1" != "--" ] ; do runEnv+=( "$1" ) ; shift ; done
	shift
	printf '0' > "$runDir/round"
	rigRunStatus=0
	env RIG_SCENARIO="$runDir" MDAT_SPAWN_SANDBOX_ROOT="$rigSandbox" MDAT_SPAWN_SESSION_ID="$runSid" ${runEnv[@]+"${runEnv[@]}"} \
		"$rigHarness" --session-id "$runSid" --access-root "$runDir" "$@" > "$runDir/out" 2> "$runDir/err" || rigRunStatus=$?
	rigRounds="$( cat "$runDir/round" )"
}

echo "-- 1. context.jsonl is the array as sent, byte for byte --"
rigSidFirst="dddd4444-0000-4000-8000-000000000001"
rigDirFirst="$rigTmp/s1"
mkdir -p "$rigDirFirst"
printf 'rig\n' > "$rigDirFirst/a.txt"
rigToolStream "$rigDirFirst/res.1" "$rigDirFirst"
rigTextStream "$rigDirFirst/res.2" RIG-FINAL-MARKER
AgentsToolsSessionTranscriptLifeStart "$rigSidFirst" "$rigStore" "audit/2026-10/session-ctx.log" magic-tester
rigTranscriptFirst="$rigStore/audit/2026-10/session-ctx.log"
mkdir -p "$rigWs/.local/agents/sessions/$rigSidFirst"
printf 'CRIG:1.2\n' > "$rigWs/.local/agents/sessions/$rigSidFirst/event-track"
rigRun "$rigDirFirst" "$rigSidFirst" -- RIG-TASK-MARKER
[ "$rigRounds" = 2 ] || { sed 's/^/    /' "$rigDirFirst/err" >&2 ; rigRefuse "the harness did not run its two rounds" ; }
rigAssert "the run ends normally" "$rigRunStatus" 0
rigAssert "context.jsonl is kept in the sandbox" "$( [ -s "$rigCtx" ] && echo yes )" yes
rigAssert "it parses: 4 messages (task, the call, its result, the answer)" "$( LC_ALL=C awk -v contextMode=validate "${rigAwk[@]}" "$rigCtx" )" 4
mkdir -p "$rigTmp/x1"
LC_ALL=C awk -v contextMode=extract -v extractDir="$rigTmp/x1" "${rigAwk[@]}" "$rigCtx" > /dev/null
rigRequestSecond="$( cat "$rigDirFirst/req.2" )"
rigSent="${rigRequestSecond#*\"messages\":}" ; rigSent="${rigSent%\}}"
rigKept="[$( cat "$rigTmp/x1/rec.1" ),$( cat "$rigTmp/x1/rec.2" ),$( cat "$rigTmp/x1/rec.3" )]"
rigAssert "messages 1-3 are request 2's messages array, byte for byte" "$( [ "$rigKept" = "$rigSent" ] && echo same || echo differ )" same
rigSys="$( sed -n 2p "$rigCtx" )" ; rigSys="${rigSys#\{\"type\":\"system\",\"text\":\"}" ; rigSys="${rigSys%\"\}}"
rigReqSys="${rigRequestSecond#*\"system\":\"}" ; rigReqSys="${rigReqSys%%\",\"tools\":*}"
rigAssert "the system text is the request's, byte for byte" "$( [ "$rigSys" = "$rigReqSys" ] && echo same || echo differ )" same
rigReqTools="${rigRequestSecond#*\"tools\":}" ; rigReqTools="${rigReqTools%%,\"tool_choice\":*}"
rigAssert "the tools reference is the cksum of the request's tools" "$( sed -n 3p "$rigCtx" | LC_ALL=C awk -v jsonPath=cksum -f "$rigHere/harness/AgentsHarnessJsonField.awk" )" "$( printf '%s' "$rigReqTools" | cksum | awk '{ print $1 ; }' )"
rigAssert "the thinking block and its signature are kept" "$( rigHas "$rigTmp/x1/rec.2" '{"type":"thinking","thinking":"RIG-THINK-MARKER\n","signature":"RIG-SIGNATURE-MARKER"}' )" 1
rigAssert "the tool result keeps its tool_use id" "$( rigHas "$rigTmp/x1/rec.3" '"tool_use_id":"toolu_RIG"' )" 1
rigAssert "the answer is kept as the assistant turn it was" "$( cat "$rigTmp/x1/rec.4" )" '{"role":"assistant","content":[{"type":"text","text":"RIG-FINAL-MARKER"}]}'
rigAssert "the header names session, model, service, API host and wire" \
	"$( head -1 "$rigCtx" | grep -c -F "\"session\":\"$rigSidFirst\",\"member\":\"\",\"service\":\"context-check rig\",\"model\":\"rig-main\",\"api_host\":\"harness-context-check.invalid\",\"wire\":\"AnthropicMessages\"" )" 1
rigWriterPid="$( head -1 "$rigCtx" | LC_ALL=C sed -n 's/.*"writer_pid":\([0-9][0-9]*\),.*/\1/p' )"
rigAssert "the header names its writer, the run's process with its start, which has ended with the run" \
	"$( [ -n "$rigWriterPid" ] && echo pid ):$( head -1 "$rigCtx" | grep -c -E '"writer_start":"[^"]+"' ):$( [ -n "$rigWriterPid" ] && ! kill -0 "$rigWriterPid" 2> /dev/null && echo ended )" "pid:1:ended"
rigCtxBytes="$(( $( wc -c < "$rigCtx" ) ))"
printf '  (context.jsonl: %s bytes for 4 messages)\n' "$rigCtxBytes"
rigAssert "nothing is kept with MDAT_HARNESS_CONTEXT=off" "$( rm -f "$rigCtx.off" ; mkdir -p "$rigTmp/s0" ; cp "$rigDirFirst"/res.* "$rigTmp/s0/" ; rigSandboxWas="$rigSandbox" ; rigSandbox="$rigTmp/sb0" ; mkdir -p "$rigSandbox" ; rigRun "$rigTmp/s0" "eeee5555-0000-4000-8000-000000000000" MDAT_HARNESS_CONTEXT=off -- RIG-TASK-MARKER ; ls "$rigSandbox" | grep -c context ; rigSandbox="$rigSandboxWas" )" 0
rigAssert "nor for a --wait spawn (MDAT_SPAWN_CALLER_WAITS=true)" "$( mkdir -p "$rigTmp/sw" ; cp "$rigDirFirst"/res.* "$rigTmp/sw/" ; rigSandbox="$rigTmp/sbw" ; mkdir -p "$rigSandbox" ; rigRun "$rigTmp/sw" "eeee5555-0000-4000-8000-00000000000a" MDAT_SPAWN_CALLER_WAITS=true -- RIG-TASK-MARKER ; ls "$rigSandbox" | grep -c context )" 0

echo "-- 2. the transcript's model rounds come from the log --"
rigHook="$rigTmp/hook"
mkdir -p "$rigHook" "$rigTmp/sbh"
cp "$rigDirFirst"/res.* "$rigHook/"
printf 'rig\n' > "$rigHook/a.txt"
rigToolStream "$rigHook/res.1" "$rigHook"
rigSidH="eeee5555-0000-4000-8000-00000000000b"
AgentsToolsSessionTranscriptLifeStart "$rigSidH" "$rigStore" "audit/2026-10/session-hook.log" magic-tester
( rigSandbox="$rigTmp/sbh" ; rigRun "$rigHook" "$rigSidH" MDAT_HARNESS_CONTEXT=off -- RIG-TASK-MARKER )
rigTH="$rigStore/audit/2026-10/session-hook.log"
rigAssert "the per-call hooks wrote the control transcript" "$( rigHas "$rigTH" ' TOOL Glob ' )" 1
rigAssert "the rendered transcript holds the same lines as the per-call hooks wrote" \
	"$( rigNorm "$rigTranscriptFirst" | tr '\n' '|' )" "$( rigNorm "$rigTH" | tr '\n' '|' )"
rigAssert "the ROUND line, with its tokens" "$( rigHas "$rigTranscriptFirst" 'ROUND n=1 in=100 cache-read=0 cache-write=5000 out=40' )" 1
rigAssert "the TOOL line, key args, outcome, size and the round's text" "$( LC_ALL=C grep -c "TOOL Glob pattern=\"\*.txt\" path=$rigDirFirst -> ok [0-9]*B/1L [0-9.]*m*s | \"Listing the rig.\"" "$rigTranscriptFirst" )" 1
rigAssert "no thinking and no file content" "$( LC_ALL=C grep -c -e RIG-THINK -e RIG-SIGNATURE "$rigTranscriptFirst" )" 0
rigAssert "lines are in time order" "$( LC_ALL=C cut -c1-20 "$rigTranscriptFirst" | LC_ALL=C grep -v '^>' | LC_ALL=C sort -c 2>&1 && echo sorted )" sorted
rigAssert "the final milestone committed it" "$( git -C "$rigStore" status --porcelain -- audit/2026-10/session-ctx.log )" ""
rigAssert "the live feed got the same tool line" "$( rigHas "$rigWs/.local/agents/sessions/$rigSidFirst/feed" "TOOL Glob pattern=\"*.txt\" path=$rigDirFirst -> ok" )" 1
rigAssert "and the round" "$( rigHas "$rigWs/.local/agents/sessions/$rigSidFirst/feed" 'ROUND n=1 in=100' )" 1

echo "-- 3. a resume appends the corrections and keeps the prefix --"
rigSidResume="dddd4444-0000-4000-8000-000000000002"
rigDirResume="$rigTmp/s2"
mkdir -p "$rigDirResume"
rigTextStream "$rigDirResume/res.1" RIG-RESUMED-ANSWER
cp "$rigCtx" "$rigTmp/context.before"
## A child of the resumed session, spawned since the context was kept: its sandbox is a root of this leg, and a root the kept messages cannot name.
rigChild="$rigWs/.local/agents/spawned/rig-child"
mkdir -p "$rigChild/input" "$rigChild/output"
printf -- '---\nspawn-id: rig-child\nparent-spawn-id: %s\n---\n' "$rigSidResume" > "$rigChild/rig-child.spawn.md"
rigRun "$rigDirResume" "$rigSidResume" MDAT_HARNESS_RESUME_CONTEXT="$rigCtx" MDAT_HARNESS_RESUME_MARKER="$rigTmp/resume.mark" -- RIG-CORRECTIONS
rm -rf -- "$rigChild"
rigAssert "the resumed run ends normally, in one request" "$rigRunStatus:$rigRounds" 0:1
rigAssert "it marks the resume for the proxy" "$( [ -e "$rigTmp/resume.mark" ] && echo yes )" yes
## This session's results folder and its child's sandbox are roots the kept messages do not name (F10.7): the turn that brings them is the one
## that tells them, ahead of the corrections, and nothing kept is written over. The child's input/ is the one of them that may be written.
rigNewRoot="$rigWs/.local/agents/sessions/$rigSidResume/results"
rigWant="${rigRequestSecond%]\}},$( cat "$rigTmp/x1/rec.4" ),{\"role\":\"user\",\"content\":\"Beside the access roots in your system instructions, these are yours for this run alone:\\n$rigNewRoot\\n$rigWs/.local/agents/sessions/$rigSidResume/processes\\n$rigWs/.local/agents/spawned/rig-child/output\\nWrite and Edit may only write under these of them:\\n$rigWs/.local/agents/spawned/rig-child/input\\nYou may read, list, search and run commands in the others, but not write to them. Do not try to work around that -- report it instead.\\n\\nRIG-CORRECTIONS\"}]}"
rigAssert "the request is the old one, its answer, then the corrections as a new user turn, headed by the roots this session has that the old one does not name" "$( [ "$( cat "$rigDirResume/req.1" )" = "$rigWant" ] && echo exact || echo differ )" exact
rigAssert "those roots are in the request once each, and a root the old request named (the sandbox's input/) is not told again: once, where it was"  "$( LC_ALL=C grep -o -F "$rigNewRoot" "$rigDirResume/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F '/spawned/rig-child/output' "$rigDirResume/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F "$rigSandbox/input" "$rigDirResume/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F 'these are yours for this run alone' "$rigDirResume/req.1" | awk 'END { print NR + 0 ; }' )" 1:1:1:2
rigPrefix="${rigRequestSecond%]\}}"
rigNewReq="$( cat "$rigDirResume/req.1" )"
rigAssert "so the old request is its prefix, byte for byte" "$( [ "${rigNewReq:0:${#rigPrefix}}" = "$rigPrefix" ] && echo prefix || echo no )" prefix
rigAssert "the kept context continues: 6 messages, now this session's, the 4 loaded not its own" \
	"$( LC_ALL=C awk -v contextMode=validate "${rigAwk[@]}" "$rigCtx" ):$( head -1 "$rigCtx" | LC_ALL=C awk -v jsonPath=session -f "$rigHere/harness/AgentsHarnessJsonField.awk" ):$( head -1 "$rigCtx" | LC_ALL=C awk -v jsonPath=from -f "$rigHere/harness/AgentsHarnessJsonField.awk" )" "6:$rigSidResume:4"
rigAssert "a later restart would carry the task and the corrections" "$( head -1 "$rigCtx" | LC_ALL=C awk -v jsonPath=task -f "$rigHere/harness/AgentsHarnessJsonField.awk" | tr '\n' '|' )" "RIG-TASK-MARKER||RIG-CORRECTIONS|"

echo "-- 3b. a resume replays the system as the blocks it was sent as --"
## A member's system text is the team layer: two blocks, the team's identity/basic with a cache marker at its end and the harness paragraph
## after it; the member layer is the first block of the first user message (F10.7). The context keeps the system as the one string it also is,
## and the size of the first block's text; the resumed request has the same two blocks and the same marker, so it is the original through the
## team block's marker, byte for byte, and never one string.
rigSk="$rigTmp/skills"
mkdir -p "$rigSk/magic-team" "$rigSk/rig-a"
printf 'RIG-TEAM-COMMON-LINE one two\n' > "$rigSk/magic-team/magic-team.basic.md"
printf 'RIG-A-BASIC own words\n' > "$rigSk/rig-a/rig-a.basic.md"
printf -- '---\nname: magic-team\n---\nteam skill\n' > "$rigSk/magic-team/SKILL.md"
printf -- '---\nname: rig-a\n---\nmember skill\n' > "$rigSk/rig-a/SKILL.md"
rigSandboxWas="$rigSandbox" ; rigSandbox="$rigTmp/sb4" ; mkdir -p "$rigSandbox"
rigDirSplitOne="$rigTmp/s4a" ; rigDirSplitTwo="$rigTmp/s4b" ; mkdir -p "$rigDirSplitOne" "$rigDirSplitTwo"
rigTextStream "$rigDirSplitOne/res.1" RIG-ANSWER-ONE ; rigTextStream "$rigDirSplitTwo/res.1" RIG-ANSWER-TWO
rigRun "$rigDirSplitOne" "dddd4444-0000-4000-8000-0000000000a1" MDAT_SKILLSET_ROOT="$rigSk" -- --agent rig-a RIG-TASK-MARKER
rigOrigStatus="$rigRunStatus"
rigRun "$rigDirSplitTwo" "dddd4444-0000-4000-8000-0000000000a2" MDAT_SKILLSET_ROOT="$rigSk" MDAT_HARNESS_RESUME_CONTEXT="$rigSandbox/context.jsonl" MDAT_HARNESS_RESUME_MARKER="$rigTmp/resume4.mark" -- --agent rig-a RIG-CORRECTIONS
rigAssert "the original and the resumed run end normally, in one request each"  "$rigOrigStatus:$rigRunStatus:$( cat "$rigDirSplitOne/round" ):$( cat "$rigDirSplitTwo/round" ):$( [ -e "$rigTmp/resume4.mark" ] && echo marked )" 0:0:1:1:marked
rigBlocks='"system":"## Team-wide -- the same for every member and every session of this team\n\nRIG-TEAM-COMMON-LINE one two'
rigAssert "the original sends the system as one string, the team layer with the paragraph every run carries"  "$( grep -c -F -- "$rigBlocks" "$rigDirSplitOne/req.1" ):$( grep -c -F -- 'Use the given tools to accomplish the request' "$rigDirSplitOne/req.1" ):$( grep -c -F -- '"system":[' "$rigDirSplitOne/req.1" )" 1:1:0
rigAssert "the resumed request sends the same system string"  "$( grep -c -F -- "$rigBlocks" "$rigDirSplitTwo/req.1" ):$( grep -c -F -- '"system":[' "$rigDirSplitTwo/req.1" )" 1:0
rigSysOf(){ ## request file -- the system field as sent
	sed -e 's/.*"system"://' -e 's/,"tools":\[.*//' "$1"
}
rigAssert "the system field of the resumed request is the original's, byte for byte"  "$( [ "$( rigSysOf "$rigDirSplitOne/req.1" )" = "$( rigSysOf "$rigDirSplitTwo/req.1" )" ] && echo same || echo differ )" same
rigMarkEnd=$(( $( LC_ALL=C awk 'BEGIN { RS = "\001" ; markText = "\"cache_control\":{\"type\":\"ephemeral\"" ; } { userAt = index( $0, "\"role\":\"user\"" ) ; markAt = index( substr( $0, userAt ), markText ) ; print userAt + markAt - 1 + length( markText ) - 1 ; }' "$rigDirSplitOne/req.1" ) ))
head -c "$rigMarkEnd" "$rigDirSplitOne/req.1" > "$rigTmp/orig.head" ; head -c "$rigMarkEnd" "$rigDirSplitTwo/req.1" > "$rigTmp/resumed.head"
rigAssert "the resumed request is the original through the member block's marker, byte for byte (the body's opening, system, tools and member)"  "$( cmp -s "$rigTmp/orig.head" "$rigTmp/resumed.head" && [ "$rigMarkEnd" -gt 150 ] && echo same || echo differ )" same
rigToolsOf(){ ## request file -- the tools field as sent
	sed -e 's/.*,"tools"://' -e 's/,"tool_choice":.*//' "$1"
}
rigAssert "and its tools, which the API caches ahead of the system, are the original's byte for byte"  "$( [ "$( rigToolsOf "$rigDirSplitOne/req.1" )" = "$( rigToolsOf "$rigDirSplitTwo/req.1" )" ] && echo same || echo differ )" same
rigAssert "and has the same markers: the moving one, the end of the floor, the end of the member block"  "$( LC_ALL=C grep -o '"cache_control":{"type":"ephemeral"' "$rigDirSplitOne/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o '"cache_control":{"type":"ephemeral"' "$rigDirSplitTwo/req.1" | awk 'END { print NR + 0 ; }' )" 3:3
rigAssert "the context keeps no split system: system_shared is 0"  "$( head -1 "$rigSandbox/context.jsonl" | LC_ALL=C awk -v jsonPath=system_shared -f "$rigHere/harness/AgentsHarnessJsonField.awk" )" 0
## The same with the hour asked of the cache (F10.7): the resumed system carries the same markers, each with its ttl.
rigSandbox="$rigTmp/sb5" ; mkdir -p "$rigSandbox"
rigDirHourOne="$rigTmp/s5a" ; rigDirHourTwo="$rigTmp/s5b" ; mkdir -p "$rigDirHourOne" "$rigDirHourTwo"
rigTextStream "$rigDirHourOne/res.1" RIG-ANSWER-ONE ; rigTextStream "$rigDirHourTwo/res.1" RIG-ANSWER-TWO
rigRun "$rigDirHourOne" "dddd4444-0000-4000-8000-0000000000b1" MDAT_SKILLSET_ROOT="$rigSk" HARNESS_INPUT_CACHE_TIME=1h -- --agent rig-a RIG-TASK-MARKER
rigRun "$rigDirHourTwo" "dddd4444-0000-4000-8000-0000000000b2" MDAT_SKILLSET_ROOT="$rigSk" HARNESS_INPUT_CACHE_TIME=1h MDAT_HARNESS_RESUME_CONTEXT="$rigSandbox/context.jsonl" MDAT_HARNESS_RESUME_MARKER="$rigTmp/resume5.mark" -- --agent rig-a RIG-CORRECTIONS
rigAssert "the same lifetime asked, the original and the resumed request each carry the floor's two hourly markers and one plain"  "$( LC_ALL=C grep -o '"cache_control":{"type":"ephemeral","ttl":"1h"}' "$rigDirHourOne/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o '"cache_control":{"type":"ephemeral","ttl":"1h"}' "$rigDirHourTwo/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o '"cache_control":{"type":"ephemeral"}' "$rigDirHourOne/req.1" "$rigDirHourTwo/req.1" | awk 'END { print NR + 0 ; }' )" 3:3:0
rigAssert "and the resumed system field is the original's, byte for byte"                    "$( [ "$( rigSysOf "$rigDirHourOne/req.1" )" = "$( rigSysOf "$rigDirHourTwo/req.1" )" ] && echo same || echo differ )" same
rigSandbox="$rigSandboxWas"

echo "-- 3c. a resume whose kept calls have no result gives each id one --"
## A run that died inside a tool round keeps its calls in the assistant record, and a provider
## refuses that history for good, so the resume gives each call the result it never had (S6.16). Two
## shapes are held: a death before any result -- the assistant record last -- and a death after the
## first, where a result stands last and the call beside it is the one left hanging. The kept file is
## a real one, cut from a context this package wrote.
rigDirDeath="$rigTmp/s8"
mkdir -p "$rigDirDeath"
rigTwoCallStream(){ ## file, scenario dir
	{
		printf 'event: message_start\ndata: {"type":"message_start","message":{"id":"msg_rig8","type":"message","role":"assistant","content":[],"usage":{"input_tokens":100,"cache_creation_input_tokens":0,"cache_read_input_tokens":5000,"output_tokens":1}}}\n\n'
		printf 'event: content_block_start\ndata: {"type":"content_block_start","index":0,"content_block":{"type":"tool_use","id":"toolu_RIG_A","name":"Glob","input":{}}}\n\n'
		printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":0,"delta":{"type":"input_json_delta","partial_json":"{\\"pattern\\": \\"a*\\", \\"path\\": \\"%s\\"}"}}\n\n' "$2"
		printf 'event: content_block_stop\ndata: {"type":"content_block_stop","index":0}\n\n'
		printf 'event: content_block_start\ndata: {"type":"content_block_start","index":1,"content_block":{"type":"tool_use","id":"toolu_RIG_B","name":"Glob","input":{}}}\n\n'
		printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":1,"delta":{"type":"input_json_delta","partial_json":"{\\"pattern\\": \\"b*\\", \\"path\\": \\"%s\\"}"}}\n\n' "$2"
		printf 'event: content_block_stop\ndata: {"type":"content_block_stop","index":1}\n\n'
		printf 'event: message_delta\ndata: {"type":"message_delta","delta":{"stop_reason":"tool_use"},"usage":{"output_tokens":40}}\n\n'
		printf 'event: message_stop\ndata: {"type":"message_stop"}\n\n'
	} > "$1"
}
rigTwoCallStream "$rigDirDeath/res.1" "$rigDirDeath"
rigTextStream "$rigDirDeath/res.2" RIG-TWO-CALL-ANSWER
rigSandboxWas="$rigSandbox" ; rigSandbox="$rigTmp/sb8" ; mkdir -p "$rigSandbox"
rigRun "$rigDirDeath" "dddd4444-0000-4000-8000-0000000000c1" -- RIG-TASK-MARKER
rigAssert "the run that is to die writes a context, and answers" "$rigRunStatus:$rigRounds:$( ls "$rigSandbox" | grep -c -x context.jsonl )" "0:2:1"
## The cut is the file as the dead run left it: header, system, tools, the task, and the two calls. Taken here, while the
## sandbox is still that run's: the resume below writes over this same file.
cp "$rigSandbox/context.jsonl" "$rigTmp/s8.full"
head -3 "$rigTmp/s8.full" > "$rigTmp/s8.kept"
sed -n '4,5p' "$rigTmp/s8.full" >> "$rigTmp/s8.kept"
rigAssert "the kept file ends on the assistant's two calls, with no result for either" \
	"$( LC_ALL=C awk -v contextMode=validate "${rigAwk[@]}" "$rigTmp/s8.kept" ):$( grep -c -F '"tool_use_id"' "$rigTmp/s8.kept" )" "2:0"
rigDirDeathResume="$rigTmp/s9"
mkdir -p "$rigDirDeathResume"
rigTextStream "$rigDirDeathResume/res.1" RIG-RESUMED-ANSWER
rigSandbox="$rigTmp/sb9" ; mkdir -p "$rigSandbox"
rigRun "$rigDirDeathResume" "dddd4444-0000-4000-8000-0000000000c2" MDAT_HARNESS_RESUME_CONTEXT="$rigTmp/s8.kept" -- RIG-CORRECTIONS
rigAssert "the resumed run ends normally, in one request" "$rigRunStatus:$rigRounds" 0:1
rigAssert "each call the dead run never answered gets its own result" \
	"$( LC_ALL=C grep -o -F '"tool_use_id":"toolu_RIG_' "$rigDirDeathResume/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F '"tool_use_id":"toolu_RIG_A"' "$rigDirDeathResume/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F '"tool_use_id":"toolu_RIG_B"' "$rigDirDeathResume/req.1" | awk 'END { print NR + 0 ; }' )" "2:1:1"
rigAssert "and each says the call did not complete" "$( LC_ALL=C grep -o -F 'the run ended before this call gave a result' "$rigDirDeathResume/req.1" | awk 'END { print NR + 0 ; }' )" 2
rigAssert "the calls go back as they were kept, never rewritten" "$( grep -c -F '"type":"tool_use","id":"toolu_RIG_A","name":"Glob"' "$rigDirDeathResume/req.1" )" 1
rigAssert "the corrections are the last message, after the results" "$( tail -c 300 "$rigDirDeathResume/req.1" | grep -c -F 'RIG-CORRECTIONS' )" 1

## The same death one call later: the run got the first call's result and died before the second's. The
## last kept record is then a tool result, and a repair reading that record alone answers neither call.
## The kept file is the same run's context cut after the first result: messages task, calls, result A.
head -3 "$rigTmp/s8.full" > "$rigTmp/s8a.kept"
sed -n '4,6p' "$rigTmp/s8.full" >> "$rigTmp/s8a.kept"
rigAssert "the kept file ends on the first call's result, the second still unanswered" \
	"$( LC_ALL=C awk -v contextMode=validate "${rigAwk[@]}" "$rigTmp/s8a.kept" ):$( grep -c -F '"tool_use_id":"toolu_RIG_A"' "$rigTmp/s8a.kept" ):$( grep -c -F '"tool_use_id":"toolu_RIG_B"' "$rigTmp/s8a.kept" )" "3:1:0"
rigDirLaterResume="$rigTmp/s10"
mkdir -p "$rigDirLaterResume"
rigTextStream "$rigDirLaterResume/res.1" RIG-RESUMED-ANSWER
rigSandbox="$rigTmp/sb10" ; mkdir -p "$rigSandbox"
rigRun "$rigDirLaterResume" "dddd4444-0000-4000-8000-0000000000c3" MDAT_HARNESS_RESUME_CONTEXT="$rigTmp/s8a.kept" -- RIG-CORRECTIONS
rigAssert "a death after the first result: the resumed run ends normally, in one request" "$rigRunStatus:$rigRounds" 0:1
rigAssert "the call the dead run never answered gets its result, and the one it did is not answered twice" \
	"$( LC_ALL=C grep -o -F '"tool_use_id":"toolu_RIG_A"' "$rigDirLaterResume/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F '"tool_use_id":"toolu_RIG_B"' "$rigDirLaterResume/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F 'the run ended before this call gave a result' "$rigDirLaterResume/req.1" | awk 'END { print NR + 0 ; }' )" "1:1:1"
rigSandbox="$rigSandboxWas"

echo "-- 3d. the same death on the chat wire: its kept call gets a result too --"
## Section 3c holds the Messages wire, whose call is a `tool_use` block. The repair reads the chat wire's
## arm as well -- the call inside `tool_calls`, its result keyed `tool_call_id` -- and nothing held that arm:
## with it removed the whole check still passed. The kept file is again a real context this package wrote,
## on the chat wire, cut at the assistant's call.
rigWireWas="$HARNESS_WIRE" ; rigEndpointWas="$HARNESS_ENDPOINT" ; rigHeaderWas="$HARNESS_EXTRA_HEADERS"
rigOutLightWas="$HARNESS_OUTPUT_TOKENS_LIGHT" ; rigOutMainWas="$HARNESS_OUTPUT_TOKENS_MAIN"
export HARNESS_WIRE=OpenAiChat HARNESS_ENDPOINT="https://harness-context-check.invalid/v1/chat/completions" HARNESS_EXTRA_HEADERS=""
export HARNESS_OUTPUT_TOKENS_LIGHT="" HARNESS_OUTPUT_TOKENS_MAIN=""
rigChatTool(){ ## file, scenario dir -- one tool_calls entry, the chat wire's own stream shape
	printf 'data: {"choices":[{"index":0,"delta":{"tool_calls":[{"index":0,"id":"rig-chat-call","type":"function","function":{"name":"Glob","arguments":"{\\"pattern\\": \\"a*\\", \\"path\\": \\"%s\\"}"}}]}}]}\ndata: {"choices":[{"index":0,"delta":{},"finish_reason":"tool_calls"}],"usage":{"prompt_tokens":100,"completion_tokens":5,"total_tokens":105}}\ndata: [DONE]\n' "$2" > "$1"
}
rigChatText(){ ## file, text
	printf 'data: {"choices":[{"index":0,"delta":{"content":"%s"},"finish_reason":"stop"}],"usage":{"prompt_tokens":20,"completion_tokens":2,"total_tokens":22}}\ndata: [DONE]\n' "$2" > "$1"
}
rigDirChat="$rigTmp/s11"
mkdir -p "$rigDirChat"
rigChatTool "$rigDirChat/res.1" "$rigDirChat"
rigChatText "$rigDirChat/res.2" RIG-CHAT-CALL-ANSWER
rigSandboxWas="$rigSandbox" ; rigSandbox="$rigTmp/sb11" ; mkdir -p "$rigSandbox"
rigRun "$rigDirChat" "dddd4444-0000-4000-8000-0000000000d1" -- RIG-TASK-MARKER
rigAssert "the chat-wire run that is to die writes a context, and answers" "$rigRunStatus:$rigRounds:$( ls "$rigSandbox" | grep -c -x context.jsonl )" "0:2:1"
cp "$rigSandbox/context.jsonl" "$rigTmp/s11.full"
## The chat wire keeps the system text as a message record of its own, so a cut that ends on the call is
## records 1 to 3 where the Messages wire's cut is records 1 and 2.
head -3 "$rigTmp/s11.full" > "$rigTmp/s11.kept"
sed -n '4,6p' "$rigTmp/s11.full" >> "$rigTmp/s11.kept"
## The kept file must be the system record, the task and the call, and nothing else: a count alone would pass
## on a file cut before the call, which is why the call itself is counted too.
rigAssert "the kept chat-wire file ends on the assistant's call, with no result for it" \
	"$( LC_ALL=C awk -v contextMode=validate "${rigAwk[@]}" "$rigTmp/s11.kept" ):$( grep -c -F '"tool_calls"' "$rigTmp/s11.kept" ):$( grep -c -F '"tool_call_id"' "$rigTmp/s11.kept" )" "3:1:0"
rigDirChatResume="$rigTmp/s12"
mkdir -p "$rigDirChatResume"
rigChatText "$rigDirChatResume/res.1" RIG-CHAT-RESUMED-ANSWER
rigSandbox="$rigTmp/sb12" ; mkdir -p "$rigSandbox"
rigRun "$rigDirChatResume" "dddd4444-0000-4000-8000-0000000000d2" MDAT_HARNESS_RESUME_CONTEXT="$rigTmp/s11.kept" -- RIG-CORRECTIONS
rigAssert "the resumed chat-wire run ends normally, in one request" "$rigRunStatus:$rigRounds" 0:1
rigAssert "the call the dead chat-wire run never answered gets its result, and says the call did not complete" \
	"$( LC_ALL=C grep -o -F '"tool_call_id":"rig-chat-call"' "$rigDirChatResume/req.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F 'the run ended before this call gave a result' "$rigDirChatResume/req.1" | awk 'END { print NR + 0 ; }' )" "1:1"
rigSandbox="$rigSandboxWas"
export HARNESS_WIRE="$rigWireWas" HARNESS_ENDPOINT="$rigEndpointWas" HARNESS_EXTRA_HEADERS="$rigHeaderWas"
export HARNESS_OUTPUT_TOKENS_LIGHT="$rigOutLightWas" HARNESS_OUTPUT_TOKENS_MAIN="$rigOutMainWas"

echo "-- 4. an ineligible resume refuses before any request, and the proxy falls back --"
rigDirRefuse="$rigTmp/s3"
mkdir -p "$rigDirRefuse"
rigTextStream "$rigDirRefuse/res.1" NEVER
rm -f "$rigTmp/resume.mark"
rigRun "$rigDirRefuse" "dddd4444-0000-4000-8000-000000000003" HARNESS_MODEL_MAIN=rig-other MDAT_HARNESS_RESUME_CONTEXT="$rigCtx" MDAT_HARNESS_RESUME_MARKER="$rigTmp/resume.mark" -- RIG-CORRECTIONS
rigAssert "another model: rc 7, no request, no mark" "$rigRunStatus:$rigRounds:$( [ -e "$rigTmp/resume.mark" ] && echo marked || echo none )" 7:0:none
rigAssert "and it says why" "$( rigHas "$rigDirRefuse/err" 'the context was kept for model rig-main, this run is rig-other' )" 1
printf '{"type":"context"\n' > "$rigTmp/broken.jsonl"
rigRun "$rigDirRefuse" "dddd4444-0000-4000-8000-000000000004" MDAT_HARNESS_RESUME_CONTEXT="$rigTmp/broken.jsonl" -- RIG-CORRECTIONS
rigAssert "a file that does not parse: rc 7, no request" "$rigRunStatus:$rigRounds" 7:0
## Two writers in one file number its records twice over, and the file then loads nowhere: a context whose writer still runs is not resumed.
. "$rigHere/run/AgentsTools.RunProcesses.decl.include"
sleep 60 &
rigHolder=$!
rigProcNote "$rigHolder"
rigHeld="$( head -1 "$rigCtx" | LC_ALL=C sed -E 's/,"writer_pid":[0-9]+,"writer_start":"[^"]*"//' )"
{ printf '%s,"writer_pid":%s,"writer_start":"%s"}\n' "${rigHeld%\}}" "$rigHolder" "$( AgentsToolsRunProcessStart "$rigHolder" )" ; tail -n +2 "$rigCtx" ; } > "$rigTmp/held.jsonl"
rigRun "$rigDirRefuse" "dddd4444-0000-4000-8000-000000000005" MDAT_HARNESS_RESUME_CONTEXT="$rigTmp/held.jsonl" -- RIG-CORRECTIONS
rigAssert "a context whose writer still runs: rc 7, no request" "$rigRunStatus:$rigRounds" 7:0
rigAssert "and it says why" "$( rigHas "$rigDirRefuse/err" "its writer is still running: process $rigHolder" )" 1
rigProcSignal TERM "$rigHolder" ; wait "$rigHolder" 2> /dev/null
rigRun "$rigDirRefuse" "dddd4444-0000-4000-8000-000000000006" MDAT_HARNESS_RESUME_CONTEXT="$rigTmp/held.jsonl" -- RIG-CORRECTIONS
rigAssert "the same file once that writer has ended: resumed, in one request" "$rigRunStatus:$rigRounds" 0:1

. "$rigHere/board/AgentsTools.ReviewFlow.decl.include"
. "$rigHere/harness/AgentsTools.HarnessResume.decl.include"
rigRecords="$rigTmp/records"
AgentsToolsReviewFlowReviewRecord(){ printf '%s\n' "$3: $4 [$5 $6]" >> "$rigRecords" ; }
rigFakeWs="$rigTmp/fakews"
mkdir -p "$rigFakeWs/.local/temp"
cat > "$rigFakeWs/DistroAgentsConsole.sh" << 'RIGEOF'
#!/usr/bin/env bash
rigIn="$( cat )"
printf '%s|%s\n' "${MDAT_HARNESS_RESUME_CONTEXT:+resume}" "$rigIn" >> "$RIG_CONSOLE_LOG"
if [ -n "${MDAT_HARNESS_RESUME_CONTEXT:-}" ] ; then
	[ "$RIG_CONSOLE_MODE" = ok ] || exit 7
	: > "$MDAT_HARNESS_RESUME_MARKER"
fi
exit 0
RIGEOF
chmod +x "$rigFakeWs/DistroAgentsConsole.sh"
rigProxyRun(){ ## mode
	: > "$rigRecords" ; : > "$rigTmp/console.log"
	## The run starts the console of the workspace it is in, so the fake one is MMDAPP for this call.
	( export RIG_CONSOLE_MODE="$1" RIG_CONSOLE_LOG="$rigTmp/console.log" MDAT_SPAWN_SESSION_ID=rig-new MDAT_SPAWN_LAUNCH_MARKER="$rigFakeWs/.local/temp/rig.launch" MDSC_CMD=rig MMDAPP="$rigFakeWs"
	  AgentsToolsSpawnProxyHarnessResumeRun sess "C1:2.3" "" RIG-FULL-BRIEF "$rigCtx" RIG-CORRECTIONS magic-tester rig-item.md --cli rig 2> /dev/null )
}
rigProxyRun refuse
rigAssert "the proxy falls back once: the resume, then the full brief" "$( tr '\n' '#' < "$rigTmp/console.log" )" "resume|RIG-CORRECTIONS#|RIG-FULL-BRIEF#"
rigAssert "and records the new process with why" "$( cat "$rigRecords" )" "review: restart: new-process (the harness resume from the kept context exited 7 before its first request) [RESTART rig-new]"
rigProxyRun ok
rigAssert "an eligible resume runs once" "$( tr '\n' '#' < "$rigTmp/console.log" )" "resume|RIG-CORRECTIONS#"
rigAssert "and records restart: resumed-context" "$( cat "$rigRecords" )" "review: restart: resumed-context (from $rigSidResume) [RESTART rig-new]"
## Eligibility, from the old session's spawn record.
rigRec="$rigSandbox/$rigSidResume.spawn.md"
printf -- '---\ncli: rig-leg\ncli-setting: rig+-\nhost: %s\nstatus: spawn-ended\n---\n' "$( hostname -s )" > "$rigRec"
AgentsToolsReviewFlowReviewCliResolved(){ printf 'rig-leg' ; }
AgentsToolsReviewFlowReviewCliSetting(){ printf 'rig+-' ; }
rigAssert "a harness session with its kept context is eligible" "$( AgentsReviewContextResumeEligible "$rigRec" ; echo " rc=$?" )" "$rigCtx rc=0"
printf -- '---\ncli: claude-native\ncli-setting: rig+-\nhost: %s\n---\n' "$( hostname -s )" > "$rigTmp/native.md"
rigAssert "a native session is not" "$( AgentsReviewContextResumeEligible "$rigTmp/native.md" ; echo " rc=$?" )" "the old session ran on claude-native, a native CLI, not the universal harness rc=1"
cp "$rigRec" "$rigSandbox/$rigSidFirst.spawn.md"
rigAssert "nor a session whose context another session kept since" "$( AgentsReviewContextResumeEligible "$rigSandbox/$rigSidFirst.spawn.md" ; echo " rc=$?" )" "the kept context belongs to session $rigSidResume, not $rigSidFirst rc=1"
AgentsToolsReviewFlowReviewCliResolved(){ printf 'other-leg' ; }
rigAssert "nor one whose cli changed" "$( AgentsReviewContextResumeEligible "$rigRec" ; echo " rc=$?" )" "the cli is now other-leg, the old session ran on rig-leg rc=1"

echo "-- 5. event-track: one open post, sent 7 s after its first line and by no line early, against a fake Slack --"
. "$rigHere/event-track/AgentsTools.EventTrackFeed.decl.include"
rigSlack="$rigTmp/slack"
: > "$rigSlack"
## The post op's own rendering and cutting are AgentsEventTrackPostCheck's: this fake keeps what the feed hands it,
## each send's end marked, so the order and one-at-a-time show.
AgentsToolsEventTrackFeedSend(){ { printf 'POST %s %s %s\n' "$1" "$2" "$3" ; cat ; printf 'SENT\n' ; } >> "$rigSlack" ; }
rigSidF="ffff6666-0000-4000-8000-000000000002"
AgentsToolsSessionTranscriptLifeStart "$rigSidF" "$rigStore" "audit/2026-10/session-feed.log" magic-tester
AgentsToolsSessionTranscriptEvent "$rigSidF" NOTE "" 0 by rig
rigAssert "no feed before the thread is open" "$( [ -e "$rigWs/.local/agents/sessions/$rigSidF/feed" ] && echo yes || echo no )" no
AgentsToolsEventTrackFeedOpen "$rigSidF" "CRIG:9.9"
AgentsToolsSessionTranscriptEvent "$rigSidF" VERDICT "" 0 item rig-item
rigAssert "a transcript event goes to the open feed too" "$( grep -c ' VERDICT item=rig-item' "$rigWs/.local/agents/sessions/$rigSidF/feed" )" 1
rigPosts(){ grep -c '^POST ' "$rigSlack" ; }
## The removed knobs set, to show they change nothing: the window is fixed in code, and no kind of line sends a post.
## The comms service thread posts a live run's feed; a run's own poster, the one this section measures, runs where its
## caller keeps its own feed (MDAT_SPAWN_PROXY_OWN_FEED), as a rig with no comms thread does.
( MDAT_SPAWN_PROXY_OWN_FEED=1 MDAT_EVENT_TRACK_BATCH_SECONDS=1 MDAT_EVENT_TRACK_IMMEDIATE_KINDS=VERDICT AgentsToolsEventTrackFeedRun "$rigSidF" magic-tester "CRIG:9.9" ) &
rigFeedPid=$!
rigProcNote "$rigFeedPid"
sleep 3
rigAssert "an ordinary line waits in the open post, whatever the removed knobs say" "$( rigPosts )" 0
sleep 3
rigAssert "and is still waiting 6 s after its first line, the window being 7 s" "$( rigPosts )" 0
sleep 5
rigAssert "7 s after its first line the open post goes, with no further line, to the thread" "$( rigPosts ):$( sed -n 1p "$rigSlack" ):$( rigHas "$rigSlack" ' VERDICT item=rig-item' )" "1:POST magic-tester CRIG:9.9 $rigSidF:1"
rigFeed="$rigWs/.local/agents/sessions/$rigSidF/feed"
## The feed is a buffer, never a second log: what was posted is no longer in it.
rigAssert "the feed buffer no longer holds what was posted" "$( cat "$rigFeed" "$rigFeed.posting" 2> /dev/null | grep -c ' VERDICT item=rig-item' )" 0
printf '2030-01-01T00:01:00Z TOOL Read path=/x -> ok 3B/1L 2ms\n' >> "$rigFeed"
printf '2030-01-01T00:01:01Z TOOL Edit path=/x -> refused "ERROR: refused by a hook"\n> ERROR: refused by a hook\n' >> "$rigFeed"
## The feed is polled every 4 s, fixed in code: a line is read within 4 s and its window then runs 7 s.
sleep 5
rigAssert "a refusal does not send the open post: nothing new went 5 s on" "$( rigPosts )" 1
sleep 8
rigAssert "the window ended: one post, the Read first and the refusal last" \
	"$( rigPosts ):$( awk '/^POST /{ postCount++ ; next ; } postCount == 2 && /^2030/ { printf "%s ", $3 ; }' "$rigSlack" )" "2:Read Edit "
rigAssert "the posted lines are gone from the buffer" "$( cat "$rigFeed" "$rigFeed.posting" 2> /dev/null | grep -c 'path=/x' )" 0
printf '2030-01-01T00:01:02Z ROUND n=4 in=1 cache-read=2 cache-write=0 out=3\n' >> "$rigFeed"
printf '2030-01-01T00:01:03Z RESTART n=1 summary=10B\n' >> "$rigFeed"
sleep 5
rigAssert "a ROUND line and a session event (a restart) wait in the open post, as ordinary lines do" "$( rigPosts )" 2
sleep 8
rigAssert "the window ended: the ROUND and the RESTART go in one post" \
	"$( rigPosts ):$( awk '/^POST /{ postCount++ ; next ; } postCount == 3 && /^2030/ { printf "%s ", $2 ; }' "$rigSlack" )" "3:ROUND RESTART "
printf '2030-01-01T00:01:04Z TOOL Glob pattern=* -> ok 1B/1L 1ms\n' >> "$rigFeed"
sleep 5
rigProcSignal TERM "$rigFeedPid" ; wait "$rigFeedPid" 2> /dev/null
rigAssert "what is still open is posted when the poster is stopped" "$( rigPosts ):$( tail -2 "$rigSlack" | grep -c 'TOOL Glob' )" 4:1
## The buffer is `feed`, and `feed.posting` while a post of it is out. `feed.open` is the
## feed's switch (AgentsTools.EventTrackThread.decl.include), which stays, and holds no line.
rigAssert "and no feed buffer is left behind once all of it is posted" "$( ls "$rigWs/.local/agents/sessions/$rigSidF" | grep -c -x -e 'feed' -e 'feed\.posting' ):$( [ -s "$rigWs/.local/agents/sessions/$rigSidF/feed.open" ] && printf lines || printf empty )" "0:empty"
rigAssert "strict order: every line the feed got was posted once, in the order it came" \
	"$( LC_ALL=C awk '/^2030|^20[0-9][0-9]-/ { printf "%s ", $2 ; }' "$rigSlack" )" "VERDICT TOOL TOOL ROUND RESTART TOOL "
rigAssert "one at a time: each send ended before the next began" "$( LC_ALL=C grep -e '^POST ' -e '^SENT$' "$rigSlack" | awk '{ printf "%s ", $1 ; }' )" "POST SENT POST SENT POST SENT POST SENT "
: > "$rigSlack"
rigOpenLeft="$( AgentsToolsEventTrackFeedPost magic-tester "CRIG:9.9" "$( for rigI in 1 2 3 4 5 ; do printf '2030-01-01T00:02:0%sZ TOOL Read path=/a/long/enough/path%s -> ok\n' "$rigI" "$rigI" ; done ; printf '2030-01-01T00:02:06Z ERROR boom\n' )" "$rigSidF" 1 )"
rigAssert "the lines, an error among them, go to the post op whole at the window's end, as one post (the op cuts it to size), nothing left open" \
	"$( rigPosts ):$( sed -n 1p "$rigSlack" ):$( grep -c -e 'TOOL Read path=/a/long/enough/path' -e 'ERROR boom' "$rigSlack" ):$rigOpenLeft" "1:POST magic-tester CRIG:9.9 $rigSidF:6:"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ HARNESS CONTEXT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_CONTEXT: OK (%d assertions, offline, temp store only)\n' "$rigPassCount"
