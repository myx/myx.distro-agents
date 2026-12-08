#!/usr/bin/env bash
## What a spawned member is told to read is prefetched into its first message: run through the real core (MAGIC.md). Offline.
set -u
## The runner gives every test a team rig as the default workspace mode (AgentsRunTests.sh); a run by hand takes the same default, so the result is the same either way.
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-reply.include.sh" || rigRefuse "the rig's reply fixture is missing from the package: sh-test/check-fixtures/rig-reply.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPromptPrefetchCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-mcp-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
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
rigHolds(){ ## file, text
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	rigIn "$( cat "$1" )" "$2"
}
rigCount(){ ## file, text -- how many times the file holds the text
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C grep -o -F -- "$2" "$1" | awk 'END { print NR + 0 ; }'
}
rigOffset(){ ## file, literal text -- the byte offset of its first occurrence, 0-based; empty where it is absent
	LC_ALL=C grep -b -o -F -- "$2" "$1" 2>/dev/null | sed -n 1p | LC_ALL=C cut -d: -f1
}
rigTwoBlockTask(){ ## request file -- yes where the first user record is two blocks and the task block is last
	case "$( cat "$1" )" in
		*'{"role":"user","content":[{"type":"text","text":"'*'","cache_control":{"type":"ephemeral"'*'}},{"type":"text","text":"'*'RIG-TASK-MARKER"}]}'*) printf 'yes' ;;
		*) printf 'no' ;;
	esac
}
rigMemberLayer(){ ## request file -- the member layer at the start of the first user block, before the prefetch block; rig path neutralised
	LC_ALL=C sed -e 's/.*"role":"user","content":\[{"type":"text","text":"//' -e 's/","cache_control".*//' "$1" \
		| LC_ALL=C awk '{ roleAt = index( $0, "\\n\\n## Your role" ) ; if ( roleAt > 0 ) $0 = substr( $0, 1, roleAt - 1 ) ; print ; }' | LC_ALL=C sed -e "s#$rigTmp#<rig>#g"
}
rigMarkers(){ ## file -- how many cache markers the request carries, plain and hourly alike
	LC_ALL=C grep -o '"cache_control":{"type":"ephemeral"' "$1" | awk 'END { print NR + 0 ; }'
}
## The scene skillset: team files, two routines, a member with every file and one with a basic file alone.
rigSectionA="Nothing stops on its own: log, escalate, resolve"
rigSectionB="Every message is addressed, tagged, and sent on a real channel"
rigRoutineFile(){ ## skillset directory, the opening step's text
	{
		printf -- '---\ntype: routine\nexecutors: rig-a\nmaintainers: magic-coordinator\nrequires-session-kind: coworking\n---\n# magic-team.rigroutine.routine — the actual procedure\n\n# Summary\n\nA rig routine.\n\n# Opening steps\n\n1. **rig-own-open**: %s.\n\n# Steps\n\n1. **rig-own-work**: work.\n\n# Closure steps\n\n1. **rig-own-close**: close.\n\n' "$2"
		printf "# Routine's local procedures\n\nNone.\n\n# Routine's local rules\n\nNone.\n\n# Routine-specific tooling\n\nNone.\n\n# Maintainer Notes\n\nNone.\n"
	} > "$1/magic-team/magic-team.rigroutine.routine.md"
}
## The brief the spawner puts first in a dispatch, as far as it tells the member what to read (spawn-brief.document.format.md).
rigBrief="SPAWN-PREPARE-BRIEF: rig-a
read-and-obey: read rig-a.armed.md and the routine through the skillset reader, in full, before you act. Obey them.
Read these two sections of magic-team/magic-team.armed.md with section and not the whole file:
- {name: magic-team, file: magic-team.armed.md, section: $rigSectionA|$rigSectionB}"
rigTask="RIG-TASK-MARKER"

