#!/usr/bin/env bash
## Behavioural check that a run whose context was cut cannot write, apply, accept or dispatch code until it holds its rules again. A cut is recorded by
## the tooling (the compaction hook of a native client; a restart or a rewind of a harness run), the Skill reader records which rule files
## were served since, and the acts below are refused until every one was: the member's armed file, the team's, and the rule files of the run's own set (the references of its routine, else code-craft.md, shell.md and code-review.md).
## Held: 1. a fresh session is not gated, and after a compaction its Edit of code is refused, naming the files and the one call; 2. after the files are served it passes; 3. a markdown edit
## and a read are not refused; 4. a part of a file serves nothing, the rest from its offset does; 5. a whole skill read serves both armed files; 6. an apply,
## an accept of a review and a duty dispatch that names code are refused, and pass once served; 7. a second cut re-arms the gate; 8. the first message after a
## cut (the hook's stdout) says the rules are gone and what is refused; 9. a session with no record is not gated, by an act that records none; 10. a rewind to a checkpoint puts back the served set kept with it, and a rewind is a cut that carries reason rewind and a higher count; 11. a run's own set is the team's armed file, its own and the `references:` of its routine, recorded at the cut in rules.wanted: a refusal names those and no fixed-list file the routine does not name, serving them lifts it, a rewind keeps the set, and a record with no rules.wanted asks for the fixed list.
## Offline: MMDAPP, HOME and the skillset are this rig's own, and no call reaches an endpoint.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
export MDLT_ORIGIN="${MDLT_ORIGIN:-$MMDAPP/.local}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigHook="$rigHere/client-hooks/floor-after-compact.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] && [ -x "$rigHook" ] || rigRefuse "the harness or the hook is missing from the package: $rigHarness $rigHook"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-reply.include.sh" || rigRefuse "the reply fixture is missing"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the owner-writes fixture is missing"
rigTmp="$( rigTempDir AgentsRulesAfterCutCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPass=0 ; rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

## The rig: a workspace, a home, and a skillset of the member under test, the team, the developer and the tester, each rule file of a few lines.
rigWs="$rigTmp/ws" ; rigData="$rigTmp/data" ; rigHome="$rigTmp/home" ; rigOrigin="$MDLT_ORIGIN" ; rigAs="rig-member"
rigSkills="$rigHome/.claude/skills" ; rigOwners="$rigTmp/owners"
mkdir -p "$rigWs/.local/agents" "$rigWs/.local/temp/team" "$rigData" "$rigSkills"
for rigMember in rig-member rig-other magic-team magic-developer magic-tester ; do
	mkdir -p "$rigOwners/$rigMember/reference"
	printf 'boot\n' > "$rigOwners/$rigMember/SKILL.md"
	printf 'identity of %s\n' "$rigMember" > "$rigOwners/$rigMember/$rigMember.basic.md"
	printf 'duty of %s\nline 2\nline 3\n' "$rigMember" > "$rigOwners/$rigMember/$rigMember.armed.md"
	ln -s "$rigOwners/$rigMember" "$rigSkills/$rigMember"
done
printf 'craft 1\ncraft 2\ncraft 3\ncraft 4\n' > "$rigOwners/magic-developer/reference/code-craft.md"
printf 'shell 1\nshell 2\n' > "$rigOwners/magic-developer/reference/shell.md"
printf 'review 1\n' > "$rigOwners/magic-tester/reference/code-review.md"
printf 'x=1\n' > "$rigWs/.local/temp/team/code.sh"
printf 'x=1\n' > "$rigWs/.local/temp/team/code2.sh"
printf 'alpha\n' > "$rigWs/.local/temp/team/doc.md"

rigEnv=( HARNESS_PROVIDER_NAME="rules-cut check rig" HARNESS_SELF_NAME="AgentsRulesAfterCutCheck.test.sh" HARNESS_ENDPOINT="https://rules-cut-check.invalid/v1/chat/completions"
	HARNESS_HOST="rules-cut-check.invalid" HARNESS_WIRE="OpenAiChat" HARNESS_CREDENTIAL_NAMES="none -- this check never reads one" HARNESS_MODEL_LIGHT="rig-light"
	HARNESS_MODEL_MAIN="rig-main" HARNESS_TOKEN_MAIN="rig-not-a-credential" )
