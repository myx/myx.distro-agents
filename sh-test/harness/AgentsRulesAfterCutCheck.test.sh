#!/usr/bin/env bash
## Behavioural check that a run whose context was cut cannot write, apply, accept or dispatch code until it holds its rules again: a cut is recorded by the tooling (a native client's compaction hook; a harness run's start, restart or rewind), the Skill reader records which rule files were served since,
## and the acts are refused until every one was (the member's armed file, the team's, and the rule files of the run's own set: the `references:` of its routine, else code-craft.md, shell.md and code-review.md). Held: a fresh session is not gated; markdown edits and reads are not refused; what is served since the cut lifts the refusal, a part of a file serves nothing;
## a second cut re-arms the gate and the hook says so; an apply, an accept and a duty dispatch naming code are refused; a session with no record is not gated; a harness run's cut and a rewind put back what they kept. Offline: MMDAPP, HOME and the skillset are this rig's own, and no call reaches an endpoint.
set -u
## Brace expansion splits the JSON a call carries inside "$( … )", on bash 3.2.
set +B
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigHarness in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh ; do break ; done
for rigHook in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/floor-after-compact.sh ; do break ; done
[ -f "$rigHarness" ] && [ -x "$rigHook" ] || { echo "⛔ ERROR: the harness or the hook is missing from the package: $rigHarness $rigHook -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-reply.include.sh" || { echo "⛔ ERROR: the reply fixture is missing -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || { echo "⛔ ERROR: the owner-writes fixture is missing -- refusing to report a result" >&2 ; exit 1 ; }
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
rigWs="$rigTmp/ws" ; rigData="$rigTmp/data" ; rigHome="$rigTmp/home"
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

## One served tool call as the MCP server makes it: session (may be empty), tool, argument object. The tool's own result on stdout.
rigServed(){
	local rigServedOut="$( printf '%s' "$3" | env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDAT_SPAWN_AGENT=rig-member ${1:+MDAT_CLIENT_SESSION_ID="$1"} \
		HARNESS_PROVIDER_NAME="rules-cut check rig" HARNESS_SELF_NAME="AgentsRulesAfterCutCheck.test.sh" HARNESS_ENDPOINT="https://rules-cut-check.invalid/v1/chat/completions" \
		HARNESS_HOST="rules-cut-check.invalid" HARNESS_WIRE="OpenAiChat" HARNESS_CREDENTIAL_NAMES="none -- this check never reads one" HARNESS_MODEL_LIGHT="rig-light" \
		HARNESS_MODEL_MAIN="rig-main" HARNESS_TOKEN_MAIN="rig-not-a-credential" \
		bash "$rigHarness" --intern-tool "$2" 2> /dev/null )"
	[ -n "$rigServedOut" ] || { echo "⛔ ERROR: no output from $2 $3, so the tool was never exercised -- refusing to report a result" >&2 ; exit 1 ; }
	printf '%s\n' "$rigServedOut" | rigReplyBare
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

rigFresh="rig-fresh-1"
rigOwnerSessionFolder "$rigFresh" || { echo "⛔ ERROR: the session folder could not be made by the store's owner -- refusing to report a result" >&2 ; exit 1 ; }

echo "-- 1. a fresh session records no cut and is not gated; after a compaction its Edit of code is refused --"
printf 'x=1\n' > "$rigWs/.local/temp/team/code3.sh"
rigOut="$( rigServed "$rigFresh" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code3.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "a fresh session: the Edit of code passes, and the served calls made no record" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code3.sh" ):$( [ -e "$rigWs/.local/agents/sessions/$rigFresh/rules.cut" ] && printf record || printf none )" "passed:x=2:none"
rigCompact "$rigFresh" > /dev/null
rigOut="$( rigServed "$rigFresh" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "the first Edit of code is refused" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code.sh" )" "refused:x=1"
rigAssert "the refusal names the five files" "$( case "$rigOut" in (*"rig-member/rig-member.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"magic-team/magic-team.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"magic-developer/reference/code-craft.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"magic-developer/reference/shell.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"magic-tester/reference/code-review.md"*) printf y ;; (*) printf n ;; esac )" "yyyyy"
rigAssert "and names the one call that reads them" "$( case "$rigOut" in (*'BatchTools {"calls":[{"tool":"Skill","arguments":{"name":"rig-member","file":"rig-member.armed.md"}}'*) printf y ;; (*) printf n ;; esac )" "y"