## A scene is one run folder; scenes naming one workspace share its skillset and prefetch cache.
rigSpawn="rig-spawn-one"
rigDir="" rigWs="" rigSandbox="" rigSkills=""
rigScene(){ ## scene name, workspace name
	rigDir="$rigTmp/$1" ; rigWs="$rigTmp/ws-$2" ; rigSandbox="$rigDir/sandbox" ; rigSkills="$rigTmp/skills-$2"
	mkdir -p "$rigDir" "$rigWs/.local/.agents" "$rigSandbox/input" "$rigSandbox/output"
	printf '0' > "$rigDir/round"
	[ ! -d "$rigSkills" ] || return 0
	mkdir -p "$rigSkills/magic-team" "$rigSkills/rig-a" "$rigSkills/rig-c"
	printf 'RIG-TEAM-COMMON-LINE one two\n' > "$rigSkills/magic-team/magic-team.basic.md"
	printf '# %s\n\nRIG-TEAM-SECTION-ONE\n\n# %s\n\nRIG-TEAM-SECTION-TWO\n\n# Something else\n\nRIG-TEAM-UNNAMED\n' "$rigSectionA" "$rigSectionB" > "$rigSkills/magic-team/magic-team.armed.md"
	printf -- '---\nname: magic-team\n---\nteam skill\n' > "$rigSkills/magic-team/SKILL.md"
	## The kind routine is short, so the mixed text stays under the size the reply layer keeps in a file.
	{
		printf -- '---\ntype: routine\nexecutors: rig-a\nmaintainers: magic-coordinator\nrequires-session-kind: coworking\n---\n# magic-team.coworking.routine — the actual procedure\n\n# Summary\n\nA rig kind routine.\n\n# Opening steps\n\n1. **rig-kind-open**: open.\n\n# Steps\n\n1. **rig-kind-work**: work.\n\n# Closure steps\n\n1. **rig-kind-close**: close.\n\n'
		printf "# Routine's local procedures\n\nNone.\n\n# Routine's local rules\n\nNone.\n\n# Routine-specific tooling\n\nNone.\n\n# Maintainer Notes\n\nNone.\n"
	} > "$rigSkills/magic-team/magic-team.coworking.routine.md"
	rigRoutineFile "$rigSkills" RIG-ROUTINE-OPENING
	printf -- '---\nmaintainers: rig\n---\nRIG-A-BASIC own words\n' > "$rigSkills/rig-a/rig-a.basic.md"
	printf -- '---\nstatus: rig\n---\nRIG-A-ARMED-BODY\n' > "$rigSkills/rig-a/rig-a.armed.md"
	printf -- '---\nname: rig-a\n---\nmember skill\n' > "$rigSkills/rig-a/SKILL.md"
	printf 'RIG-C-BASIC own words\n' > "$rigSkills/rig-c/rig-c.basic.md"
	printf -- '---\nname: rig-c\n---\nmember skill\n' > "$rigSkills/rig-c/SKILL.md"
}
rigRecord(){ ## cache-prefix, routine -- the spawn record in the root of the sandbox, as the spawner writes it
	{
		printf -- '---\nspawn-id: %s\nparent-spawn-id: none\n' "$rigSpawn"
		[ -z "$1" ] || printf 'cache-prefix: %s\n' "$1"
		[ -z "$2" ] || printf 'routine: %s\n' "$2"
		printf 'status: spawn-started\n---\n\n# Spawn session: %s\n' "$rigSpawn"
	} > "$rigSandbox/$rigSpawn.spawn.md"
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
rigToolStream(){ ## canned-stream file, tool name, the call's input as a JSON object
	local streamInput
	streamInput="$( printf '%s' "$3" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' )"
	{
		printf 'event: message_start\ndata: {"type":"message_start","message":{"id":"msg_rig1","type":"message","role":"assistant","content":[],"usage":{"input_tokens":100,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,"output_tokens":1}}}\n\n'
		printf 'event: content_block_start\ndata: {"type":"content_block_start","index":0,"content_block":{"type":"tool_use","id":"toolu_RIG","name":"%s","input":{}}}\n\n' "$2"
		printf 'event: content_block_delta\ndata: {"type":"content_block_delta","index":0,"delta":{"type":"input_json_delta","partial_json":"%s"}}\n\n' "$streamInput"
		printf 'event: content_block_stop\ndata: {"type":"content_block_stop","index":0}\n\n'
		printf 'event: message_delta\ndata: {"type":"message_delta","delta":{"stop_reason":"tool_use"},"usage":{"output_tokens":40}}\n\n'
		printf 'event: message_stop\ndata: {"type":"message_stop"}\n\n'
	} > "$1"
}
rigChatTextStream(){ ## canned-stream file, content
	printf 'data: {"choices":[{"index":0,"delta":{"content":"%s"},"finish_reason":"stop"}],"usage":{"prompt_tokens":1,"completion_tokens":1,"total_tokens":20}}\ndata: [DONE]\n' "$2" > "$1"
}
## The run: a spawned member's harness (the spawn session id and the sandbox set), or a plain run with none.
rigWire="AnthropicMessages"
rigPrefetch="on"
## Empty by default: the shared access root, zone, session and cache lifetime a scene names.
rigRoot="" rigTz="" rigSession="" rigCacheTime="" rigNoRequest=""
rigRun(){ ## member, spawned (yes|no), further harness arguments -- the scene's streams are in place
	local runMember="$1" runSpawned="$2" runSpawnWord="RIG_NOT_SPAWNED=1" ; shift 2
	[ "$runSpawned" != yes ] || runSpawnWord="MDAT_SPAWN_SESSION_ID=$rigSpawn"
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" "$runSpawnWord" MDAT_SPAWN_SANDBOX_ROOT="$rigSandbox" MDAT_HARNESS_PREFETCH="$rigPrefetch" RIG_SCENARIO="$rigDir" ${rigTz:+TZ=$rigTz} ${rigSession:+MDAT_SESSION_ID=$rigSession} ${rigCacheTime:+HARNESS_INPUT_CACHE_TIME=$rigCacheTime} \
		HARNESS_PROVIDER_NAME="first-message rig" HARNESS_SELF_NAME="AgentsPromptPrefetchCheck.test.sh" HARNESS_WIRE="$rigWire" HARNESS_CREDENTIAL_NAMES="none" \
		HARNESS_ENDPOINT="https://harness-prompt-prefetch.invalid/v1/messages" HARNESS_HOST="harness-prompt-prefetch.invalid" HARNESS_EXTRA_HEADERS="anthropic-version: 2023-06-01" \
		HARNESS_MODEL_LIGHT="rig-light" HARNESS_MODEL_MAIN="rig-main" HARNESS_TOKEN_LIGHT="rig-not-a-credential" HARNESS_TOKEN_MAIN="rig-not-a-credential" \
		HARNESS_OUTPUT_TOKENS_LIGHT="4101" HARNESS_OUTPUT_TOKENS_MAIN="4202" MDAT_HARNESS_CONTEXT_TOKENS=0 MDAT_HARNESS_MAX_RESTARTS=1 \
		bash "$rigHarness" ${runMember:+--agent "$runMember"} --access-root "${rigRoot:-$rigDir}" --access-write-root "$rigSkills" "$@" "$rigTask" ) > "$rigDir/out" 2> "$rigDir/err"
	rigRunStatus=$?
	[ "$( cat "$rigDir/round" )" != 0 ] || [ -n "$rigNoRequest" ] || rigRefuse "the harness issued no request at all -- its stderr: $( head -5 "$rigDir/err" )"
}
rigReq(){ ## round -- the messages of that request, as sent
	LC_ALL=C sed 's/.*"messages":\[//' "$rigDir/req.$1"
}
## The text a tool result holds in the request that answers a call, JSON-escaped as it was sent, with the reply layer's date left out.
rigEscapedResult(){ ## request file
	rigReplyBare < "$1" | LC_ALL=C awk '
		{
			callHead = "\"tool_use_id\":\"toolu_RIG\",\"content\":\"" ;
			headAt = index( $0, callHead ) ;
			if ( headAt == 0 ) { next ; }
			restText = substr( $0, headAt + length( callHead ) ) ;
			outText = "" ;
			for ( charAt = 1 ; charAt <= length( restText ) ; charAt++ ) {
				oneChar = substr( restText, charAt, 1 ) ;
				if ( oneChar == "\\" ) { outText = outText oneChar substr( restText, charAt + 1, 1 ) ; charAt++ ; continue ; }
				if ( oneChar == "\"" ) { break ; }
				outText = outText oneChar ;
			}
			print outText ;
		}
	'
}
## The entry the prefetch keeps for a read: the skill, the file and the sections.
rigReadEntry(){ ## name, file, sections
	printf '%s' "$rigWs/.local/agents/prefetch/read.$1.$2.$( printf '%s' "${3:-}" | cksum | cut -d ' ' -f 1 )"
}
rigOneLine="Already in this run's first message, unchanged since then"
rigSecJson="$rigSectionA|$rigSectionB"
rigSkillCall(){ ## name, file, extra members of the call's input (as JSON members, or empty)
	printf '{"name":"%s","file":"%s"%s}' "$1" "$2" "${3:+,$3}"
}

echo "-- 1. a spawned member's first message: its armed file, then the task --"
rigScene served shared ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigServedDir="$rigDir"
rigAssert "the run ends normally"                                                         "$rigRunStatus" 0
rigAssert "the first message is two text blocks, the read with a marker at its end and the task block after it, the task its last words" \
	"$( rigIn "$( rigReq 1 )" '{"role":"user","content":[{"type":"text","text":"' ):$( rigIn "$( rigReq 1 )" '","cache_control":{"type":"ephemeral"' ):$( case "$( rigReq 1 )" in (*'RIG-TASK-MARKER"}]}]}') printf yes ;; (*) printf no ;; esac )" yes:yes:yes
rigAssert "three markers a request: the moving one, the floor, the member+prefetch block"  "$( rigMarkers "$rigDir/req.1" )" 3
rigAssert "the read is the member's armed file, as the Skill tool serves it, front matter and all"  "$( rigIn "$( rigReq 1 )" 'RIG-A-ARMED-BODY' ):$( rigIn "$( rigReq 1 )" 'status: rig' )" yes:yes
rigAssert "and nothing else: no basic file again, no team file, no tool index"             "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigCount "$rigDir/req.1" 'RIG-A-BASIC own words' ):$( rigIn "$( rigReq 1 )" 'RIG-TEAM-' ):$( rigIn "$( rigReq 1 )" 'Tool index' )" 1:1:no:no
rigAssert "the team's basic file is in the system text alone, once"                        "$( rigCount "$rigDir/req.1" 'RIG-TEAM-COMMON-LINE' )" 1
rigAssert "the prefetch says on stderr what it did"                                       "$( rigIn "$( cat "$rigDir/err" )" 'prefetched the reads of the rig-a skill into the first message -- ' ):$( rigIn "$( cat "$rigDir/err" )" '0 from the cache, 1 built' )" yes:yes

