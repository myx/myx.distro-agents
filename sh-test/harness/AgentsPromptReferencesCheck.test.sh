#!/usr/bin/env bash
## Behavioural check on the `references:` key of a routine's frontmatter, as the prefetch loads it into the first message of a run
## (AgentsHarnessPrefetchReferenceReads), run through the real harness against a fake `curl` replaying canned streams, which records
## each request body. It is the rig of AgentsPromptPrefetchCheck, with the routine's key as the one thing that varies. A routine
## names the files its executor needs, one `<member>/<file>` line a key, and a run of that routine carries their text in the block
## of the first message that holds its reads, and nowhere else. Held:
##   1. one reference named: the first request holds that file's text once, under the heading and the read line of the session layer,
##      after the member's armed file and after the routine's own text
##   2. two named: both are there once, in the order they are named -- that order and the order of the file names differ, and a
##      reversed list reverses them
##   3. control: the same routine with no `references:` line carries neither text, and is armed and carries its routine as before
##   4. a file named that does not exist, and a line that is not `<member>/<file>`: the run ends normally, says so on stderr once, and
##      the first message holds the files that are there and no word of the one that is not
##   5. the system text and the tools are byte for byte the same with and without the key, and so are the member layer and the task
##      block: the key adds to the block of reads alone
##   6. the kinds of run: a work-duty (`cache-prefix: extended`, its routine carried by its dispatch), a subtask that inherits the
##      prefix of its parent's routine, a record with no `cache-prefix`, and the chat-completions wire load the key
##   7. a run that gets a routine's steps without the prefetch still learns the files the routine names: `--get-routine-text` and
##      `--routine-run-inline` each end their text with one block that lists the valid lines, in the order named, once each, resolved
##      as the loader resolves them (the routine's own lines, else its kind routine's), a bad line left out with the loader's stderr
##      warning; a routine with no valid line prints exactly the text the operation's own functions print, byte for byte; and the
##      request of a prefetched run, and one started with MDAT_HARNESS_PREFETCH=off, never holds the block
##   8. the routine validator takes a routine that names two files
## Offline by construction: no socket, no credential.
set -u
## The runner gives every test a team rig as the default workspace mode (AgentsRunTests.sh); a run by hand takes the same default, so the result is the same either way.
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigScripts="${rigHere%/sh-lib}/sh-scripts"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -f "$rigScripts/DistroAgentsSession.fn.sh" ] || rigRefuse "the session command is not at the origin this workspace resolves: $rigScripts/DistroAgentsSession.fn.sh"
[ -f "$rigScripts/DistroAgentsTesting.fn.sh" ] || rigRefuse "the testing command is not at the origin this workspace resolves: $rigScripts/DistroAgentsTesting.fn.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPromptReferencesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home"
cp "$rigTest/check-fixtures/harness-mcp-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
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
rigOffset(){ ## file, literal text -- the byte offset of its first occurrence, 0-based; empty where it is absent
	LC_ALL=C grep -b -o -F -- "$2" "$1" 2>/dev/null | sed -n 1p | LC_ALL=C cut -d: -f1
}
rigBefore(){ ## file, first text, second text -- before where both are in the file and the first stands ahead of the second
	local beforeFirst beforeSecond
	beforeFirst="$( rigOffset "$1" "$2" )" ; beforeSecond="$( rigOffset "$1" "$3" )"
	if [ -n "$beforeFirst" ] && [ -n "$beforeSecond" ] && [ "$beforeFirst" -lt "$beforeSecond" ] ; then printf 'before' ; else printf 'not:%s:%s' "$beforeFirst" "$beforeSecond" ; fi
}
rigPfEnd(){ ## request file -- the byte at which the marker that ends the prefetch block ends
	LC_ALL=C awk 'BEGIN { RS = "\001" ; mark = "\"cache_control\":{\"type\":\"ephemeral\"" ; } { m = index( $0, "\"messages\":[" ) ; k = index( substr( $0, m ), mark ) ; print m + k - 1 + length( mark ) - 1 ; }' "$1"
}
rigBeforeMessages(){ ## request file -- everything ahead of the messages: the system text, the tools, the settings of the request
	LC_ALL=C awk 'BEGIN { RS = "\001" ; } { at = index( $0, "\"messages\":[" ) ; if ( at == 0 ) print "no-messages" ; else printf "%s", substr( $0, 1, at - 1 ) ; }' "$1"
}
rigFirstUserBlock(){ ## request file -- the escaped text of the first user content block
	LC_ALL=C sed -e 's/.*"role":"user","content":\[{"type":"text","text":"//' -e 's/","cache_control".*//' "$1"
}
rigMemberLayer(){ ## request file -- the member layer at the start of the first user block, before the prefetch block; rig path neutralised
	rigFirstUserBlock "$1" | LC_ALL=C awk '{ at = index( $0, "\\n\\n## Your role" ) ; if ( at > 0 ) $0 = substr( $0, 1, at - 1 ) ; print ; }' | LC_ALL=C sed -e "s#$rigTmp#<rig>#g"
}