echo "-- 2. markdown and a read are not refused --"
rigOut="$( rigServed "$rigFresh" Edit "{\"file_path\":\"$rigWs/.local/temp/team/doc.md\",\"old_string\":\"alpha\",\"new_string\":\"beta\"}" )"
rigAssert "a markdown edit passes" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/doc.md" )" "passed:beta"
rigOut="$( rigServed "$rigFresh" Read "{\"file_path\":\"$rigWs/.local/temp/team/code.sh\"}" )"
rigAssert "a Read of the same code file passes" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "passed"

echo "-- 3. what is served since the cut lifts the refusal --"
rigServed "$rigFresh" Skill "{\"name\":\"rig-member\",\"file\":\"rig-member.armed.md\"}" > /dev/null ; rigServed "$rigFresh" Skill "{\"name\":\"magic-team\",\"file\":\"magic-team.armed.md\"}" > /dev/null ; rigServed "$rigFresh" Skill "{\"name\":\"magic-developer\",\"file\":\"reference/code-craft.md\"}" > /dev/null
rigOut="$( rigServed "$rigFresh" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "three of five served: still refused, and only the two left are named" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( case "$rigOut" in (*"shell.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"code-review.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"code-craft.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"magic-team.armed.md"*) printf y ;; (*) printf n ;; esac )" "refused:yynn"
rigServed "$rigFresh" Skill '{"name":"magic-developer","file":"reference/shell.md","limit":1}' > /dev/null
rigOut="$( rigServed "$rigFresh" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "one line of shell.md serves nothing, and the call continues from the next line" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( case "$rigOut" in (*'"file":"reference/shell.md","offset":2'*) printf y ;; (*) printf n ;; esac )" "refused:y"
rigServed "$rigFresh" Skill '{"name":"magic-developer","file":"reference/shell.md","offset":2}' > /dev/null
rigServed "$rigFresh" Skill "{\"name\":\"magic-tester\",\"file\":\"reference/code-review.md\"}" > /dev/null
rigOut="$( rigServed "$rigFresh" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "every file served: the Edit passes and the file changed" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code.sh" )" "passed:x=2"

echo "-- 4. a second cut re-arms the gate; the hook says the rules are gone --"
rigNote="$( rigCompact "$rigFresh" )"
rigAssert "the hook's first message says the rules are gone, what is refused and the call" \
	"$( case "$rigNote" in (*'rules are gone'*) printf y ;; (*) printf n ;; esac )$( case "$rigNote" in (*'an edit or write of code, an apply, an accept of a review, and a dispatch that names code'*) printf y ;; (*) printf n ;; esac )$( case "$rigNote" in (*'BatchTools {"calls":['*) printf y ;; (*) printf n ;; esac )" "yyy"
rigOut="$( rigServed "$rigFresh" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code2.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "after the compaction the same session is refused again" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code2.sh" )" "refused:x=1"
rigServed "$rigFresh" Skill '{"skill":"rig-member"}' > /dev/null
rigOut="$( rigServed "$rigFresh" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code2.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "a whole skill read serves the member's armed file and the team's: three files are left" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( case "$rigOut" in (*"rig-member.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"magic-team.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"code-craft.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"shell.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"code-review.md"*) printf y ;; (*) printf n ;; esac )" "refused:nnyyy"
rigServed "$rigFresh" Skill "{\"name\":\"magic-developer\",\"file\":\"reference/code-craft.md\"}" > /dev/null ; rigServed "$rigFresh" Skill "{\"name\":\"magic-developer\",\"file\":\"reference/shell.md\"}" > /dev/null ; rigServed "$rigFresh" Skill "{\"name\":\"magic-tester\",\"file\":\"reference/code-review.md\"}" > /dev/null
rigOut="$( rigServed "$rigFresh" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code2.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "the files read again: the Edit passes" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code2.sh" )" "passed:x=2"