echo "-- 1b. it is what the Skill read serves --"
rigScene read shared ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall rig-a rig-a.armed.md )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a no
rigEscaped="$( rigEscapedResult "$rigDir/req.2" )"
rigAssert "control: a run that is no spawned session reads the armed file itself"           "$( rigIn "$rigEscaped" 'RIG-A-ARMED-BODY' )" yes
rigAssert "and its first message is the member block then the task, three markers"     "$( rigTwoBlockTask "$rigDir/req.1" ):$( rigMarkers "$rigDir/req.1" )" yes:3
rigAssert "the first block of the spawned run holds that very text, byte for byte"          "$( [ -n "$rigEscaped" ] && rigIn "$( LC_ALL=C sed -e 's/.*"messages":\[{"role":"user","content":\[{"type":"text","text":"//' -e 's/","cache_control".*//' "$rigServedDir/req.1" )" "$rigEscaped" )" yes

echo "-- 1c. the sections the brief names come with it, and only those --"
rigTask="$rigBrief"$'\n'"RIG-TASK-MARKER"
rigScene brief brief ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigBriefDir="$rigDir"
rigAssert "the armed file is in the first block; both named sections are in the system text and preloaded beside it" "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigCount "$rigDir/req.1" 'RIG-TEAM-SECTION-ONE' ):$( rigCount "$rigDir/req.1" 'RIG-TEAM-SECTION-TWO' )" 1:2:2
rigAssert "a section the brief does not name is not read into the session block: it is in the system text alone" "$( rigCount "$rigDir/req.1" 'RIG-TEAM-SECTION-ONE' ):$( rigIn "$( rigReq 1 )" 'RIG-TEAM-UNNAMED' ):$( rigCount "$rigDir/req.1" 'RIG-TEAM-COMMON-LINE' )" 2:no:1
rigAssert "still three markers: the reads are one block"                                      "$( rigMarkers "$rigDir/req.1" )" 3
rigAssert "the task block is the brief and the task, after them"                             "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigIn "$( rigReq 1 )" 'SPAWN-PREPARE-BRIEF: rig-a' ):$( rigIn "$( rigReq 1 )" 'RIG-TASK-MARKER"}]}' )" 1:yes:yes
rigAssert "the prefetch says it carried two reads"                                          "$( rigIn "$( cat "$rigDir/err" )" 'prefetched the reads of the rig-a skill' )" yes
rigScene read-sec brief ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall magic-team magic-team.armed.md "\"section\":\"$rigSecJson\"" )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a no
rigEscaped="$( rigEscapedResult "$rigDir/req.2" )"
rigAssert "the sections are what the Skill read of those sections serves, byte for byte"    "$( rigIn "$rigEscaped" 'RIG-TEAM-SECTION-ONE' ):$( [ -n "$rigEscaped" ] && rigIn "$( LC_ALL=C sed -e 's/.*"messages":\[{"role":"user","content":\[{"type":"text","text":"//' -e 's/","cache_control".*//' "$rigBriefDir/req.1" )" "$rigEscaped" )" yes:yes

echo "-- 2. armed at its start: the first acting call is not redirected --"
rigTask="RIG-TASK-MARKER"
rigScene armed shared ; rigRecord "" ""
rigToolStream "$rigDir/res.1" Write "{\"file_path\":\"$rigDir/ws-out.txt\",\"content\":\"RIG-WRITTEN\"}" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "the Write of the first round lands"                                            "$( cat "$rigDir/ws-out.txt" 2> /dev/null )" "RIG-WRITTEN"
rigAssert "and its result is not the redirect to the duty file"                           "$( rigIn "$( rigReq 2 )" 'read your duty file first' )" no
rigAssert "the arming is recorded in the sandbox as a read would record it"              "$( [ -s "$rigSandbox/$rigSpawn.armed" ] && printf yes || printf no )" yes

echo "-- 3. the same read asked later --"
rigScene again shared ; rigRecord "" "" ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall rig-a rig-a.armed.md )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "the armed file, read whole, unchanged: one line says it is in the first message"  "$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigCount "$rigDir/req.2" 'RIG-A-ARMED-BODY' )" yes:1:1
rigScene again-range shared ; rigRecord "" "" ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall rig-a rig-a.armed.md '"offset":1,"limit":5' )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "a range of it is served as it was"                                             "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-A-ARMED-BODY' )" 1:no:2
rigScene again-basic shared ; rigRecord "" "" ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall rig-a rig-a.basic.md )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "the basic file, which the run is not told to read and which its system text holds, is served as it was"  "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-A-BASIC own words' )" 1:no:2
rigScene again-bundle shared ; rigRecord "" "" ; rigToolStream "$rigDir/res.1" Skill '{"skill":"rig-a"}' ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "a default Skill load is the whole bundle, as it was: the team file whole, the member's files, no one line"  "$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-TEAM-UNNAMED' ):$( rigCount "$rigDir/req.2" 'RIG-A-ARMED-BODY' )" no:2:2
rigScene again-team shared ; rigRecord "" "" ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall magic-team magic-team.armed.md )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "another file, the team's armed file whole, is served whole"                    "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-TEAM-UNNAMED' )" 1:no:2
rigTask="$rigBrief"$'\n'"RIG-TASK-MARKER"
rigScene again-sec brief ; rigRecord "" "" ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall magic-team magic-team.armed.md "\"section\":\"$rigSecJson\"" )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "the sections the brief names, asked as it names them: one line, and the text is in the context once"  "$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.1" 'RIG-TEAM-SECTION-ONE' ):$( rigCount "$rigDir/req.2" 'RIG-TEAM-SECTION-ONE' )" yes:2:2
rigScene again-sec1 brief ; rigRecord "" "" ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall magic-team magic-team.armed.md "\"section\":\"$rigSectionA\"" )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "one of them alone is another read, and is served as it was"                    "$( rigCount "$rigDir/req.1" 'RIG-TEAM-SECTION-ONE' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-TEAM-SECTION-ONE' )" 2:no:3
rigScene again-other brief ; rigRecord "" "" ; rigToolStream "$rigDir/res.1" Skill '{"skill":"rig-c"}' ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "another member's skill is served as it was"                                    "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigIn "$( rigReq 2 )" 'member skill' )" 1:no:yes
rigTask="RIG-TASK-MARKER"
rigScene changed changed ; rigRecord "" ""
rigToolStream "$rigDir/res.1" Edit "{\"file_path\":\"$rigSkills/rig-a/rig-a.armed.md\",\"old_string\":\"RIG-A-ARMED-BODY\",\"new_string\":\"RIG-A-ARMED-CHANGED\"}"
rigToolStream "$rigDir/res.2" Skill "$( rigSkillCall rig-a rig-a.armed.md )" ; rigTextStream "$rigDir/res.3" RIG-DONE ; rigRun rig-a yes
rigAssert "a source changed after the prefetch: the file is served whole, with the change"   "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigIn "$( rigReq 3 )" "$rigOneLine" ):$( rigCount "$rigDir/req.3" 'RIG-A-ARMED-CHANGED' )" 1:no:2