## The skillset of the rig: the team's files, a kind routine for each kind a routine here takes, the routine of this check, two reference
## files, and a member with an armed file. The reference files are named by the file name in the text of each, apart from every other
## text of the rig, so a text found in a request is the file's.
rigRefAlpha="RIG-REF-ALPHA text of the alpha file"
rigRefZulu="RIG-REF-ZULU text of the zulu file"
rigKindRoutine(){ ## path, kind, one references line (may be empty)
	local kindRefs=""
	[ -z "${3:-}" ] || kindRefs="references: $3"$'\n'
	printf -- '---\ntype: routine\nexecutors: rig-a\nmaintainers: magic-coordinator\nrequires-session-kind: coworking\n%s---\n# magic-team.%s.routine — the actual procedure\n\n# Summary\n\nA rig kind routine.\n\n# Opening steps\n\n1. **rig-kind-open**: open.\n\n# Steps\n\n1. **rig-kind-work**: work.\n\n# Closure steps\n\n1. **rig-kind-close**: close.\n\n# Routine'\''s local procedures\n\nNone.\n\n# Routine'\''s local rules\n\nNone.\n\n# Routine-specific tooling\n\nNone.\n\n# Maintainer Notes\n\nNone.\n' "$kindRefs" "$2" > "$1"
}
rigRoutineFile(){ ## skillset directory, the references, one a line (may be empty)
	local fileLine
	{
		printf -- '---\ntype: routine\nexecutors: rig-a\nmaintainers: human-owner\nrequires-session-kind: coworking\ncache-prefix: routine\n'
		while IFS= read -r fileLine ; do
			[ -z "$fileLine" ] || printf 'references: %s\n' "$fileLine"
		done <<< "$2"
		printf -- '---\n# magic-team.rigroutine.routine — the actual procedure\n\n# Summary\n\nA rig routine.\n\n# Opening steps\n\n1. **rig-own-open**: open.\n\n# Steps\n\n1. **rig-own-work**: work.\n\n# Closure steps\n\n1. **rig-own-close**: close.\n\n'
		printf "# Routine's local procedures\n\nNone.\n\n# Routine's local rules\n\nNone.\n\n# Routine-specific tooling\n\nNone.\n\n# Maintainer Notes\n\nNone.\n"
	} > "$1/magic-team/magic-team.rigroutine.routine.md"
}
rigMakeSkills(){ ## skillset directory
	mkdir -p "$1/magic-team/reference" "$1/rig-a"
	printf 'RIG-TEAM-COMMON-LINE one two\n' > "$1/magic-team/magic-team.basic.md"
	printf -- '---\nmaintainers: rig\n---\nRIG-TEAM-ARMED\n' > "$1/magic-team/magic-team.armed.md"
	printf -- '---\nname: magic-team\n---\nteam skill\n' > "$1/magic-team/SKILL.md"
	rigKindRoutine "$1/magic-team/magic-team.coworking.routine.md" coworking
	rigKindRoutine "$1/magic-team/magic-team.inline.routine.md" inline
	rigRoutineFile "$1" ""
	printf -- '---\nstatus: rig-alpha\n---\n# Alpha\n\n%s\n' "$rigRefAlpha" > "$1/magic-team/reference/rig-alpha.md"
	printf -- '---\nmaintainers: rig\n---\n# Zulu\n\n%s\n' "$rigRefZulu" > "$1/magic-team/reference/rig-zulu.md"
	printf -- '---\nmaintainers: rig\n---\nRIG-A-BASIC own words\n' > "$1/rig-a/rig-a.basic.md"
	printf -- '---\nstatus: rig\n---\nRIG-A-ARMED-BODY\n' > "$1/rig-a/rig-a.armed.md"
	printf -- '---\nname: rig-a\n---\nmember skill\n' > "$1/rig-a/SKILL.md"
}
rigRefAlphaLine="magic-team/reference/rig-alpha.md"
rigRefZuluLine="magic-team/reference/rig-zulu.md"
rigReadHeading="## This session -- what its task tells you to read"