## One served tool call as the MCP server makes it: session (may be empty), tool, argument object. The tool's own result on stdout.
rigServed(){
	local servedOut
	servedOut="$( printf '%s' "$3" | env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDAT_SPAWN_AGENT=rig-member ${1:+MDAT_CLIENT_SESSION_ID="$1"} "${rigEnv[@]}" bash "$rigHarness" --intern-tool "$2" 2> /dev/null )" || :
	[ -n "$servedOut" ] || rigRefuse "no output from $2 $3, so the tool was never exercised"
	printf '%s\n' "$servedOut" | rigReplyBare
}
## A script of the tooling run as a member's session runs it: session, then the command words.
rigCmd(){
	env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDAT_SPAWN_AGENT=rig-member MDAT_CLIENT_SESSION_ID="$1" bash "${@:2}" 2>&1
}
## The compaction hook as a client runs it, a payload naming the session on its stdin; stdout only.
rigCompact(){ ## session, the spawn run it belongs to (optional)
	printf '{"session_id":"%s","hook_event_name":"SessionStart"}' "$1" | env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SPAWN_AGENT=rig-member ${2:+MDAT_SPAWN_SESSION_ID="$2"} ${2:+MDAT_SKILLSET_ROOT="$rigSkills"} bash "$rigHook" serve 2> /dev/null
}
rigEdit(){ ## session, file name
	rigServed "$1" Edit "{\"file_path\":\"$rigWs/.local/temp/team/$2\",\"old_string\":\"$3\",\"new_string\":\"$4\"}"
}
rigServe(){ ## session, skill, file
	rigServed "$1" Skill "{\"name\":\"$2\",\"file\":\"$3\"}" > /dev/null
}
rigServeAll(){ ## session
	rigServe "$1" rig-member rig-member.armed.md ; rigServe "$1" magic-team magic-team.armed.md
	rigServe "$1" magic-developer reference/code-craft.md ; rigServe "$1" magic-developer reference/shell.md ; rigServe "$1" magic-tester reference/code-review.md
}
rigHas(){ ## text, needle -- y where the text holds it, else n (arms parenthesised: an arm inside $( ) would close it)
	case "$1" in (*"$2"*) printf y ;; (*) printf n ;; esac
}
rigRefused(){ ## a result -- whether it is the refusal of a missing rule
	case "$1" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac
}

rigFresh="rig-fresh-1"
rigOwnerSessionFolder "$rigFresh" || rigRefuse "the session folder could not be made by the store's owner"

echo "-- 1. a fresh session records no cut and is not gated; after a compaction its Edit of code is refused --"
printf 'x=1\n' > "$rigWs/.local/temp/team/code3.sh"
rigOut="$( rigEdit "$rigFresh" code3.sh 'x=1' 'x=2' )"
rigAssert "a fresh session: the Edit of code passes, and the served calls made no record" "$( rigRefused "$rigOut" ):$( cat "$rigWs/.local/temp/team/code3.sh" ):$( [ -e "$rigWs/.local/agents/sessions/$rigFresh/rules.cut" ] && printf record || printf none )" "passed:x=2:none"
rigCompact "$rigFresh" > /dev/null
rigOut="$( rigEdit "$rigFresh" code.sh 'x=1' 'x=2' )"
rigAssert "the first Edit of code is refused" "$( rigRefused "$rigOut" ):$( cat "$rigWs/.local/temp/team/code.sh" )" "refused:x=1"
rigAssert "the refusal names the five files" "$( rigHas "$rigOut" rig-member/rig-member.armed.md )$( rigHas "$rigOut" magic-team/magic-team.armed.md )$( rigHas "$rigOut" magic-developer/reference/code-craft.md )$( rigHas "$rigOut" magic-developer/reference/shell.md )$( rigHas "$rigOut" magic-tester/reference/code-review.md )" "yyyyy"
rigAssert "and names the one call that reads them" "$( rigHas "$rigOut" 'BatchTools {"calls":[{"tool":"Skill","arguments":{"name":"rig-member","file":"rig-member.armed.md"}}' )" "y"

echo "-- 2. markdown and a read are not refused --"
rigOut="$( rigEdit "$rigFresh" doc.md alpha beta )"
rigAssert "a markdown edit passes" "$( rigRefused "$rigOut" ):$( cat "$rigWs/.local/temp/team/doc.md" )" "passed:beta"
rigOut="$( rigServed "$rigFresh" Read "{\"file_path\":\"$rigWs/.local/temp/team/code.sh\"}" )"
rigAssert "a Read of the same code file passes" "$( rigRefused "$rigOut" )" "passed"

