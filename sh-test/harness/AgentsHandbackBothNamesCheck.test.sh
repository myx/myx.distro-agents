#!/usr/bin/env bash
## Check that a handback is detected in a session log under both names of the tool, PostHandback and SubagentHandback: a session
## started before the rename reads as having handed back. Offline: sources the two readers from the origin this workspace resolves
## and reads logs it writes itself. Held, each under both names, with a log that holds neither as the control:
##   1. AgentsToolsSpawnProxyNoticesHandbacks reads the announce line and the tool line of an output file
##   2. AgentsToolsSessionStoreSessionLogHandbackIdle reads the announce line of a session log
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
[ -f "$rigHere/spawn/AgentsTools.SpawnProxyNotices.decl.include" ] || { echo "⛔ ERROR: the readers are not at the origin this workspace resolves: $rigHere -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHandbackBothNamesCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$rigHere/spawn/AgentsTools.SpawnProxyNotices.decl.include" || exit 1
. "$rigHere/session/AgentsTools.SessionStoreSessionLogHandbackIdle.decl.include" || exit 1

rigFailCount=0 rigPassCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then rigPassCount=$(( rigPassCount + 1 )) ; else rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s -- got %s, want %s\n' "$1" "$2" "$3" ; fi
}

echo "-- 1. the output of a run --"
for rigLine in '📦 PostHandback  session-parent' '📦 SubagentHandback  session-parent' '  -> tool: mcp__myx_distro__PostHandback' '  -> tool: mcp__myx_distro__SubagentHandback' '  -> tool: PostHandback' '  -> tool: SubagentHandback' '📦 SendMessage  session-parent' '  -> tool: mcp__myx_distro__SendMessage' ; do
	printf '%s\n' "$rigLine" > "$rigTmp/run.out"
	rigWant=seen ; case "$rigLine" in *SendMessage*) rigWant="" ;; esac
	rigAssert "output line: $rigLine" "$( AgentsToolsSpawnProxyNoticesHandbacks "" "$rigTmp/run.out" )" "$rigWant"
done

echo "-- 2. the session log of a run that handed back and did nothing after --"
MMDAPP="$rigTmp/ws" ; export MMDAPP
mkdir -p "$MMDAPP/.local/agents/sessions/rig-run"
for rigLine in '📦 PostHandback' '📦 SubagentHandback' '📦 SendMessage' ; do
	printf '   %s  session-parent\n' "$rigLine" > "$MMDAPP/.local/agents/sessions/rig-run/session.log"
	rigStatus=0
	AgentsToolsSessionStoreSessionLogHandbackIdle rig-run "" || rigStatus=$?
	rigWant=0 ; case "$rigLine" in *SendMessage*) rigWant=1 ;; esac
	rigAssert "log line: $rigLine" "$rigStatus" "$rigWant"
done

echo "-- 3. the context a run kept, read back as transcript lines --"
for rigTool in PostHandback SubagentHandback mcp__myx_distro__SubagentHandback SendMessage ; do
	printf '{"type":"message","n":1,"leg":1,"kind":"tool","round":1,"ts":"2026-11-17T00:00:00Z","ms":1,"tool":"%s","id":"c1","outcome":"ok","record":{"role":"tool","content":"done"}}\n' "$rigTool" > "$rigTmp/context.jsonl"
	rigWant=1 ; case "$rigTool" in SendMessage) rigWant=0 ;; esac
	rigAssert "context tool: $rigTool, a HANDBACK event" "$( LC_ALL=C awk -v contextMode=render -f "$rigHere/harness/AgentsHarnessJsonField.awk" -f "$rigHere/transcript/AgentsSessionTranscriptFormat.awk" -f "$rigHere/harness/AgentsHarnessContextTranscript.awk" "$rigTmp/context.jsonl" | grep -c ' HANDBACK' )" "$rigWant"
done

echo "-- 4. the base name the transcript keeps of a call --"
. "$rigHere/session/AgentsTools.SessionTranscript.decl.include" || exit 1
. "$rigHere/session/AgentsTools.SessionTranscriptOutcomeOf.decl.include" || exit 1
. "$rigHere/session/AgentsTools.SessionTranscriptToolDone.decl.include" || exit 1
. "$rigHere/session/AgentsTools.SessionTranscriptReplyFinish.decl.include" || exit 1
for rigTool in PostHandback SubagentHandback mcp__myx_distro__SubagentHandback mcp__myx_distro__PostHandback SendMessage ; do
	rigWant=PostHandback ; case "$rigTool" in SendMessage) rigWant=SendMessage ;; esac
	rigAssert "base name of $rigTool" "$( AgentsToolsSessionTranscriptBaseTool "$rigTool" )" "$rigWant"
done

[ "$rigFailCount" -eq 0 ] || { echo "⛔ HANDBACK BOTH NAMES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1 ; }
printf 'HANDBACK_BOTH_NAMES: OK (%d assertions, offline)\n' "$rigPassCount"