echo "-- 4. the internal cache, stamped with every source --"
rigTask="$rigBrief"$'\n'"RIG-TASK-MARKER"
rigScene cache1 cache ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "the first spawn builds both reads and keeps them"                              "$( rigIn "$( cat "$rigDir/err" )" '0 from the cache, 2 built' ):$( [ -f "$( rigReadEntry rig-a rig-a.armed.md )" ] && printf kept || printf missing ):$( [ -f "$( rigReadEntry magic-team magic-team.armed.md "$rigSecJson" )" ] && printf kept || printf missing )" yes:kept:kept
rigAssert "an entry holds the text under a stamp of its sources"                          "$( rigHolds "$( rigReadEntry rig-a rig-a.armed.md )" 'RIG-A-ARMED-BODY' ):$( head -1 "$( rigReadEntry rig-a rig-a.armed.md )" | LC_ALL=C cut -c1-6 )" yes:"stamp "
rigTamper(){ ## entry file, from, to -- the words of the entry's text changed, its stamp as it was
	LC_ALL=C sed "s/$2/$3/g" "$1" > "$1.new" && mv -f "$1.new" "$1"
}
rigTamper "$( rigReadEntry rig-a rig-a.armed.md )" RIG-A-ARMED-BODY RIG-A-ARMED-CACHED
rigTamper "$( rigReadEntry magic-team magic-team.armed.md "$rigSecJson" )" RIG-TEAM-SECTION-ONE RIG-TEAM-SECTION-CACHED
rigScene cache2 cache ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "no source changed: the next spawn is served from the entries, not built again"  "$( rigIn "$( rigReq 1 )" 'RIG-A-ARMED-CACHED' ):$( rigIn "$( rigReq 1 )" 'RIG-TEAM-SECTION-CACHED' ):$( rigIn "$( cat "$rigDir/err" )" '2 from the cache, 0 built' )" yes:yes:yes
rigChange(){ ## file, from, to -- one word of a source changed to another of the same length
	LC_ALL=C sed "s/$2/$3/" "$1" > "$1.new" && mv -f "$1.new" "$1"
}
rigScene cache3 cache ; rigRecord "" "" ; rigChange "$rigSkills/rig-a/rig-a.armed.md" ARMED-BODY ARMEX-BODY ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "the armed file changed, at once and by as many bytes as it had: rebuilt, never the entry; the other entry is still good"  "$( rigIn "$( rigReq 1 )" 'RIG-A-ARMEX-BODY' ):$( rigIn "$( rigReq 1 )" 'RIG-A-ARMED-CACHED' ):$( rigIn "$( rigReq 1 )" 'RIG-TEAM-SECTION-CACHED' ):$( rigIn "$( cat "$rigDir/err" )" '1 from the cache, 1 built' )" yes:no:yes:yes
rigAssert "and the entry is written anew"                                                  "$( rigHolds "$( rigReadEntry rig-a rig-a.armed.md )" 'RIG-A-ARMEX-BODY' ):$( rigHolds "$( rigReadEntry rig-a rig-a.armed.md )" 'CACHED' )" yes:no
rigTamper "$( rigReadEntry rig-a rig-a.armed.md )" RIG-A-ARMEX-BODY RIG-A-ARMEX-CACHED
rigScene cache4 cache ; rigRecord "" "" ; rigChange "$rigSkills/magic-team/magic-team.armed.md" SECTION-TWO SECTION-TW0 ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "the team's armed file changed: the sections are read again, the armed file is not"  "$( rigIn "$( rigReq 1 )" 'RIG-TEAM-SECTION-TW0' ):$( rigIn "$( rigReq 1 )" 'RIG-TEAM-SECTION-CACHED' ):$( rigIn "$( rigReq 1 )" 'RIG-A-ARMEX-CACHED' )" yes:no:yes
rigTamper "$( rigReadEntry magic-team magic-team.armed.md "$rigSecJson" )" RIG-TEAM-SECTION-ONE RIG-TEAM-SECTION-CACHED
rigScene cache5 cache ; rigRecord "" "" ; rigChange "$rigSkills/magic-team/magic-team.basic.md" "one two" "one tw0" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "the team's basic file changed: it is the system text of the run, which carries it at once; the reads are good"  "$( rigHolds "$rigDir/req.1" 'RIG-TEAM-COMMON-LINE one tw0' ):$( rigIn "$( cat "$rigDir/err" )" '2 from the cache, 0 built' )" yes:yes
printf 'this is no cache entry\n' > "$( rigReadEntry rig-a rig-a.armed.md )"
rigScene cache6 cache ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "a damaged entry is built over, the run goes on"                                "$( rigIn "$( rigReq 1 )" 'RIG-A-ARMEX-BODY' ):$( rigHolds "$( rigReadEntry rig-a rig-a.armed.md )" 'RIG-A-ARMEX-BODY' ):$rigRunStatus" yes:yes:0

echo "-- 5. the routine's text, where the spawn record asks for the routine's prefix --"
rigTask="RIG-TASK-MARKER"
rigScene routine1 routine ; rigRecord routine magic-team.rigroutine.routine.md ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "cache-prefix: routine: the first message holds the routine mixed with its kind routine, after the armed file"  "$( rigIn "$( rigReq 1 )" 'RIG-ROUTINE-OPENING' ):$( rigIn "$( rigReq 1 )" 'rig-own-work' ):$( rigIn "$( rigReq 1 )" 'RIG-A-ARMED-BODY' )" yes:yes:yes
rigAssert "in the same block, so three markers still"                                       "$( rigMarkers "$rigDir/req.1" )" 3
rigAssert "the routine text is kept in an entry of its own"                                "$( [ -f "$rigWs/.local/agents/prefetch/routine.magic-team.rigroutine.routine.md" ] && printf kept || printf missing )" kept
## The same routine built again, elsewhere and later, is the same bytes, in the entry and the first message.
rigRoutineBlock(){ ## request file -- the routine's block of the first message as sent: from its marker to the run's own paths, which the notes after it name
	LC_ALL=C sed -e 's/.*"messages":\[//' -e 's/.*read for you before your task://' -e "s#$rigTmp.*##" "$1"
}
rigEntryText(){ ## entry file -- the entry without the stamp lines (a checksum, a size and the path of each input, the one thing that names its workspace)
	LC_ALL=C grep -v -E '^[0-9]+ [0-9]+ ' "$1"
}
rigFirstEntry="$rigWs/.local/agents/prefetch/routine.magic-team.rigroutine.routine.md" ; rigFirstReq="$rigDir/req.1"
sleep 2
rigScene routine1b routineb ; rigRecord routine magic-team.rigroutine.routine.md ; rigSession="rig-session-routine-b" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes ; rigSession=""
rigAssert "built again in another workspace and session, seconds later: the entry is the same bytes"  "$( [ -s "$rigFirstEntry" ] && [ -n "$( rigEntryText "$rigFirstEntry" )" ] && [ "$( rigEntryText "$rigFirstEntry" )" = "$( rigEntryText "$rigWs/.local/agents/prefetch/routine.magic-team.rigroutine.routine.md" )" ] && echo identical )" identical
rigAssert "and so is the block of the first message"                                       "$( [ -n "$( rigRoutineBlock "$rigFirstReq" )" ] && [ "$( rigRoutineBlock "$rigFirstReq" )" = "$( rigRoutineBlock "$rigDir/req.1" )" ] && echo identical )" identical
rigScene routine1 routine
LC_ALL=C sed "s/RIG-ROUTINE-OPENING/RIG-ROUTINE-CACHED/g" "$rigWs/.local/agents/prefetch/routine.magic-team.rigroutine.routine.md" > "$rigTmp/entry.new" && mv -f "$rigTmp/entry.new" "$rigWs/.local/agents/prefetch/routine.magic-team.rigroutine.routine.md"
rigScene routine2 routine ; rigRecord routine magic-team.rigroutine.routine.md ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "unchanged: served from its entry"                                               "$( rigIn "$( rigReq 1 )" 'RIG-ROUTINE-CACHED' )" yes
rigScene routine3 routine ; rigRecord routine magic-team.rigroutine.routine.md ; rigRoutineFile "$rigSkills" RIG-ROUTINE-CHANGED ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "the routine file changed: rebuilt"                                              "$( rigIn "$( rigReq 1 )" 'RIG-ROUTINE-CHANGED' ):$( rigIn "$( rigReq 1 )" 'CACHED' )" yes:no
rigScene routine4 routine ; rigRecord armed magic-team.rigroutine.routine.md ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "cache-prefix: armed: no routine text"                                           "$( rigIn "$( rigReq 1 )" 'RIG-ROUTINE-' ):$( rigIn "$( rigReq 1 )" 'RIG-A-ARMED-BODY' )" no:yes
rigScene routine5 routine ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "a record with no cache-prefix: no routine text"                                 "$( rigIn "$( rigReq 1 )" 'RIG-ROUTINE-' ):$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' )" no:1
rigScene routine6 routine ; rm -f "$rigSandbox/$rigSpawn.spawn.md" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "no record at all: the armed file alone"                                         "$( rigIn "$( rigReq 1 )" 'RIG-ROUTINE-' ):$( rigIn "$( rigReq 1 )" 'RIG-A-ARMED-BODY' )" no:yes