rigSpawn="rig-spawn-one"
rigDir="" rigWs="" rigSandbox="" rigSkills=""
rigScene(){ ## scene name, the references of the routine, one a line (may be empty)
	rigDir="$rigTmp/$1" ; rigWs="$rigTmp/ws" ; rigSandbox="$rigDir/sandbox" ; rigSkills="$rigTmp/skills"
	mkdir -p "$rigDir" "$rigWs/.local/.agents" "$rigSandbox/input" "$rigSandbox/output"
	printf '0' > "$rigDir/round"
	[ -d "$rigSkills" ] || rigMakeSkills "$rigSkills"
	rigRoutineFile "$rigSkills" "$2"
}
rigRecord(){ ## cache-prefix, routine -- the spawn record in the root of the sandbox, as the spawner writes it
	{
		printf -- '---\nspawn-id: %s\nparent-spawn-id: none\n' "$rigSpawn"
		[ -z "$1" ] || printf 'cache-prefix: %s\n' "$1"
		[ -z "$2" ] || printf 'routine: %s\n' "$2"
		printf 'status: spawn-started\n---\n\n# Spawn session: %s\n' "$rigSpawn"
	} > "$rigSandbox/$rigSpawn.spawn.md"
}
rigRecordInherited(){ ## cache-prefix, prefix-routine -- a subtask record: the parent's prefix and the routine the prefix mixes, and no routine of its own
	{
		printf -- '---\nspawn-id: %s\nparent-spawn-id: none\n' "$rigSpawn"
		[ -z "$1" ] || printf 'cache-prefix: %s\n' "$1"
		[ -z "$2" ] || printf 'prefix-routine: %s\n' "$2"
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
rigChatTextStream(){ ## canned-stream file, content
	printf 'data: {"choices":[{"index":0,"delta":{"content":"%s"},"finish_reason":"stop"}],"usage":{"prompt_tokens":1,"completion_tokens":1,"total_tokens":20}}\ndata: [DONE]\n' "$2" > "$1"
}
rigWire="AnthropicMessages"
rigPrefetch="on"
rigTask="RIG-TASK-MARKER"
rigRun(){ ## -- a spawned member's harness, the scene's streams in place
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_SESSION_ID="$rigSpawn" MDAT_SPAWN_SANDBOX_ROOT="$rigSandbox" MDAT_HARNESS_PREFETCH="$rigPrefetch" RIG_SCENARIO="$rigDir" \
		HARNESS_PROVIDER_NAME="first-message rig" HARNESS_SELF_NAME="AgentsPromptReferencesCheck.test.sh" HARNESS_WIRE="$rigWire" HARNESS_CREDENTIAL_NAMES="none" \
		HARNESS_ENDPOINT="https://harness-prompt-references.invalid/v1/messages" HARNESS_HOST="harness-prompt-references.invalid" HARNESS_EXTRA_HEADERS="anthropic-version: 2023-06-01" \
		HARNESS_MODEL_LIGHT="rig-light" HARNESS_MODEL_MAIN="rig-main" HARNESS_TOKEN_LIGHT="rig-not-a-credential" HARNESS_TOKEN_MAIN="rig-not-a-credential" \
		HARNESS_OUTPUT_TOKENS_LIGHT="4101" HARNESS_OUTPUT_TOKENS_MAIN="4202" MDAT_HARNESS_CONTEXT_TOKENS=0 MDAT_HARNESS_MAX_RESTARTS=1 \
		bash "$rigHarness" --agent rig-a --access-root "$rigWs" --access-write-root "$rigSkills" "$rigTask" ) > "$rigDir/out" 2> "$rigDir/err"
	rigRunStatus=$?
	[ "$( cat "$rigDir/round" )" != 0 ] || rigRefuse "the harness issued no request at all -- its stderr: $( head -5 "$rigDir/err" )"
}
rigSessionTool(){ ## output file, words of the session command -- run in the scene's workspace against the scene's skillset; stdout in the file, stderr in <file>.err
	local toolOut="$1" ; shift
	( cd "$rigWs" && env -i HOME="$rigTmp/home" USER=rigacct PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" bash "$rigScripts/DistroAgentsSession.fn.sh" "$@" ) > "$toolOut" 2> "$toolOut.err" < /dev/null
}
## What the operation's own functions print for the routine of this check, with nothing added: the file the operation compares itself with.
rigPlainOut(){ ## output file, operation (get-routine-text or routine-run-inline)
	( cd "$rigWs" && env -i HOME="$rigTmp/home" USER=rigacct PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnRoutine.include" || exit 1
		plainFile="$( AgentsToolsSpawnRoutineResolve magic-team.rigroutine.routine.md )" || exit 1
		if [ "$1" = get-routine-text ] ; then
			AgentsToolsSpawnRoutineMixText "$plainFile"
		else
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/routine/AgentsTools.RoutineRunInline.include" || exit 1
			printf "RUN-INLINE: %s\n\n" "${plainFile##*/}"
			AgentsToolsRoutineInlineText "$plainFile"
		fi
	' rig "$2" ) > "$1" 2> /dev/null < /dev/null
}
## The block an operation ends with, as the requirement words it: the heading, the lead, one list line a file of the magic-team folder.
rigBlockHead="## Read before the first step"
rigBlockLead='This routine names the files below. A file this run already carries is skipped. Each other file is read whole with `Skill`, before the first step.'
rigBlockWant(){ ## the files, as written after the folder name
	local wantFile
	printf '%s\n\n%s\n\n' "$rigBlockHead" "$rigBlockLead"
	for wantFile in "$@" ; do printf -- '- `Skill` name `magic-team`, file `%s`\n' "$wantFile" ; done
}
rigBlockGot(){ ## output file -- from the heading to the end of the file
	LC_ALL=C awk -v head="$rigBlockHead" '$0 == head { on = 1 ; } on' "$1"
}
rigBlankBefore(){ ## output file -- one-blank where the line ahead of the heading is empty and the one before it is not
	LC_ALL=C awk -v head="$rigBlockHead" '$0 == head { print ( ahead == "" && before != "" && NR > 2 ) ? "one-blank" : "not-one-blank:" NR ; found = 1 ; exit ; } { before = ahead ; ahead = $0 ; } END { if ( ! found ) print "no-heading" ; }' "$1"
}
## A run of one scene whose request is read next: the routine of this check, under the policy named.
rigRunRoutine(){ ## scene name, the references (may be empty), cache-prefix (routine by default)
	rigScene "$1" "$2" ; rigRecord "${3-routine}" magic-team.rigroutine.routine.md ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun
}

echo "-- 1. one reference named: its text is in the first request, once, in the block of the reads --"
rigRunRoutine one "$rigRefAlphaLine"
rigAssert "the run ends normally"                                                         "$rigRunStatus" 0
rigAssert "the file's text is in the first request, once"                                  "$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' )" 1
rigAssert "the other file's text is not"                                                   "$( rigCount "$rigDir/req.1" 'RIG-REF-ZULU' )" 0
rigAssert "it stands under the session layer's reads heading, once, with the read line that names the member and the file"  "$( rigCount "$rigDir/req.1" "$rigReadHeading" ):$( rigCount "$rigDir/req.1" '{name: magic-team, file: reference/rig-alpha.md}, read for you before your task:' ):$( rigBefore "$rigDir/req.1" "$rigReadHeading" '{name: magic-team, file: reference/rig-alpha.md}' )" 1:1:before
rigAssert "after the member's armed file and after the routine's own text, in that order"  "$( rigBefore "$rigDir/req.1" 'RIG-A-ARMED-BODY' 'rig-own-work' ):$( rigBefore "$rigDir/req.1" 'rig-own-work' 'RIG-REF-ALPHA' )" before:before
rigAssert "and before the task block"                                                      "$( rigBefore "$rigDir/req.1" 'RIG-REF-ALPHA' 'RIG-TASK-MARKER' )" before
rigAssert "the block the operations end their text with is not in the request: the prefetch carries the files themselves"  "$( rigCount "$rigDir/req.1" "$rigBlockHead" ):$( rigCount "$rigDir/req.1" 'name `magic-team`, file `reference/rig-alpha.md`' )" 0:0
rigAssert "the file comes as the Skill tool serves it, front matter and all"               "$( rigIn "$( cat "$rigDir/req.1" )" 'status: rig-alpha' )" yes

echo "-- 2. two named: both are there, in the order named --"
rigRunRoutine two "$rigRefZuluLine"$'\n'"$rigRefAlphaLine"
rigAssert "both texts are in the first request, once each"                                 "$( rigCount "$rigDir/req.1" 'RIG-REF-ZULU' ):$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' )" 1:1
rigAssert "the order is the order named, which is not the order of the file names"         "$( rigBefore "$rigDir/req.1" 'RIG-REF-ZULU' 'RIG-REF-ALPHA' )" before
rigAssert "and both are under the one reads heading"                                       "$( rigCount "$rigDir/req.1" "$rigReadHeading" )" 1
rigRunRoutine two-reversed "$rigRefAlphaLine"$'\n'"$rigRefZuluLine"
rigAssert "the reversed list reverses them: the order follows the naming"                  "$( rigBefore "$rigDir/req.1" 'RIG-REF-ALPHA' 'RIG-REF-ZULU' ):$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' ):$( rigCount "$rigDir/req.1" 'RIG-REF-ZULU' )" before:1:1
rigRunRoutine two-repeated "$rigRefAlphaLine"$'\n'"$rigRefAlphaLine"
rigAssert "a file named twice is read once"                                                "$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' )" 1

echo "-- 3. the control: the same routine, no references: line --"
rigRunRoutine none ""
rigAssert "neither text is in the request"                                                 "$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' ):$( rigCount "$rigDir/req.1" 'RIG-REF-ZULU' ):$( rigCount "$rigDir/req.1" "$rigReadHeading" )" 0:0:0
rigAssert "the run is the same run otherwise: its armed file and its routine are there"    "$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigCount "$rigDir/req.1" 'rig-own-work' ):$rigRunStatus" 1:1:0
rigNoneReq="$rigTmp/none.req.1" ; cp "$rigDir/req.1" "$rigNoneReq"

echo "-- 4. a file that is not there, a line that is not <member>/<file>: said on stderr, the others still read --"
rigRunRoutine missing "$rigRefAlphaLine"$'\n'"magic-team/reference/rig-gone.md"
rigAssert "the run ends normally"                                                          "$rigRunStatus" 0
rigAssert "the file that is there is read, once"                                           "$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' )" 1
rigAssert "stderr says there is no such file, once, naming the line and that it is not prefetched"  "$( rigCount "$rigDir/err" 'the routine references `magic-team/reference/rig-gone.md`, and there is no such file in ' ):$( rigCount "$rigDir/err" 'it is not prefetched' )" 1:1
rigAssert "the request has no word of the file that is not there"                          "$( rigCount "$rigDir/req.1" 'rig-gone' )" 0
rigRunRoutine missing-only "magic-team/reference/rig-gone.md"
rigAssert "a routine naming only a file that is not there: the run ends normally, armed and with its routine, and no read heading" "$rigRunStatus:$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigCount "$rigDir/req.1" 'rig-own-work' ):$( rigCount "$rigDir/req.1" "$rigReadHeading" ):$( rigCount "$rigDir/err" 'there is no such file in ' )" 0:1:1:0:1
rigRunRoutine malformed "rig-alpha.md"$'\n'"$rigRefZuluLine"
rigAssert "a line that is no <member>/<file> is said on stderr once and left out; the next line is read"  "$( rigCount "$rigDir/err" 'the routine references `rig-alpha.md`, which is not <member>/<file>: it is not prefetched' ):$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' ):$( rigCount "$rigDir/req.1" 'RIG-REF-ZULU' )" 1:0:1
rigRunRoutine escaping "magic-team/../magic-team/reference/rig-alpha.md"
rigAssert "a line that climbs out of the folder is refused the same way, and its file is not read"  "$( rigCount "$rigDir/err" 'which is not <member>/<file>: it is not prefetched' ):$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' )" 1:0

echo "-- 5. the key adds to the block of the reads alone --"
rigRunRoutine with-key "$rigRefZuluLine"$'\n'"$rigRefAlphaLine"
rigWithReq="$rigTmp/with.req.1" ; cp "$rigDir/req.1" "$rigWithReq"
rigNoneEnd="$( rigPfEnd "$rigNoneReq" )" ; rigWithEnd="$( rigPfEnd "$rigWithReq" )"
rigAssert "control: the reads block of the request with the key is longer by at least the two texts"  "$( [ "$(( rigWithEnd - rigNoneEnd ))" -ge "$(( ${#rigRefAlpha} + ${#rigRefZulu} ))" ] && printf grew || printf not-grew )" grew
rigAssert "the system text, the tools and the settings of the request are byte for byte the same"  "$( [ "$( rigBeforeMessages "$rigNoneReq" | LC_ALL=C cksum )" = "$( rigBeforeMessages "$rigWithReq" | LC_ALL=C cksum )" ] && [ "$(( $( rigBeforeMessages "$rigWithReq" | wc -c ) ))" -gt 1000 ] && printf same || printf differ )" same
rigAssert "none of the reference text is in them"                                          "$( rigBeforeMessages "$rigWithReq" | LC_ALL=C grep -c -F -e 'RIG-REF-' || : )" 0
rigAssert "the member layer is the same"                                                   "$( [ -n "$( rigMemberLayer "$rigNoneReq" )" ] && [ "$( rigMemberLayer "$rigNoneReq" )" = "$( rigMemberLayer "$rigWithReq" )" ] && printf same || printf differ )" same
rigAssert "the task block, from the marker that ends the reads, is the same bytes, each scene's own folder neutralised"  "$( [ "$( tail -c +"$(( rigNoneEnd + 1 ))" "$rigNoneReq" | LC_ALL=C sed -e "s#$rigTmp/none#<scene>#g" | LC_ALL=C cksum )" = "$( tail -c +"$(( rigWithEnd + 1 ))" "$rigWithReq" | LC_ALL=C sed -e "s#$rigTmp/with-key#<scene>#g" | LC_ALL=C cksum )" ] && printf same || printf differ )" same
rigAssert "the extra bytes are ahead of that marker: the reads block differs, the marker's count is the same"  "$( [ "$rigWithEnd" -gt "$rigNoneEnd" ] && printf grew || printf not-grew ):$( LC_ALL=C grep -o '"cache_control":{"type":"ephemeral"' "$rigNoneReq" | awk 'END { print NR + 0 ; }' ):$( LC_ALL=C grep -o '"cache_control":{"type":"ephemeral"' "$rigWithReq" | awk 'END { print NR + 0 ; }' )" grew:3:3

echo "-- 6. the kinds of run that load the key --"
## A work-duty: the routine of the team's own file, its policy `extended`, its routine carried by the dispatch. The key is put into the rig's copy
## of the file as its first frontmatter line.
rigWorkDuty="$MDLT_ORIGIN/myx/myx.distro-agents/skillset/magic-team/magic-team"
rigScene workduty ""
LC_ALL=C awk -v ref="references: $rigRefAlphaLine" 'NR == 1 { print ; print ref ; next ; } { print ; }' "$rigWorkDuty/magic-team.work-duty.routine.md" > "$rigSkills/magic-team/magic-team.work-duty.routine.md" || rigRefuse "the work-duty routine could not be copied into the rig"
cp "$rigWorkDuty/magic-team.standalone.routine.md" "$rigSkills/magic-team/" || rigRefuse "the standalone routine could not be copied into the rig"
rigWdPolicy="$( . "$rigHere/routine/AgentsTools.RoutineRequirements.include" ; AgentsToolsRoutineKey "$rigSkills/magic-team/magic-team.work-duty.routine.md" cache-prefix )"
rigAssert "the work-duty routine of the team declares cache-prefix: extended, and the rig's copy names the reference"  "$rigWdPolicy:$( rigCount "$rigSkills/magic-team/magic-team.work-duty.routine.md" "references: $rigRefAlphaLine" )" extended:1
rigRecord "$rigWdPolicy" magic-team.work-duty.routine.md ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun
rigAssert "a work-duty run carries the reference text once, beside the armed file, and not its routine, which the dispatch carries"  "$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' ):$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' ):$( rigCount "$rigDir/req.1" '**work-the-input**' ):$rigRunStatus" 1:1:0:0
rigScene inherited "$rigRefAlphaLine" ; rigRecordInherited routine magic-team.rigroutine.routine.md ; rigTextStream "$rigDir/res.1" RIG-DONE ; rigRun
rigAssert "a subtask that inherits its parent's prefix names the routine as prefix-routine, and gets the reference once"  "$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' ):$( rigCount "$rigDir/req.1" 'rig-own-work' ):$rigRunStatus" 1:1:0
rigRunRoutine armed "$rigRefAlphaLine" armed
rigAssert "cache-prefix: armed: the reference arrives, and the routine's own text does not"  "$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' ):$( rigCount "$rigDir/req.1" 'rig-own-work' )" 1:0
rigRunRoutine no-policy "$rigRefAlphaLine" ""
rigAssert "a record that names a routine and no cache-prefix: the reference arrives"       "$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' ):$( rigCount "$rigDir/req.1" 'RIG-A-ARMED-BODY' )" 1:1
rigWire="OpenAiChat"
rigScene chat "$rigRefZuluLine"$'\n'"$rigRefAlphaLine" ; rigRecord routine magic-team.rigroutine.routine.md ; rigChatTextStream "$rigDir/res.1" RIG-DONE ; rigRun
rigAssert "the chat-completions wire: both texts are in the one user string, once each, in the order named, ahead of the task"  "$( rigCount "$rigDir/req.1" 'RIG-REF-ZULU' ):$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' ):$( rigBefore "$rigDir/req.1" 'RIG-REF-ZULU' 'RIG-REF-ALPHA' ):$( rigBefore "$rigDir/req.1" 'RIG-REF-ALPHA' 'RIG-TASK-MARKER' )" 1:1:before:before
rigWire="AnthropicMessages"

echo "-- 7. a run that gets a routine's steps without the prefetch learns the files the routine names --"
rigPrefetch="off" ; rigRunRoutine off "$rigRefAlphaLine" ; rigPrefetch="on"
rigAssert "MDAT_HARNESS_PREFETCH=off: the run ends normally, and its first request holds neither the reference text nor the block"  "$rigRunStatus:$( rigCount "$rigDir/req.1" 'RIG-REF-ALPHA' ):$( rigCount "$rigDir/req.1" "$rigBlockHead" )" 0:0:0
for rigOp in get-routine-text routine-run-inline ; do
	rigScene "block-$rigOp" "$rigRefZuluLine"$'\n'"$rigRefAlphaLine"
	rigSessionTool "$rigDir/op.out" "--$rigOp" magic-team.rigroutine.routine.md ; rigPlainOut "$rigDir/plain.out" "$rigOp"
	rigAssert "$rigOp: control: the text carries the routine's own steps, and the plain text is there to compare with"  "$( rigIn "$( cat "$rigDir/op.out" )" 'rig-own-work' ):$( [ -s "$rigDir/plain.out" ] && printf plain || printf no-plain )" yes:plain
	rigAssert "$rigOp: the text ahead of the block is the plain text, byte for byte"          "$( [ "$( head -c "$( wc -c < "$rigDir/plain.out" )" "$rigDir/op.out" | LC_ALL=C cksum )" = "$( LC_ALL=C cksum < "$rigDir/plain.out" )" ] && printf same || printf differ )" same
	rigAssert "$rigOp: one block, with one blank line ahead of it"                            "$( rigCount "$rigDir/op.out" "$rigBlockHead" ):$( rigBlankBefore "$rigDir/op.out" )" 1:one-blank
	rigAssert "$rigOp: the block ends the text, and lists both files, in the order named, with the Skill tool's own parameters name and file"  "$( rigBlockGot "$rigDir/op.out" )" "$( rigBlockWant reference/rig-zulu.md reference/rig-alpha.md )"
	rigScene "plain-$rigOp" ""
	rigSessionTool "$rigDir/op.out" "--$rigOp" magic-team.rigroutine.routine.md ; rigPlainOut "$rigDir/plain.out" "$rigOp"
	rigAssert "$rigOp: control: a routine that names no file prints the plain text byte for byte, and no block"  "$( cmp -s "$rigDir/op.out" "$rigDir/plain.out" && printf same || printf differ ):$( rigCount "$rigDir/op.out" "$rigBlockHead" ):$( [ -s "$rigDir/op.out" ] && printf text || printf empty )" same:0:text
	rigScene "dup-$rigOp" "$rigRefAlphaLine"$'\n'"$rigRefAlphaLine"
	rigSessionTool "$rigDir/op.out" "--$rigOp" magic-team.rigroutine.routine.md
	rigAssert "$rigOp: a file named twice is listed once"                                      "$( rigBlockGot "$rigDir/op.out" )" "$( rigBlockWant reference/rig-alpha.md )"
	rigScene "bad-$rigOp" "magic-team/reference/rig-gone.md"$'\n'"rig-alpha.md"$'\n'"$rigRefZuluLine"
	rigSessionTool "$rigDir/op.out" "--$rigOp" magic-team.rigroutine.routine.md
	rigAssert "$rigOp: a missing file and a line that is no <member>/<file> are left out of the block, the file after them is listed"  "$( rigBlockGot "$rigDir/op.out" )" "$( rigBlockWant reference/rig-zulu.md )"
	rigAssert "$rigOp: the loader's two warnings are on stderr, once each, and stdout carries neither"  "$( rigCount "$rigDir/op.out.err" 'there is no such file in ' ):$( rigCount "$rigDir/op.out.err" 'which is not <member>/<file>: it is not prefetched' ):$( rigCount "$rigDir/op.out" 'it is not prefetched' )" 1:1:0
	rigScene "gone-$rigOp" "magic-team/reference/rig-gone.md"
	rigSessionTool "$rigDir/op.out" "--$rigOp" magic-team.rigroutine.routine.md ; rigPlainOut "$rigDir/plain.out" "$rigOp"
	rigAssert "$rigOp: a routine whose only line is a file that is not there: no block, the plain text byte for byte, the warning once"  "$( cmp -s "$rigDir/op.out" "$rigDir/plain.out" && printf same || printf differ ):$( rigCount "$rigDir/op.out" "$rigBlockHead" ):$( rigCount "$rigDir/op.out.err" 'there is no such file in ' )" same:0:1
	rigKindRoutine "$rigSkills/magic-team/magic-team.coworking.routine.md" coworking "$rigRefAlphaLine"
	rigScene "kind-$rigOp" ""
	rigSessionTool "$rigDir/op.out" "--$rigOp" magic-team.rigroutine.routine.md
	rigAssert "$rigOp: a routine with no line of its own is given its kind routine's"          "$( rigBlockGot "$rigDir/op.out" )" "$( rigBlockWant reference/rig-alpha.md )"
	rigScene "own-$rigOp" "$rigRefZuluLine"
	rigSessionTool "$rigDir/op.out" "--$rigOp" magic-team.rigroutine.routine.md
	rigAssert "$rigOp: a routine's own lines win over its kind routine's, which are not added"  "$( rigBlockGot "$rigDir/op.out" )" "$( rigBlockWant reference/rig-zulu.md )"
	rigKindRoutine "$rigSkills/magic-team/magic-team.coworking.routine.md" coworking
done

echo "-- 8. the routine validator takes a routine that names two files --"
rigScene valid "$rigRefZuluLine"$'\n'"$rigRefAlphaLine"
rigValidated="$( cd "$rigWs" && env -i HOME="$rigTmp/home" USER=rigacct PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$rigSkills" bash "$rigScripts/DistroAgentsTesting.fn.sh" --skillset-validate-routine "$rigSkills/magic-team/magic-team.rigroutine.routine.md" 2>&1 < /dev/null ; printf 'rc=%s' "$?" )"
rigAssert "two references lines, each a file there is: accepted"                           "$( [ "${rigValidated##*rc=}" = 0 ] && printf accepted || printf '%s' "$rigValidated" | LC_ALL=C tr '\n' '|' | LC_ALL=C cut -c1-600 )" accepted
rigScene invalid "magic-team/reference/rig-gone.md"
rigValidated="$( cd "$rigWs" && env -i HOME="$rigTmp/home" USER=rigacct PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$rigSkills" bash "$rigScripts/DistroAgentsTesting.fn.sh" --skillset-validate-routine "$rigSkills/magic-team/magic-team.rigroutine.routine.md" 2>&1 < /dev/null ; printf 'rc=%s' "$?" )"
rigAssert "control: a line naming a file that is not there is refused, naming the key"      "$( [ "${rigValidated##*rc=}" != 0 ] && printf refused || printf accepted ):$( rigIn "$rigValidated" 'references: magic-team/reference/rig-gone.md is not a file there is' )" refused:yes

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PROMPT REFERENCES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PROMPT_REFERENCES: OK (%d assertions, offline)\n' "$rigPassCount"
