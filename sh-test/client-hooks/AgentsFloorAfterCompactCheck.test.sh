#!/usr/bin/env bash
## Behavioural check on the floor of a spawned native session after its client compacted the conversation (## a compaction replaces the history with a summary, so what the member loaded on its way to armed may be gone). client-hooks/floor-after-compact.sh
## tells the member to load its floor again. Held:
##   1. Claude Code: the hook `serve` prints the note on stdout, naming the team's armed file and the member's own, and the client tool policy
##      states it as a native SessionStart hook with the matcher `compact`; the harness has no counterpart for it
##   2. a session the tooling did not spawn is told as magic-coordinator, a name that is no bare name gets no note, and the exit is always 0
##   2b. the note names the plans the open work serves, and with open CheckList items says to continue the list, with their count
##   3. Grok Build: PostCompact has no output, so `mark` keeps a marker; the next PreToolUse (`grok`) answers once with `additionalContext` as the
##      hook JSON says it, and the marker goes; without a mark it answers nothing
##   4. Copilot CLI: the same through preCompact (`mark`) and postToolUse (`copilot`), whose JSON is `additionalContext`
##   5. `config grok` and `config copilot` print valid hook files naming the events of the CLI and this script
## Offline: every path under one temp tree, no client, no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigHook="$rigHere/client-hooks/floor-after-compact.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigHook" ] || rigRefuse "the hook is missing or not executable in the package: $rigHook"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsFloorAfterCompactCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigWs="$rigTmp/ws" ; rigId="rig-native-1"
mkdir -p "$rigWs/.local/agents"
rigRun(){ ## mode and arguments, then env assignments after `--` -- the hook as a client runs it, a payload on its stdin
	local runArgs=() runEnv=()
	while [ $# -gt 0 ] && [ "$1" != "--" ] ; do runArgs+=( "$1" ) ; shift ; done
	[ "${1:-}" != "--" ] || shift
	runEnv=( "$@" )
	printf '{"session_id":"%s","hook_event_name":"x"}' "$rigId" | env -i HOME="$rigTmp" PATH="/usr/bin:/bin" MMDAPP="$rigWs" "${runEnv[@]+"${runEnv[@]}"}" bash "$rigHook" "${runArgs[@]}" > "$rigTmp/hook.out" 2> "$rigTmp/hook.err"
	rigRc=$?
}
rigMarker="$rigWs/.local/agents/sessions/$rigId/floor-dropped"

echo "-- 1. Claude Code: SessionStart, matcher compact --"
rigRun serve -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "the pointer names the team's armed file and the member's own, and says it was compacted" \
	"$( LC_ALL=C grep -c -F 'magic-team.armed.md' "$rigTmp/hook.out" ):$( LC_ALL=C grep -c -F 'rig-member.armed.md' "$rigTmp/hook.out" ):$( LC_ALL=C grep -c -F 'rules are gone' "$rigTmp/hook.out" ):$rigRc" "1:1:1:0"
rigPolicy="$( . "$rigHere/client/AgentsTools.ClientToolPolicy.include" ; AgentsToolsClientToolPolicyHookRecords )"
rigAssert "the client tool policy wires it as a native SessionStart hook with the matcher compact" \
	"$( printf '%s\n' "$rigPolicy" | LC_ALL=C awk -F '\t' '$1 == "SessionStart" && $2 == "native" && $4 == "compact" && $5 == "floor-after-compact.sh" && $6 == "serve"' | wc -l | tr -d ' ' )" "1"

echo "-- 2. a session the tooling did not spawn is told as magic-coordinator, a name that is no bare name gets no note, and always exit 0 --"
rigRun serve -- MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "no member: the note names the armed file of magic-coordinator, exit 0" "$( LC_ALL=C grep -c -F 'magic-coordinator.armed.md' "$rigTmp/hook.out" ):$rigRc" "1:0"
rigRun serve -- MDAT_SPAWN_AGENT='../evil;x' MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "a name that is no bare name: nothing on stdout, exit 0" "$( wc -c < "$rigTmp/hook.out" | tr -d ' ' ):$rigRc" "0:0"

echo "-- 2b. the note names the plans, and the CheckList left open --"
rigRun serve -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "with no list: the note names the plans to read again, and says nothing of a CheckList" \
	"$( LC_ALL=C grep -c -F 'the sketch, the sprint or epic and the board item your open work serves' "$rigTmp/hook.out" ):$( LC_ALL=C grep -c -F 'continue your CheckList' "$rigTmp/hook.out" )" "1:0"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the owner-writes fixture would not load"
printf 'the first item\nthe second item\n' | rigOwnerCheckListAppend "$rigId" rig-member || rigRefuse "the list's own writer could not add the items"
rigRun serve -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "with two open items: the note says to continue the CheckList, with their count, and still exit 0" \
	"$( LC_ALL=C grep -c -F 'Then continue your CheckList: 2 open.' "$rigTmp/hook.out" ):$rigRc" "1:0"

echo "-- 3. Grok Build: PostCompact marks, the next PreToolUse answers once --"
## A workspace the tooling installed into holds the session concern's parts file, which is where a launch that sets no folder value
## reads one: this check takes the package's own.
rigParts="$rigWs/.local/myx/myx.distro-agents/sh-lib/session/AgentsSessionParts.include"
mkdir -p "${rigParts%/*}" && cp "$rigHere/session/AgentsSessionParts.include" "$rigParts"
rigRun grok -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "without a mark the PreToolUse hook answers nothing" "$( wc -c < "$rigTmp/hook.out" | tr -d ' ' ):$rigRc" "0:0"
rigRun mark -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "the compaction hook prints nothing and keeps the marker" "$( wc -c < "$rigTmp/hook.out" | tr -d ' ' ):$( [ -f "$rigMarker" ] && echo marked )" "0:marked"
rigRun grok -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "the next tool hook answers with additionalContext in Grok's hook JSON, and the marker goes" \
	"$( python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); o=d["hookSpecificOutput"]; print(o["hookEventName"], "rig-member.armed.md" in o["additionalContext"])' "$rigTmp/hook.out" 2> /dev/null ):$( [ -f "$rigMarker" ] && echo marked || echo clear )" "PreToolUse True:clear"
rigRun grok -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "and it answers once: the next call says nothing" "$( wc -c < "$rigTmp/hook.out" | tr -d ' ' )" "0"

echo "-- 4. Copilot CLI: preCompact marks, the next postToolUse answers once --"
rigRun mark -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigRun copilot -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDLT_ORIGIN="$MDLT_ORIGIN"
rigAssert "the postToolUse hook answers with additionalContext as Copilot's JSON says it" \
	"$( python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print("magic-team.armed.md" in d["additionalContext"])' "$rigTmp/hook.out" 2> /dev/null ):$( [ -f "$rigMarker" ] && echo marked || echo clear )" "True:clear"

echo "-- 5. the hook files the owner puts in place --"
rigRun config grok
rigAssert "config grok: valid JSON, PostCompact marks and PreToolUse serves, both this script" \
	"$( python3 -I -c 'import json,sys; h=json.load(open(sys.argv[1]))["hooks"]; print(h["PostCompact"][0]["hooks"][0]["command"].endswith("floor-after-compact.sh mark"), h["PreToolUse"][0]["hooks"][0]["command"].endswith("floor-after-compact.sh grok"))' "$rigTmp/hook.out" 2> /dev/null )" "True True"
rigRun config copilot
rigAssert "config copilot: valid JSON, preCompact marks and postToolUse serves, both this script" \
	"$( python3 -I -c 'import json,sys; h=json.load(open(sys.argv[1])); x=h["hooks"]; print(h["version"], x["preCompact"][0]["bash"].endswith("floor-after-compact.sh mark"), x["postToolUse"][0]["bash"].endswith("floor-after-compact.sh copilot"))' "$rigTmp/hook.out" 2> /dev/null )" "1 True True"

echo "-- 6. the folder the marker goes in: the launch's value, else the session concern's own file, else a refusal --"
rm -f "$rigMarker"
rm -rf "$rigWs/.local/myx"
rigRun mark -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDAT_SESSION_FOLDER="$rigWs/.local/agents/sessions/$rigId"
rigAssert "a launch that hands the folder: the marker is written in that folder" \
	"$( [ -f "$rigMarker" ] && printf written || printf none ):$rigRc" "written:0"
rm -f "$rigMarker"
rigRun mark -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDAT_SESSION_FOLDER=""
rigAssert "no folder value and no parts file installed: nothing is written, one line on stderr, and exit 0" \
	"$( [ -f "$rigMarker" ] && printf written || printf none )|$( LC_ALL=C grep -c 'no session folder' "$rigTmp/hook.err" ):$rigRc" "none|1:0"
mkdir -p "${rigParts%/*}" && cp "$rigHere/session/AgentsSessionParts.include" "$rigParts"
rigRun mark -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDAT_SESSION_FOLDER=""
rigAssert "no folder value, and the parts file is installed: the folder comes from the concern's own file" \
	"$( [ -f "$rigMarker" ] && printf written || printf none ):$rigRc" "written:0"
## The store's leaf moved in the parts file alone: the hook follows the file, so the marker lands in the new place only.
rigMoved="$rigWs/.local/agents/sessions-moved/$rigId/floor-dropped"
LC_ALL=C sed 's|^agentsSessionPartsLeaf=".*"$|agentsSessionPartsLeaf=".local/agents/sessions-moved"|' "$rigParts" > "$rigTmp/parts.moved" && mv -f "$rigTmp/parts.moved" "$rigParts"
rm -f "$rigMarker"
rigRun mark -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDAT_SESSION_FOLDER=""
rigAssert "the store leaf moved in the parts file alone: the marker follows it, and the old path stays empty" \
	"$( [ -f "$rigMarker" ] && printf old || printf none ):$( [ -f "$rigMoved" ] && printf moved || printf none )" "none:moved"
## Control both ways: the launch's own value still wins, and lands where it says.
rm -f "$rigMarker" "$rigMoved"
rigRun mark -- MDAT_SPAWN_AGENT=rig-member MDAT_SPAWN_SESSION_ID="$rigId" MDAT_SESSION_FOLDER="$rigWs/.local/agents/sessions/$rigId"
rigAssert "control: with a moved parts file and a handed folder, the marker lands in the handed folder" \
	"$( [ -f "$rigMarker" ] && printf handed || printf none ):$( [ -f "$rigMoved" ] && printf moved || printf none )" "handed:none"
rm -rf "$rigWs/.local/myx"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ FLOOR AFTER COMPACT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'FLOOR_AFTER_COMPACT: OK (%d assertions, offline)\n' "$rigPassCount"