echo "-- 3. what is served since the cut lifts the refusal --"
rigServe "$rigFresh" rig-member rig-member.armed.md ; rigServe "$rigFresh" magic-team magic-team.armed.md ; rigServe "$rigFresh" magic-developer reference/code-craft.md
rigOut="$( rigEdit "$rigFresh" code.sh 'x=1' 'x=2' )"
rigAssert "three of five served: still refused, and only the two left are named" "$( rigRefused "$rigOut" ):$( rigHas "$rigOut" shell.md )$( rigHas "$rigOut" code-review.md )$( rigHas "$rigOut" code-craft.md )$( rigHas "$rigOut" magic-team.armed.md )" "refused:yynn"
rigServed "$rigFresh" Skill '{"name":"magic-developer","file":"reference/shell.md","limit":1}' > /dev/null
rigOut="$( rigEdit "$rigFresh" code.sh 'x=1' 'x=2' )"
rigAssert "one line of shell.md serves nothing, and the call continues from the next line" "$( rigRefused "$rigOut" ):$( rigHas "$rigOut" '"file":"reference/shell.md","offset":2' )" "refused:y"
rigServed "$rigFresh" Skill '{"name":"magic-developer","file":"reference/shell.md","offset":2}' > /dev/null
rigServe "$rigFresh" magic-tester reference/code-review.md
rigOut="$( rigEdit "$rigFresh" code.sh 'x=1' 'x=2' )"
rigAssert "every file served: the Edit passes and the file changed" "$( rigRefused "$rigOut" ):$( cat "$rigWs/.local/temp/team/code.sh" )" "passed:x=2"

echo "-- 4. a second cut re-arms the gate; the hook says the rules are gone --"
rigNote="$( rigCompact "$rigFresh" )"
rigAssert "the hook's first message says the rules are gone, what is refused and the call" \
	"$( rigHas "$rigNote" 'rules are gone' )$( rigHas "$rigNote" 'an edit or write of code, an apply, an accept of a review, and a dispatch that names code' )$( rigHas "$rigNote" 'BatchTools {"calls":[' )" "yyy"
rigOut="$( rigEdit "$rigFresh" code2.sh 'x=1' 'x=2' )"
rigAssert "after the compaction the same session is refused again" "$( rigRefused "$rigOut" ):$( cat "$rigWs/.local/temp/team/code2.sh" )" "refused:x=1"
rigServed "$rigFresh" Skill '{"skill":"rig-member"}' > /dev/null
rigOut="$( rigEdit "$rigFresh" code2.sh 'x=1' 'x=2' )"
rigAssert "a whole skill read serves the member's armed file and the team's: three files are left" "$( rigRefused "$rigOut" ):$( rigHas "$rigOut" rig-member.armed.md )$( rigHas "$rigOut" magic-team.armed.md )$( rigHas "$rigOut" code-craft.md )$( rigHas "$rigOut" shell.md )$( rigHas "$rigOut" code-review.md )" "refused:nnyyy"
rigServe "$rigFresh" magic-developer reference/code-craft.md ; rigServe "$rigFresh" magic-developer reference/shell.md ; rigServe "$rigFresh" magic-tester reference/code-review.md
rigOut="$( rigEdit "$rigFresh" code2.sh 'x=1' 'x=2' )"
rigAssert "the files read again: the Edit passes" "$( rigRefused "$rigOut" ):$( cat "$rigWs/.local/temp/team/code2.sh" )" "passed:x=2"