echo "-- 5b. a later read of the routine: the same one line, while the mixed text is unchanged --"
rigBashJson(){ ## the Bash call that runs --get-routine-text, in the scene's own folder, which is an access root of the run
	printf '{"cwd":"%s","command":%s}' "$rigDir" "$( printf '%s' "bash \"$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsSession.fn.sh\" --get-routine-text magic-team.rigroutine.routine.md" | LC_ALL=C sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/^/"/' -e 's/$/"/' )"
}
rigScene rd rd ; rigRecord routine magic-team.rigroutine.routine.md ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall magic-team magic-team.rigroutine.routine.md )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "the routine file, read whole: one line, and the routine's text is in the context once"  "$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-ROUTINE-OPENING' )" yes:1
rigScene rd-kind rd ; rigRecord routine magic-team.rigroutine.routine.md ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall magic-team magic-team.coworking.routine.md )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "so is the routine file of its kind"                                             "$( rigCount "$rigDir/req.1" 'RIG-ROUTINE-OPENING' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" )" 1:yes
rigScene rd-range rd ; rigRecord routine magic-team.rigroutine.routine.md ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall magic-team magic-team.rigroutine.routine.md '"offset":1,"limit":40' )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "a range of the routine file is served as it was"                                "$( rigCount "$rigDir/req.1" 'RIG-ROUTINE-OPENING' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-ROUTINE-OPENING' )" 1:no:2
rigScene rd-text rd ; rigRecord routine magic-team.rigroutine.routine.md ; rigToolStream "$rigDir/res.1" Bash "$( rigBashJson )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "--get-routine-text of that routine, run by the member: one line, not the text again"  "$( rigCount "$rigDir/req.1" 'RIG-ROUTINE-OPENING' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-ROUTINE-OPENING' )" 1:yes:1
rigScene rd-armed rd ; rigRecord armed magic-team.rigroutine.routine.md ; rigToolStream "$rigDir/res.1" Skill "$( rigSkillCall magic-team magic-team.rigroutine.routine.md )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "cache-prefix: armed: the routine was not read in, so its file is served whole"  "$( rigCount "$rigDir/req.1" 'RIG-ROUTINE-OPENING' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-ROUTINE-OPENING' )" 0:no:1
rigScene rd-text-armed rd ; rigRecord armed magic-team.rigroutine.routine.md ; rigToolStream "$rigDir/res.1" Bash "$( rigBashJson )" ; rigTextStream "$rigDir/res.2" RIG-DONE ; rigRun rig-a yes
rigAssert "and --get-routine-text prints the text"                                         "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigIn "$( rigReq 2 )" "$rigOneLine" ):$( rigCount "$rigDir/req.2" 'RIG-ROUTINE-OPENING' )" 1:no:1
rigScene rd-chg rdchg ; rigRecord routine magic-team.rigroutine.routine.md
rigToolStream "$rigDir/res.1" Edit "{\"file_path\":\"$rigSkills/magic-team/magic-team.rigroutine.routine.md\",\"old_string\":\"RIG-ROUTINE-OPENING\",\"new_string\":\"RIG-ROUTINE-CHANGED\"}"
rigToolStream "$rigDir/res.2" Bash "$( rigBashJson )"
rigToolStream "$rigDir/res.3" Skill "$( rigSkillCall magic-team magic-team.rigroutine.routine.md )" ; rigTextStream "$rigDir/res.4" RIG-DONE ; rigRun rig-a yes
rigAssert "the routine changed after the prefetch: --get-routine-text prints its text, with the change"  "$( rigIn "$( rigReq 3 )" "$rigOneLine" ):$( rigCount "$rigDir/req.3" 'RIG-ROUTINE-CHANGED' )" no:2
rigAssert "and the file read too"                                                          "$( rigIn "$( rigReq 4 )" "$rigOneLine" ):$( rigCount "$rigDir/req.4" 'RIG-ROUTINE-CHANGED' )" no:3

echo "-- 5c. the member layer, at the start of the first user block, says what it read is in the first message and the run is armed --"
rigRoot="$rigWs"
rigScene sys shared ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigMember="$( rigMemberLayer "$rigDir/req.1" )"
rigAssert "the team system carries the team's basic; the member layer carries the one conditional sentence: prefetched means armed, otherwise read it"  "$( rigIn "$( LC_ALL=C sed -e 's/.*"system":"//' -e 's/","tools":.*//' -e "s#$rigTmp#<rig>#g" "$rigDir/req.1" )" 'RIG-TEAM-COMMON-LINE' ):$( rigIn "$rigMember" 'Your own rig-a.armed.md is what arms you. Where the tooling has already put what that read would give you into your first message, ahead of your task, you are armed and do not read it again. Otherwise read it with the Skill tool, name rig-a and file rig-a.armed.md, before your first acting call.' )" yes:yes
rigAssert "it names no sections where none are carried, and no longer says the file is not included"  "$( rigIn "$rigMember" 'sections' ):$( rigIn "$rigMember" 'not included here' )" no:no
rigAssert "it names no routine where none is carried, and does not mention a cache or a prefetch"  "$( rigIn "$rigMember" 'your routine' ):$( rigIn "$rigMember" 'cache' ):$( rigIn "$rigMember" 'prefetch' )" no:no:no
rigMemberPlain="$rigMember"
rigTask="$rigBrief"$'\n'"RIG-TASK-MARKER"
rigScene sys-brief shared ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "with the sections carried, the member layer still names none of them: it is the plain run's byte for byte"  "$( [ -n "$rigMemberPlain" ] && [ "$rigMemberPlain" = "$( rigMemberLayer "$rigDir/req.1" )" ] && printf same || printf differ ):$( rigIn "$( cat "$rigDir/req.1" )" 'RIG-TEAM-SECTION-ONE' )" same:yes
rigTask="RIG-TASK-MARKER"
rigScene sys-routine shared ; rigRecord routine magic-team.rigroutine.routine.md ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigMemberRoutine="$( rigMemberLayer "$rigDir/req.1" )"
rigAssert "with the routine's text carried, the member layer still names no routine: the plain run's byte for byte"  "$( [ "$rigMemberPlain" = "$rigMemberRoutine" ] && printf same || printf differ ):$( rigIn "$rigMemberRoutine" 'your routine' )" same:no
rigPrefetch="off" ; rigScene sys-off shared ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes ; rigPrefetch="on"
rigAssert "no prefetch: the member layer is the same conditional sentence, not a different one"  "$( [ "$rigMemberPlain" = "$( rigMemberLayer "$rigDir/req.1" )" ] && printf same || printf differ )" same
rigScene sys-nospawn shared ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a no
rigAssert "a run that is no spawned session: the member layer is the spawned run's byte for byte -- it is shared by every session"  "$( [ "$rigMemberPlain" = "$( rigMemberLayer "$rigDir/req.1" )" ] && printf same || printf differ )" same
rigRoot=""

echo "-- 6. where there is no prefetch, and where nothing else is touched --"
rigScene nofile shared ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-c yes
rigAssert "a member with no armed file: the member block then the task"                "$( rigTwoBlockTask "$rigDir/req.1" )" yes
rigPrefetch="off" ; rigScene off shared ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes ; rigPrefetch="on"
rigAssert "started with MDAT_HARNESS_PREFETCH=off: the member block then the task, three markers, and not armed"  "$( rigTwoBlockTask "$rigDir/req.1" ):$( rigMarkers "$rigDir/req.1" ):$( [ -e "$rigSandbox/$rigSpawn.armed" ] && printf armed || printf unarmed )" yes:3:unarmed
rigScene served-call shared ; rigRecord "" ""
rigServedOut="$( printf '%s' '{"skill":"rig-a"}' | ( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_SESSION_ID="$rigSpawn" MDAT_SPAWN_SANDBOX_ROOT="$rigSandbox" MDAT_SPAWN_AGENT=rig-a bash "$rigHarness" --intern-tool Skill ) 2> /dev/null )"
rigAssert "a served call, a native client's, is the bundle with the team's basic file, as it was"  "$( rigIn "$rigServedOut" 'RIG-A-ARMED-BODY' ):$( rigIn "$rigServedOut" 'RIG-TEAM-COMMON-LINE' ):$( rigIn "$rigServedOut" "$rigOneLine" )" yes:yes:no
rigServedHad="$( rigCount "$rigServedDir/req.1" 'RIG-A-ARMED-BODY' )"
rigAssert "nothing of the prefetch is in the sandbox's input/, where the run did prefetch"  "$rigServedHad:$( LC_ALL=C grep -r -l 'RIG-A-ARMED-BODY' "$rigServedDir/sandbox/input" 2> /dev/null | awk 'END { print NR + 0 ; }' )" 1:0
rigAssert "nor in the spawn record, which is as the spawner wrote it"                       "$rigServedHad:$( rigIn "$( cat "$rigServedDir/sandbox/$rigSpawn.spawn.md" )" 'RIG-A-' )" 1:no
rigAssert "nor in the output folder"                                                       "$rigServedHad:$( LC_ALL=C grep -r -l 'RIG-A-ARMED-BODY' "$rigServedDir/sandbox/output" 2> /dev/null | awk 'END { print NR + 0 ; }' )" 1:0

echo "-- 7. the chat-completions wire: the same text as one string --"
rigWire="OpenAiChat"
rigScene chat shared ; rigRecord "" "" ; rigChatTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "the user message is one string: the read, then the task"                        "$( rigIn "$( cat "$rigDir/req.1" )" 'RIG-A-ARMED-BODY' ):$( rigIn "$( cat "$rigDir/req.1" )" 'RIG-TASK-MARKER"}' ):$( rigCount "$rigDir/req.1" 'cache_control' )" yes:yes:0
rigAssert "in that order"                                                                  "$( LC_ALL=C awk 'BEGIN { RS = "\001" ; } { armedAt = index( $0, "RIG-A-ARMED-BODY" ) ; taskAt = index( $0, "RIG-TASK-MARKER" ) ; print ( armedAt > 0 && taskAt > armedAt ) ? "ordered" : "not" ; }' "$rigDir/req.1" )" ordered
rigAssert "the run's own roots are in the user message between the read and the task, and the system message names neither the sandbox nor the spawn"  "$( LC_ALL=C awk 'BEGIN { RS = "\001" ; } { userAt = index( $0, "\"role\":\"user\"" ) ; armedAt = index( $0, "RIG-A-ARMED-BODY" ) ; rootAt = index( $0, "sessions/rig-spawn-one/results" ) ; taskAt = index( $0, "RIG-TASK-MARKER" ) ; print ( userAt > 0 && armedAt > userAt && rootAt > armedAt && taskAt > rootAt && index( substr( $0, 1, userAt ), "rig-spawn-one" ) == 0 && index( substr( $0, 1, userAt ), "/sandbox" ) == 0 ) ? "ordered" : "not" ; }' "$rigDir/req.1" )" ordered
rigAssert "the team's basic file is in the system message once"                            "$( rigCount "$rigDir/req.1" 'RIG-TEAM-COMMON-LINE' )" 1
rigWire="AnthropicMessages"