echo "-- 5. an apply, an accept of a review and a dispatch that names code --"
rigCompact "$rigFresh" > /dev/null
rigApply=( "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh" --apply-tool apply --scratch "$rigTmp/scratch" )
rigAccept=( "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-review-accept rig-member rig-item.md )
rigDuty=( "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsDispatcher.fn.sh" --send-duty-dispatch rig-other --team-member rig-member --reply ok )
rigAssert "an apply is refused" "$( case "$( rigCmd "$rigFresh" "${rigApply[@]}" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "refused"
rigAssert "an accept of a review is refused" "$( case "$( rigCmd "$rigFresh" "${rigAccept[@]}" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "refused"
rigAssert "a dispatch that names code is refused" "$( case "$( rigCmd "$rigFresh" "${rigDuty[@]}" --goal "change code.sh" --act-on "edit it" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "refused"
rigAssert "a dispatch that names no code is not refused" "$( case "$( rigCmd "$rigFresh" "${rigDuty[@]}" --goal "answer the question" --act-on "reply please" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "passed"
rigAssert "the plan of the apply tool is not refused" "$( case "$( rigCmd "$rigFresh" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh" --apply-tool plan --scratch "$rigTmp/scratch" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "passed"
rigServed "$rigFresh" Skill "{\"name\":\"rig-member\",\"file\":\"rig-member.armed.md\"}" > /dev/null ; rigServed "$rigFresh" Skill "{\"name\":\"magic-team\",\"file\":\"magic-team.armed.md\"}" > /dev/null
rigServed "$rigFresh" Skill "{\"name\":\"magic-developer\",\"file\":\"reference/code-craft.md\"}" > /dev/null ; rigServed "$rigFresh" Skill "{\"name\":\"magic-developer\",\"file\":\"reference/shell.md\"}" > /dev/null ; rigServed "$rigFresh" Skill "{\"name\":\"magic-tester\",\"file\":\"reference/code-review.md\"}" > /dev/null
rigAssert "served again: the apply is not refused" "$( case "$( rigCmd "$rigFresh" "${rigApply[@]}" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "passed"
rigAssert "served again: the accept is not refused" "$( case "$( rigCmd "$rigFresh" "${rigAccept[@]}" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "passed"
rigAssert "served again: the dispatch that names code is not refused" "$( case "$( rigCmd "$rigFresh" "${rigDuty[@]}" --goal "change code.sh" --act-on "edit it" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "passed"

echo "-- 6. a session with no record is not gated by an act that records none --"
rigAssert "no record: the apply is not refused" "$( case "$( rigCmd rig-never-seen "${rigApply[@]}" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "passed"
rigAssert "no record: the accept is not refused" "$( case "$( rigCmd rig-never-seen "${rigAccept[@]}" )" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "passed"
rigAssert "no record, none made by the acts above" "$( [ -e "$rigWs/.local/agents/sessions/rig-never-seen/rules.cut" ] && printf record || printf none )" "none"

echo "-- 7. a harness run's cut (a start, a restart leg, a rewind): the team's armed file is sent again, and so is each whole read of its prefetch --"
rigLegNote="$( env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="rig-leg-1" harnessAgent=rig-member RIG_READS=$'123 45\tmagic-developer\treference/code-craft.md\t\n12 3\tmagic-developer\treference/shell.md\tsection one' \
	bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionRules.decl.include && AgentsToolsSessionRulesCut restart rig-member "$RIG_READS" && AgentsToolsSessionRulesSayInto legNote note && printf "%s" "$legNote"' )"
rigAssert "after a restart the file the prefetch carried whole and the team's armed file are served, a read of sections is not" \
	"$( case "$rigLegNote" in (*"magic-team.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigLegNote" in (*"code-craft.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigLegNote" in (*"shell.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigLegNote" in (*"code-review.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigLegNote" in (*"rig-member.armed.md"*) printf y ;; (*) printf n ;; esac )" "nnyyy"

echo "-- 8. a rewind to a checkpoint puts back the rules it held, and one with none kept cuts --"
rigRw(){ ## shell words -- run in a session of its own with the include loaded, the footers of a read of four lines and of two in the environment
	env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="rig-rw-1" harnessAgent=rig-member \
		RIG_STACK=$'checkpoint1\tcount' RIG_FOOT4=$'x\n... read 4 line(s) from line 1; the file has 4 lines ...' RIG_FOOT2=$'x\n... read 2 line(s) from line 1; the file has 2 lines ...' \
		bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionRules.decl.include && '"$1"
}
rigRwFolder="$rigWs/.local/agents/sessions/rig-rw-1"
rigRw 'AgentsToolsSessionRulesCut compact rig-member ""'
rigRw 'AgentsToolsSessionRulesServe magic-developer/reference/code-craft.md "$RIG_FOOT4"'
rigRw 'AgentsToolsSessionRulesKeep checkpoint1'
rigRw 'AgentsToolsSessionRulesServe magic-developer/reference/shell.md "$RIG_FOOT2"'
rigRwBefore="$( LC_ALL=C cut -d ' ' -f 1 "$rigRwFolder/rules.cut" )"
rigRwNote="$( rigRw 'AgentsToolsSessionRulesCut rewind rig-member "" checkpoint1 && AgentsToolsSessionRulesSayInto rwNote note && printf "%s" "$rwNote"' )"
rigAssert "a rewind is a cut: rules.cut carries the reason rewind and a higher count" "$( LC_ALL=C cut -d ' ' -f 3 "$rigRwFolder/rules.cut" ):$(( $( LC_ALL=C cut -d ' ' -f 1 "$rigRwFolder/rules.cut" ) - rigRwBefore ))" "rewind:1"
rigAssert "a rewind to the checkpoint: what was served before it stays served, what was served after it is refused again" \
	"$( case "$rigRwNote" in (*"code-craft.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigRwNote" in (*"shell.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigRwNote" in (*"code-review.md"*) printf y ;; (*) printf n ;; esac )" "nyy"
rigRwNote="$( rigRw 'AgentsToolsSessionRulesCut rewind rig-member "" never-kept && AgentsToolsSessionRulesSayInto rwNote note && printf "%s" "$rwNote"' )"
rigAssert "a rewind to a checkpoint with no kept set cuts alone: only the team's armed file is served, and what was served before is refused again" "$( case "$rigRwNote" in (*"magic-team.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigRwNote" in (*"code-craft.md"*) printf y ;; (*) printf n ;; esac )" "ny"
## The rewind path starts no process but the lock's release: date, mv, awk, cp, mktemp, cat, tr, cut, sed, head and mkdir are stubs that log a call and run the real tool.
rigStubs="$rigTmp/stubs" ; rigStubLog="$rigTmp/stub.log" ; mkdir -p "$rigStubs"
for rigName in date mv awk cp rm mktemp cat tr cut sed head mkdir ; do
	printf '#!/bin/sh\nprintf "%%s\\n" %s >> "$RIG_LOG"\nexec %s "$@"\n' "$rigName" "$( command -v "$rigName" )" > "$rigStubs/$rigName" && chmod +x "$rigStubs/$rigName"
done
: > "$rigStubLog"
env -i HOME="$rigHome" PATH="$rigStubs:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="rig-rw-1" harnessAgent=rig-member RIG_LOG="$rigStubLog" RIG_EPOCH="$( date +%s )" RIG_STACK=$'checkpoint1\tcount' \
	bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionRules.decl.include && . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionTranscript.decl.include && agentsTranscriptClockEpoch="$RIG_EPOCH" && agentsTranscriptClockSeconds="$SECONDS" && : > "$RIG_LOG" && AgentsToolsSessionRulesCut rewind rig-member "" checkpoint1 && AgentsToolsSessionRulesSayInto rwNote note && AgentsToolsSessionRulesKeepOnly "$RIG_STACK"' > /dev/null 2>&1
rigAssert "the rewind path starts one process, the release of its lock (rm), and no date, mv, awk, cp or mktemp" "$( LC_ALL=C tr '\n' ' ' < "$rigStubLog" )" "rm "
rigRw 'AgentsToolsSessionRulesKeepOnly "$RIG_STACK"'
rigAssert "a kept set stays with its checkpoint on the stack" "$( [ -f "$rigRwFolder/rules.served-at-checkpoint1" ] && printf kept || printf gone )" "kept"
rigRw 'AgentsToolsSessionRulesKeepOnly ""'
rigAssert "and goes with it when the stack is dropped" "$( [ -f "$rigRwFolder/rules.served-at-checkpoint1" ] && printf kept || printf gone )" "gone"

echo "-- 9. a run's own set: the team's armed file, its own and the references of its routine, kept at the cut --"
printf -- '---\ntype: routine\nexecutors: rig-member\nreferences: magic-tester/reference/rig-plan.md\nreferences: magic-developer/reference/shell.md\n---\n\n# rig refs\n' > "$rigOwners/rig-member/rig-member.refs.routine.md"
printf 'plan 1\nplan 2\n' > "$rigOwners/magic-tester/reference/rig-plan.md"
for rigName in code4 code5 ; do printf 'x=1\n' > "$rigWs/.local/temp/team/$rigName.sh" ; done
printf -- '---\nspawn-id: rig-refs-run\nsession-id: rig-refs-run\nowner: rig-member\nroutine: rig-member.refs.routine.md\nstatus: spawn-started\n---\n' | rigOwnerSpawnPut rig-refs-run || { echo "⛔ ERROR: the spawn record of rig-refs-run could not be written -- refusing to report a result" >&2 ; exit 1 ; }
rigOwnerSessionFolder rig-refs-1 || { echo "⛔ ERROR: the session folder could not be made by the store's owner -- refusing to report a result" >&2 ; exit 1 ; }
rigCompact rig-refs-1 rig-refs-run > /dev/null
rigOut="$( rigServed rig-refs-1 Edit "{\"file_path\":\"$rigWs/.local/temp/team/code4.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "a run whose routine names two references: the Edit of code is refused, naming them and its armed files, and no fixed-list file the routine does not name" \
	"$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( case "$rigOut" in (*"magic-tester/reference/rig-plan.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"magic-developer/reference/shell.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"rig-member/rig-member.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"magic-team/magic-team.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"code-craft.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"code-review.md"*) printf y ;; (*) printf n ;; esac )" "refused:yyyynn"
rigAssert "the cut recorded the set: the team's armed file, then the references in the routine's order" "$( LC_ALL=C tr '\n' ' ' 2> /dev/null < "$rigWs/.local/agents/sessions/rig-refs-1/rules.wanted" )" "magic-team/magic-team.armed.md magic-tester/reference/rig-plan.md magic-developer/reference/shell.md "
rigServed rig-refs-1 Skill "{\"name\":\"magic-developer\",\"file\":\"reference/code-craft.md\"}" > /dev/null ; rigServed rig-refs-1 Skill "{\"name\":\"magic-tester\",\"file\":\"reference/code-review.md\"}" > /dev/null
rigOut="$( rigServed rig-refs-1 Edit "{\"file_path\":\"$rigWs/.local/temp/team/code4.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "serving two fixed-list files the routine does not name lifts nothing" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac )" "refused"
rigServed rig-refs-1 Skill "{\"name\":\"magic-tester\",\"file\":\"reference/rig-plan.md\"}" > /dev/null ; rigServed rig-refs-1 Skill "{\"name\":\"magic-developer\",\"file\":\"reference/shell.md\"}" > /dev/null ; rigServed rig-refs-1 Skill "{\"name\":\"rig-member\",\"file\":\"rig-member.armed.md\"}" > /dev/null ; rigServed rig-refs-1 Skill "{\"name\":\"magic-team\",\"file\":\"magic-team.armed.md\"}" > /dev/null
rigOut="$( rigServed rig-refs-1 Edit "{\"file_path\":\"$rigWs/.local/temp/team/code4.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "serving the two references and the armed files lifts the refusal" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code4.sh" )" "passed:x=2"
env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_CLIENT_SESSION_ID="rig-refs-1" MDAT_SPAWN_SESSION_ID="rig-refs-run" MDAT_SKILLSET_ROOT="$rigSkills" harnessAgent=rig-member \
	bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionRules.decl.include && AgentsToolsSessionRulesCut rewind rig-member "" never-kept' > /dev/null 2>&1
rigAssert "a rewind cut keeps the set it has" "$( LC_ALL=C tr '\n' ' ' 2> /dev/null < "$rigWs/.local/agents/sessions/rig-refs-1/rules.wanted" )" "magic-team/magic-team.armed.md magic-tester/reference/rig-plan.md magic-developer/reference/shell.md "
rigOwnerSessionFolder rig-refs-2 || { echo "⛔ ERROR: the session folder could not be made by the store's owner -- refusing to report a result" >&2 ; exit 1 ; }
rigCompact rig-refs-2 > /dev/null
rigAssert "a run with no routine known: the set is the fixed list" "$( LC_ALL=C tr '\n' ' ' 2> /dev/null < "$rigWs/.local/agents/sessions/rig-refs-2/rules.wanted" )" "magic-team/magic-team.armed.md magic-developer/reference/code-craft.md magic-developer/reference/shell.md magic-tester/reference/code-review.md "
rm -f "$rigWs/.local/agents/sessions/rig-refs-2/rules.wanted"
rigOut="$( rigServed rig-refs-2 Edit "{\"file_path\":\"$rigWs/.local/temp/team/code5.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "a record with no rules.wanted asks for the fixed list and the armed files" \
	"$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( case "$rigOut" in (*"rig-member/rig-member.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"magic-team/magic-team.armed.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"code-craft.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"shell.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"code-review.md"*) printf y ;; (*) printf n ;; esac )$( case "$rigOut" in (*"rig-plan.md"*) printf y ;; (*) printf n ;; esac )" "refused:yyyyyn"
rigServed rig-refs-2 Skill "{\"name\":\"rig-member\",\"file\":\"rig-member.armed.md\"}" > /dev/null ; rigServed rig-refs-2 Skill "{\"name\":\"magic-team\",\"file\":\"magic-team.armed.md\"}" > /dev/null ; rigServed rig-refs-2 Skill "{\"name\":\"magic-developer\",\"file\":\"reference/code-craft.md\"}" > /dev/null ; rigServed rig-refs-2 Skill "{\"name\":\"magic-developer\",\"file\":\"reference/shell.md\"}" > /dev/null ; rigServed rig-refs-2 Skill "{\"name\":\"magic-tester\",\"file\":\"reference/code-review.md\"}" > /dev/null
rigOut="$( rigServed rig-refs-2 Edit "{\"file_path\":\"$rigWs/.local/temp/team/code5.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "a record with no rules.wanted: the fixed list served lifts the refusal" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code5.sh" )" "passed:x=2"

echo "-- a rule file written since the run last had its rules is a cut of its own --"
rigChanged="rig-changed-1"
rigOwnerSessionFolder "$rigChanged" || { echo "⛔ ERROR: the session folder could not be made by the store's owner -- refusing to report a result" >&2 ; exit 1 ; }
for rigCodeFile in code6.sh code7.sh code8.sh code9.sh code10.sh ; do printf 'x=1\n' > "$rigWs/.local/temp/team/$rigCodeFile" ; done
rigCompact "$rigChanged" > /dev/null
rigServed "$rigChanged" Skill "{\"name\":\"rig-member\",\"file\":\"rig-member.armed.md\"}" > /dev/null ; rigServed "$rigChanged" Skill "{\"name\":\"magic-team\",\"file\":\"magic-team.armed.md\"}" > /dev/null ; rigServed "$rigChanged" Skill "{\"name\":\"magic-developer\",\"file\":\"reference/code-craft.md\"}" > /dev/null ; rigServed "$rigChanged" Skill "{\"name\":\"magic-developer\",\"file\":\"reference/shell.md\"}" > /dev/null ; rigServed "$rigChanged" Skill "{\"name\":\"magic-tester\",\"file\":\"reference/code-review.md\"}" > /dev/null
rigOut="$( rigServed "$rigChanged" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code6.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "control: with every rule file served and none changed, the Edit of code passes" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code6.sh" )" "passed:x=2"
sleep 1 ; printf 'shell 1\nshell 2 as rewritten\n' > "$rigOwners/magic-developer/reference/shell.md"
rigOut="$( rigServed "$rigChanged" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code7.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "a rule file written since: the next Edit of code is refused, the cut says why, and the code stands" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( case "$rigOut" in (*"rule-files-changed"*) printf y ;; (*) printf n ;; esac ):$( < "$rigWs/.local/temp/team/code7.sh" )" "refused:y:x=1"
rigServed "$rigChanged" Skill "{\"name\":\"rig-member\",\"file\":\"rig-member.armed.md\"}" > /dev/null ; rigServed "$rigChanged" Skill "{\"name\":\"magic-team\",\"file\":\"magic-team.armed.md\"}" > /dev/null ; rigServed "$rigChanged" Skill "{\"name\":\"magic-developer\",\"file\":\"reference/code-craft.md\"}" > /dev/null ; rigServed "$rigChanged" Skill "{\"name\":\"magic-developer\",\"file\":\"reference/shell.md\"}" > /dev/null ; rigServed "$rigChanged" Skill "{\"name\":\"magic-tester\",\"file\":\"reference/code-review.md\"}" > /dev/null
rigOut="$( rigServed "$rigChanged" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code8.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "the rule files read again lift the refusal, and it does not come back with nothing written since" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code8.sh" )" "passed:x=2"
rigNoCut="rig-nocut-1"
rigOwnerSessionFolder "$rigNoCut" || { echo "⛔ ERROR: the session folder could not be made by the store's owner -- refusing to report a result" >&2 ; exit 1 ; }
rigOut="$( rigServed "$rigNoCut" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code9.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "a session with no cut: its first Edit of code passes and records no cut" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code9.sh" ):$( [ -e "$rigWs/.local/agents/sessions/$rigNoCut/rules.cut" ] && printf record || printf none )" "passed:x=2:none"
sleep 1 ; printf 'review 1 as rewritten\n' > "$rigOwners/magic-tester/reference/code-review.md"
rigOut="$( rigServed "$rigNoCut" Edit "{\"file_path\":\"$rigWs/.local/temp/team/code10.sh\",\"old_string\":\"x=1\",\"new_string\":\"x=2\"}" )"
rigAssert "a session with no cut, and a rule file written since its first call: the Edit of code is refused" "$( case "$rigOut" in (*"ERROR: "*"is refused: your rules are gone"*) printf refused ;; (*) printf passed ;; esac ):$( < "$rigWs/.local/temp/team/code10.sh" )" "refused:x=1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ RULES AFTER CUT CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'RULES_AFTER_CUT: OK (%d assertions, offline)\n' "$rigPass"