echo "-- 5. an apply, an accept of a review and a dispatch that names code --"
rigCompact "$rigFresh" > /dev/null
rigApply=( "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh" --apply-tool apply --scratch "$rigTmp/scratch" )
rigAccept=( "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-review-accept rig-member rig-item.md )
rigDuty=( "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsDispatcher.fn.sh" --send-duty-dispatch rig-other --team-member rig-member --reply ok )
rigAssert "an apply is refused" "$( rigRefused "$( rigCmd "$rigFresh" "${rigApply[@]}" )" )" "refused"
rigAssert "an accept of a review is refused" "$( rigRefused "$( rigCmd "$rigFresh" "${rigAccept[@]}" )" )" "refused"
rigAssert "a dispatch that names code is refused" "$( rigRefused "$( rigCmd "$rigFresh" "${rigDuty[@]}" --goal "change code.sh" --act-on "edit it" )" )" "refused"
rigAssert "a dispatch that names no code is not refused" "$( rigRefused "$( rigCmd "$rigFresh" "${rigDuty[@]}" --goal "answer the question" --act-on "reply please" )" )" "passed"
rigAssert "the plan of the apply tool is not refused" "$( rigRefused "$( rigCmd "$rigFresh" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh" --apply-tool plan --scratch "$rigTmp/scratch" )" )" "passed"
rigServeAll "$rigFresh"
rigAssert "served again: the apply is not refused" "$( rigRefused "$( rigCmd "$rigFresh" "${rigApply[@]}" )" )" "passed"
rigAssert "served again: the accept is not refused" "$( rigRefused "$( rigCmd "$rigFresh" "${rigAccept[@]}" )" )" "passed"
rigAssert "served again: the dispatch that names code is not refused" "$( rigRefused "$( rigCmd "$rigFresh" "${rigDuty[@]}" --goal "change code.sh" --act-on "edit it" )" )" "passed"

echo "-- 6. a session with no record is not gated by an act that records none --"
rigAssert "no record: the apply is not refused" "$( rigRefused "$( rigCmd rig-never-seen "${rigApply[@]}" )" )" "passed"
rigAssert "no record: the accept is not refused" "$( rigRefused "$( rigCmd rig-never-seen "${rigAccept[@]}" )" )" "passed"
rigAssert "no record, none made by the acts above" "$( [ -e "$rigWs/.local/agents/sessions/rig-never-seen/rules.cut" ] && printf record || printf none )" "none"

echo "-- 7. a harness run's cut (a start, a restart leg, a rewind): the team's armed file is sent again, and so is each whole read of its prefetch --"
rigLegReads=$'123 45\tmagic-developer\treference/code-craft.md\t\n12 3\tmagic-developer\treference/shell.md\tsection one'
rigLegNote="$( env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="rig-leg-1" harnessAgent=rig-member RIG_READS="$rigLegReads" \
	bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionRules.include" && AgentsToolsSessionRulesCut restart rig-member "$RIG_READS" && AgentsToolsSessionRulesSayInto legNote note && printf "%s" "$legNote"' )"
rigAssert "after a restart the file the prefetch carried whole and the team's armed file are served, a read of sections is not" \
	"$( rigHas "$rigLegNote" magic-team.armed.md )$( rigHas "$rigLegNote" code-craft.md )$( rigHas "$rigLegNote" shell.md )$( rigHas "$rigLegNote" code-review.md )$( rigHas "$rigLegNote" rig-member.armed.md )" "nnyyy"

echo "-- 8. a rewind to a checkpoint puts back the rules it held, and one with none kept cuts --"
rigRw(){ ## shell words -- run in a session of its own with the include loaded, the footers of a read of four lines and of two in the environment
	env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="rig-rw-1" harnessAgent=rig-member \
		RIG_STACK=$'checkpoint1\tcount' RIG_FOOT4=$'x\n... read 4 line(s) from line 1; the file has 4 lines ...' RIG_FOOT2=$'x\n... read 2 line(s) from line 1; the file has 2 lines ...' \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionRules.include" && '"$1"
}
rigRwFolder="$rigWs/.local/agents/sessions/rig-rw-1"
rigRw 'AgentsToolsSessionRulesCut compact rig-member ""'
rigRw 'AgentsToolsSessionRulesServe magic-developer/reference/code-craft.md "$RIG_FOOT4"'
rigRw 'AgentsToolsSessionRulesKeep checkpoint1'
rigRw 'AgentsToolsSessionRulesServe magic-developer/reference/shell.md "$RIG_FOOT2"'
rigRwBefore="$( cut -d ' ' -f 1 "$rigRwFolder/rules.cut" )"
rigRwNote="$( rigRw 'AgentsToolsSessionRulesCut rewind rig-member "" checkpoint1 && AgentsToolsSessionRulesSayInto rwNote note && printf "%s" "$rwNote"' )"
rigAssert "a rewind is a cut: rules.cut carries the reason rewind and a higher count" "$( cut -d ' ' -f 3 "$rigRwFolder/rules.cut" ):$(( $( cut -d ' ' -f 1 "$rigRwFolder/rules.cut" ) - rigRwBefore ))" "rewind:1"
rigAssert "a rewind to the checkpoint: what was served before it stays served, what was served after it is refused again" \
	"$( rigHas "$rigRwNote" code-craft.md )$( rigHas "$rigRwNote" shell.md )$( rigHas "$rigRwNote" code-review.md )" "nyy"
rigRwNote="$( rigRw 'AgentsToolsSessionRulesCut rewind rig-member "" never-kept && AgentsToolsSessionRulesSayInto rwNote note && printf "%s" "$rwNote"' )"
rigAssert "a rewind to a checkpoint with no kept set cuts alone: only the team's armed file is served, and what was served before is refused again" "$( rigHas "$rigRwNote" magic-team.armed.md )$( rigHas "$rigRwNote" code-craft.md )" "ny"
## The rewind path starts no process but the lock's release: date, mv, awk, cp, mktemp, cat, tr, cut, sed, head and mkdir are stubs that log a call and run the real tool.
rigStubs="$rigTmp/stubs" ; rigStubLog="$rigTmp/stub.log" ; mkdir -p "$rigStubs"
for rigName in date mv awk cp rm mktemp cat tr cut sed head mkdir ; do
	printf '#!/bin/sh\nprintf "%%s\\n" %s >> "$RIG_LOG"\nexec %s "$@"\n' "$rigName" "$( command -v "$rigName" )" > "$rigStubs/$rigName" && chmod +x "$rigStubs/$rigName"
done
: > "$rigStubLog"
env -i HOME="$rigHome" PATH="$rigStubs:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="rig-rw-1" harnessAgent=rig-member RIG_LOG="$rigStubLog" RIG_EPOCH="$( date +%s )" RIG_STACK=$'checkpoint1\tcount' \
	bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionRules.include" && . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscript.include" && agentsTranscriptClockEpoch="$RIG_EPOCH" && agentsTranscriptClockSeconds="$SECONDS" && : > "$RIG_LOG" && AgentsToolsSessionRulesCut rewind rig-member "" checkpoint1 && AgentsToolsSessionRulesSayInto rwNote note && AgentsToolsSessionRulesKeepOnly "$RIG_STACK"' > /dev/null 2>&1
rigAssert "the rewind path starts one process, the release of its lock (rm), and no date, mv, awk, cp or mktemp" "$( tr '\n' ' ' < "$rigStubLog" )" "rm "
rigRw 'AgentsToolsSessionRulesKeepOnly "$RIG_STACK"'
rigAssert "a kept set stays with its checkpoint on the stack" "$( [ -f "$rigRwFolder/rules.served-at-checkpoint1" ] && printf kept || printf gone )" "kept"
rigRw 'AgentsToolsSessionRulesKeepOnly ""'
rigAssert "and goes with it when the stack is dropped" "$( [ -f "$rigRwFolder/rules.served-at-checkpoint1" ] && printf kept || printf gone )" "gone"

echo "-- 9. a run's own set: the team's armed file, its own and the references of its routine, kept at the cut --"
rigWantedOf(){ ## session -- the lines of its rules.wanted on one line
	tr '\n' ' ' 2> /dev/null < "$rigWs/.local/agents/sessions/$1/rules.wanted"
}
printf -- '---\ntype: routine\nexecutors: rig-member\nreferences: magic-tester/reference/rig-plan.md\nreferences: magic-developer/reference/shell.md\n---\n\n# rig refs\n' > "$rigOwners/rig-member/rig-member.refs.routine.md"
printf 'plan 1\nplan 2\n' > "$rigOwners/magic-tester/reference/rig-plan.md"
for rigName in code4 code5 ; do printf 'x=1\n' > "$rigWs/.local/temp/team/$rigName.sh" ; done
printf -- '---\nspawn-id: rig-refs-run\nsession-id: rig-refs-run\nowner: rig-member\nroutine: rig-member.refs.routine.md\nstatus: spawn-started\n---\n' | rigOwnerSpawnPut rig-refs-run || rigRefuse "the spawn record of rig-refs-run could not be written"
rigOwnerSessionFolder rig-refs-1 || rigRefuse "the session folder could not be made by the store's owner"
rigCompact rig-refs-1 rig-refs-run > /dev/null
rigOut="$( rigEdit rig-refs-1 code4.sh 'x=1' 'x=2' )"
rigAssert "a run whose routine names two references: the Edit of code is refused, naming them and its armed files, and no fixed-list file the routine does not name" \
	"$( rigRefused "$rigOut" ):$( rigHas "$rigOut" magic-tester/reference/rig-plan.md )$( rigHas "$rigOut" magic-developer/reference/shell.md )$( rigHas "$rigOut" rig-member/rig-member.armed.md )$( rigHas "$rigOut" magic-team/magic-team.armed.md )$( rigHas "$rigOut" code-craft.md )$( rigHas "$rigOut" code-review.md )" "refused:yyyynn"
rigAssert "the cut recorded the set: the team's armed file, then the references in the routine's order" "$( rigWantedOf rig-refs-1 )" "magic-team/magic-team.armed.md magic-tester/reference/rig-plan.md magic-developer/reference/shell.md "
rigServe rig-refs-1 magic-developer reference/code-craft.md ; rigServe rig-refs-1 magic-tester reference/code-review.md
rigOut="$( rigEdit rig-refs-1 code4.sh 'x=1' 'x=2' )"
rigAssert "serving two fixed-list files the routine does not name lifts nothing" "$( rigRefused "$rigOut" )" "refused"
rigServe rig-refs-1 magic-tester reference/rig-plan.md ; rigServe rig-refs-1 magic-developer reference/shell.md ; rigServe rig-refs-1 rig-member rig-member.armed.md ; rigServe rig-refs-1 magic-team magic-team.armed.md
rigOut="$( rigEdit rig-refs-1 code4.sh 'x=1' 'x=2' )"
rigAssert "serving the two references and the armed files lifts the refusal" "$( rigRefused "$rigOut" ):$( cat "$rigWs/.local/temp/team/code4.sh" )" "passed:x=2"
env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_CLIENT_SESSION_ID="rig-refs-1" MDAT_SPAWN_SESSION_ID="rig-refs-run" MDAT_SKILLSET_ROOT="$rigSkills" harnessAgent=rig-member \
	bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionRules.include" && AgentsToolsSessionRulesCut rewind rig-member "" never-kept' > /dev/null 2>&1
rigAssert "a rewind cut keeps the set it has" "$( rigWantedOf rig-refs-1 )" "magic-team/magic-team.armed.md magic-tester/reference/rig-plan.md magic-developer/reference/shell.md "
rigOwnerSessionFolder rig-refs-2 || rigRefuse "the session folder could not be made by the store's owner"
rigCompact rig-refs-2 > /dev/null
rigAssert "a run with no routine known: the set is the fixed list" "$( rigWantedOf rig-refs-2 )" "magic-team/magic-team.armed.md magic-developer/reference/code-craft.md magic-developer/reference/shell.md magic-tester/reference/code-review.md "
rm -f "$rigWs/.local/agents/sessions/rig-refs-2/rules.wanted"
rigOut="$( rigEdit rig-refs-2 code5.sh 'x=1' 'x=2' )"
rigAssert "a record with no rules.wanted asks for the fixed list and the armed files" \
	"$( rigRefused "$rigOut" ):$( rigHas "$rigOut" rig-member/rig-member.armed.md )$( rigHas "$rigOut" magic-team/magic-team.armed.md )$( rigHas "$rigOut" code-craft.md )$( rigHas "$rigOut" shell.md )$( rigHas "$rigOut" code-review.md )$( rigHas "$rigOut" rig-plan.md )" "refused:yyyyyn"
rigServe rig-refs-2 rig-member rig-member.armed.md ; rigServe rig-refs-2 magic-team magic-team.armed.md ; rigServe rig-refs-2 magic-developer reference/code-craft.md ; rigServe rig-refs-2 magic-developer reference/shell.md ; rigServe rig-refs-2 magic-tester reference/code-review.md
rigOut="$( rigEdit rig-refs-2 code5.sh 'x=1' 'x=2' )"
rigAssert "a record with no rules.wanted: the fixed list served lifts the refusal" "$( rigRefused "$rigOut" ):$( cat "$rigWs/.local/temp/team/code5.sh" )" "passed:x=2"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ RULES AFTER CUT CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'RULES_AFTER_CUT: OK (%d assertions, offline)\n' "$rigPass"