echo "-- 8. two spawns of one member: the same bytes through the prefetch marker, apart in the task block alone --"
## What is of one run alone is in the task block, after the marker, so every spawn of a member sends one head.
rigPfEnd(){ ## request file -- the byte at which the marker that ends the prefetch block ends
	LC_ALL=C awk 'BEGIN { RS = "\001" ; markText = "\"cache_control\":{\"type\":\"ephemeral\"" ; } { messagesAt = index( $0, "\"messages\":[" ) ; markAt = index( substr( $0, messagesAt ), markText ) ; print messagesAt + markAt - 1 + length( markText ) - 1 ; }' "$1"
}
rigTask="$rigBrief"$'\n'"RIG-TASK-ONE"
rigSpawn="rig-spawn-two" rigSession="rig-session-two" rigTz="Pacific/Kiritimati"
rigScene twin1 twin ; rigRoot="$rigWs" ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes ; rigTwinOne="$rigDir" ; rigOneStatus="$rigRunStatus"
rigTask="$rigBrief"$'\n'"RIG-TASK-TWO is another task, and a longer one"
rigSpawn="rig-spawn-three" rigSession="rig-session-three" rigTz="Etc/GMT+12"
rigScene twin2 twin ; rigRoot="$rigWs" ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigTwinTwo="$rigDir"
rigSpawn="rig-spawn-one" rigSession="" rigTz="" rigRoot="" ; rigTask="RIG-TASK-MARKER"
rigPfEndOne="$( rigPfEnd "$rigTwinOne/req.1" )" ; rigPfEndTwo="$( rigPfEnd "$rigTwinTwo/req.1" )"
head -c "$rigPfEndOne" "$rigTwinOne/req.1" > "$rigTmp/twin.head.1" ; head -c "$rigPfEndTwo" "$rigTwinTwo/req.1" > "$rigTmp/twin.head.2"
tail -c +"$(( rigPfEndOne + 1 ))" "$rigTwinOne/req.1" > "$rigTmp/twin.task.1" ; tail -c +"$(( rigPfEndTwo + 1 ))" "$rigTwinTwo/req.1" > "$rigTmp/twin.task.2"
rigDiffAt="$( cmp -l "$rigTwinOne/req.1" "$rigTwinTwo/req.1" 2> /dev/null | sed -n 1p | LC_ALL=C awk '{ print $1 ; }' )"
rigAssert "both runs end normally, and each is a spawned session of its own: not the same session, sandbox or zone"  "$rigOneStatus:$rigRunStatus:$( [ "$rigTwinOne/sandbox" != "$rigTwinTwo/sandbox" ] && printf apart )" 0:0:apart
rigAssert "the first message is two blocks with three markers, the same in both"                  "$( rigMarkers "$rigTwinOne/req.1" ):$( rigMarkers "$rigTwinTwo/req.1" ):$( [ "$rigPfEndOne" = "$rigPfEndTwo" ] && printf same )" 3:3:same
rigAssert "the two requests are the same bytes through the marker that ends the prefetch block"  "$( cmp -s "$rigTmp/twin.head.1" "$rigTmp/twin.head.2" && printf same || printf differ )" same
rigAssert "what is the same is the tools, the common block, the member's own text and the reads: it holds the armed file, once"  "$( LC_ALL=C grep -o -F 'RIG-TEAM-COMMON-LINE' "$rigTmp/twin.head.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F 'RIG-A-BASIC own words' "$rigTmp/twin.head.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F 'RIG-A-ARMED-BODY' "$rigTmp/twin.head.1" | awk 'END { print NR + 0 ; }' )" 1:1:1
rigAssert "the first byte that differs is in the task block, after the marker"                  "$( [ -n "$rigDiffAt" ] && [ "$rigDiffAt" -gt "$rigPfEndOne" ] && printf after )" after
rigAssert "and the task blocks differ"                                                              "$( cmp -s "$rigTmp/twin.task.1" "$rigTmp/twin.task.2" && printf same || printf differ )" differ
rigAssert "the spawn id, the sandbox and the session are nowhere in what is the same"            "$( LC_ALL=C grep -c -E 'rig-spawn-(two|three)|/sandbox|rig-session' "$rigTmp/twin.head.1" ):$( LC_ALL=C grep -c -E 'rig-spawn-(two|three)|/sandbox|rig-session' "$rigTmp/twin.head.2" )" 0:0
rigAssert "they are in the task block: the sandbox's input/ and output/ and the results folder, each run's own"  "$( LC_ALL=C grep -o -F "/sandbox/input" "$rigTmp/twin.task.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F "/sandbox/output" "$rigTmp/twin.task.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F 'sessions/rig-spawn-two/results' "$rigTmp/twin.task.1" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o -F 'sessions/rig-spawn-three/results' "$rigTmp/twin.task.2" | awk 'END { print NR + 0 ; }' )" 1:2:1:1
rigAssert "the sentence of a spawned session, that it never ends on its own, is in the task block and not in the system text"  "$( LC_ALL=C grep -c -F 'you never end on your own' "$rigTmp/twin.head.1" ):$( LC_ALL=C grep -o -F 'you never end on your own' "$rigTmp/twin.task.1" | awk 'END { print NR + 0 ; }' )" 0:1
rigAssert "the root all the runs of the workspace share stays in the system text: among the access roots, and the write roots"  "$( LC_ALL=C grep -o -F "$rigWs" "$rigTmp/twin.head.1" | awk 'END { print NR + 0 ; }' )" 2
rigAssert "the task is the task block's last words, after the run's own roots"                    "$( rigIn "$( cat "$rigTmp/twin.task.1" )" 'RIG-TASK-ONE"}]' ):$( rigIn "$( cat "$rigTmp/twin.task.2" )" 'RIG-TASK-TWO is another task, and a longer one"}]' )" yes:yes

echo "-- 9. the lifetime the cache markers ask for --"
rigTask="RIG-TASK-MARKER"
rigSpawn="rig-spawn-ttl"
rigTtl(){ ## scene name, the lifetime asked (empty: none) -- the request of a spawned run, its root the workspace's
	rigCacheTime="$2" ; rigScene "$1" ttl ; rigRoot="$rigWs" ; rigRecord "" "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
	rigCacheTime=""
}
rigTtl ttl-none "" ; rigTtlNone="$rigDir"
rigTtl ttl-five 5m ; rigTtlFive="$rigDir"
rigTtl ttl-hour 1h ; rigTtlHour="$rigDir"
rigPlain='"cache_control":{"type":"ephemeral"}'
rigHourly='"cache_control":{"type":"ephemeral","ttl":"1h"}'
## Unset: the floor's two markers ask the hour and the moving one stays plain; 5m makes all plain, 1h all hourly.
rigAssert "unset: the floor's two markers ask the hour and the moving one stays plain"  "$( rigMarkers "$rigTtlNone/req.1" ):$( rigCount "$rigTtlNone/req.1" "$rigHourly" ):$( rigCount "$rigTtlNone/req.1" "$rigPlain" ):$( rigCount "$rigTtlNone/req.1" '"ttl"' )" 3:2:1:2
## Where the hour stands in the tools array, the name before it is one of the floor's own tools, never MCP's.
case "$( LC_ALL=C awk '
	{ bodyText = bodyText $0 ; }
	END {
		hourMark = "\"cache_control\":{\"type\":\"ephemeral\",\"ttl\":\"1h\"}"
		toolsFrom = index( bodyText, "\"tools\":[" )
		toolsStop = index( bodyText, "\"tool_choice\"" )
		if ( toolsFrom == 0 || toolsStop == 0 || toolsStop <= toolsFrom ) { print "no-tools" ; exit ; }
		markAt = index( substr( bodyText, toolsFrom, toolsStop - toolsFrom ), hourMark )
		if ( markAt == 0 ) { print "no-hourly-marker" ; exit ; }
		headText = substr( bodyText, toolsFrom, markAt - 1 )
		nameAt = 0 ; scanAt = 1
		while ( ( nextStep = index( substr( headText, scanAt ), "{\"name\":\"" ) ) > 0 ) { nameAt = scanAt + nextStep - 1 ; scanAt = nameAt + 1 ; }
		if ( nameAt == 0 ) { print "no-name" ; exit ; }
		restText = substr( headText, nameAt + 9 )
		print substr( restText, 1, index( restText, "\"" ) - 1 )
	}
' "$rigTtlNone/req.1" )" in
	mcp__*|no-*|'') rigAssert "the floor's own tool carries the hour, never one the workspace's MCP server adds" wrong floor ;;
	*) rigAssert "the floor's own tool carries the hour, never one the workspace's MCP server adds" floor floor ;;
esac
rigAssert "5m is the provider's own and says nothing: no marker of the request carries a ttl"  "$( rigCount "$rigTtlFive/req.1" '"ttl"' ):$( rigMarkers "$rigTtlFive/req.1" )" 0:3
rigAssert "asked for 5m, every marker is plain and no ttl is anywhere in the request"    "$( rigCount "$rigTtlFive/req.1" '"ttl"' ):$( rigCount "$rigTtlFive/req.1" "$rigPlain" ):$( rigMarkers "$rigTtlFive/req.1" )" 0:3:3
rigAssert "1h: all three markers of the run carry the ttl -- the moving one, the end of the floor, the end of the member+prefetch block -- and none is plain"  "$( rigCount "$rigTtlHour/req.1" "$rigHourly" ):$( rigCount "$rigTtlHour/req.1" "$rigPlain" ):$( rigCount "$rigTtlHour/req.1" '"cache_control":{' )" 3:0:3
## The moving marker set back to 5m makes the hour-asked request the unset one through the prefetch marker.
rigMoved(){ ## request file -- the request through its prefetch marker, the body's moving marker normalised to the plain one
	head -c "$( rigPfEnd "$1" )" "$1" | LC_ALL=C sed 's/"stream":true,"cache_control":{"type":"ephemeral","ttl":"1h"}/"stream":true,"cache_control":{"type":"ephemeral"}/'
}
rigAssert "nothing else of the request changes: the hour asked, only the moving marker differs from the unset request"  "$( rigMoved "$rigTtlHour/req.1" | cksum )" "$( rigMoved "$rigTtlNone/req.1" | cksum )"
rigNoRequest="yes" ; rigTtl ttl-bad 2h ; rigNoRequest=""
rigAssert "another lifetime is refused before any request: the harness ends non-zero, sends none, and says what it takes"  "$( [ "$rigRunStatus" != 0 ] && printf refused ):$( cat "$rigTmp/ttl-bad/round" ):$( rigIn "$( cat "$rigTmp/ttl-bad/err" )" 'HARNESS_INPUT_CACHE_TIME is none of 5m, 1h' )" refused:0:yes
rigAssert "and prints no value of it"                                                     "$( LC_ALL=C grep -c -F -e '2h' "$rigTmp/ttl-bad/err" )" 0
rigScene ttl-served ttl ; rigRecord "" ""
rigServedOut="$( printf '%s' '{"skill":"rig-a"}' | ( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_SESSION_ID="$rigSpawn" MDAT_SPAWN_SANDBOX_ROOT="$rigSandbox" MDAT_SPAWN_AGENT=rig-a HARNESS_INPUT_CACHE_TIME=2h bash "$rigHarness" --intern-tool Skill ) 2> /dev/null )"
rigAssert "a served call, a native client's, makes no request and is not asked: it answers whatever the variable holds"  "$( rigIn "$rigServedOut" 'RIG-A-ARMED-BODY' )" yes
rigWire="OpenAiChat"
rigCacheTime="1h" ; rigScene ttl-chat ttl ; rigRoot="$rigWs" ; rigRecord "" "" ; rigChatTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes ; rigCacheTime=""
rigAssert "the chat-completions wire has no markers to say it in: the same request"       "$( rigCount "$rigDir/req.1" 'cache_control' ):$( rigCount "$rigDir/req.1" '"ttl"' )" 0:0
rigWire="AnthropicMessages"
rigSpawn="rig-spawn-one"

echo "-- 10. magic-team.work-duty: extended, so the harness does not preload the routine --"
rigWorkDuty="$MDLT_ORIGIN/myx/myx.distro-agents/skillset/magic-team/magic-team"
rigWdPolicy="$( . "$( LC_ALL=C grep -l '^AgentsToolsRoutineKey()' "$rigHere"/*/*.include )" && AgentsToolsRoutineKey "$rigWorkDuty/magic-team.work-duty.routine.md" cache-prefix )"
rigAssert "the routine declares cache-prefix: extended (AgentsToolsRoutineKey)"  "$rigWdPolicy" extended
rigAssert "and the validator takes the file"                                              "$( MDLT_ORIGIN="$MDLT_ORIGIN" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-doc-validate routine "$rigWorkDuty/magic-team.work-duty.routine.md" > /dev/null 2>&1 ; printf 'rc=%s' "$?" )" rc=0
rigScene wd wd ; rigRecord "$rigWdPolicy" magic-team.work-duty.routine.md
cp "$rigWorkDuty/magic-team.work-duty.routine.md" "$rigWorkDuty/magic-team.standalone.routine.md" "$rigSkills/magic-team/"
rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "a run of it carries the armed file and NOT the routine: the dispatch carries the routine instead"  "$( rigCount "$rigDir/req.1" '**work-the-input**' ):$( rigCount "$rigDir/req.1" '### session-start' ):$( rigIn "$( rigReq 1 )" 'RIG-A-ARMED-BODY' )" 0:0:yes
rigAssert "three markers a request, no team+ block, and no member+ block: the rig member has no reference file"                        "$( rigMarkers "$rigDir/req.1" ):$( rigCount "$rigDir/req.1" '## Team+' ):$( rigCount "$rigDir/req.1" '## Member+' )" 3:0:0
rigScene wd-none wd ; rigRecord "" magic-team.work-duty.routine.md ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "control: a record with no policy carries no routine either, the armed file alone"  "$( rigCount "$rigDir/req.1" '**work-the-input**' ):$( rigIn "$( rigReq 1 )" 'RIG-A-ARMED-BODY' )" 0:yes
rigScene wd-inherit wd
printf -- '---\nspawn-id: %s\nparent-spawn-id: none\ncache-prefix: routine\nprefix-routine: magic-team.work-duty.routine.md\nstatus: spawn-started\n---\n\n# Spawn session: %s\n' "$rigSpawn" "$rigSpawn" > "$rigSandbox/$rigSpawn.spawn.md"
rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "a routine-policy subtask names the routine as prefix-routine, and the harness preloads its mixed text"  "$( rigCount "$rigDir/req.1" '**work-the-input**' ):$( rigCount "$rigDir/req.1" '### session-start' ):$( rigIn "$( rigReq 1 )" 'RIG-A-ARMED-BODY' )" 1:1:yes

echo "-- 11. a work-duty dispatch keeps its run notes last, after its variables --"
rigTask=$'## Work-duty dispatch -- rig\n\nRIG-WD-BODY\n\n## This run -- its own variables\n\nRIG-WD-VARS\n\nRIG-TASK-MARKER'
rigSpawn="rig-spawn-one"
rigScene wdnotes wd ; rigRecord armed "" ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun rig-a yes
rigAssert "the run notes follow the dispatch, after its variables"  "$( [ "$( rigOffset "$rigDir/req.1" '## This session -- what is yours for this run alone' )" -gt "$( rigOffset "$rigDir/req.1" 'RIG-WD-VARS' )" ] && printf after )" after
rigAssert "and the dispatch's head is still ahead of them"  "$( [ "$( rigOffset "$rigDir/req.1" 'RIG-WD-BODY' )" -lt "$( rigOffset "$rigDir/req.1" '## This session -- what is yours for this run alone' )" ] && printf before )" before
rigTask="RIG-TASK-MARKER"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PROMPT PREFETCH CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PROMPT_PREFETCH: OK (%d assertions, offline)\n' "$rigPassCount"
