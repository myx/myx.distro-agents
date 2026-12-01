#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## The rig the harness permission checks share (AgentsHarnessPermissionCheck, AgentsHarnessPermissionGateCheck,
## AgentsHarnessPermissionVerdictCheck): the harness and member under test, the check's own temp tree, a fake curl and a ps
## of the rig's own runs first on PATH, and the helpers a scenario is run and read with. Sourced with the check's name:
##   . "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/harness-permission.rig.include.sh" <check name> || exit 1
##

rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigMember="magic-tester"
## The member the rig's registry gives the workspace by a standing row: the one that grants a refused call
## there (--intern-op-permission-grant-open), and the holder an escalation goes to. The coordinator holds no
## write and grants none.
rigGranter="magic-devops"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -n "${1:-}" ] || rigRefuse "the harness permission rig was sourced with no check name"

[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to record under"

. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
rigTmp="$( rigTempDir "$1" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## Each call a check leaves waiting in the background is noted in rigAskAll as it starts, and ends with all it started when the check does.
rigAskAll=""
trap 'rigProcSignalWithChildren KILL $rigAskAll ; chmod -R u+w "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp"' EXIT

mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/harness-ask-check.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
## THE RIG'S OWN PROCESS LIST. A spawn is found running by a process list read from the host
## (ps -A). A rig that read the real one would take whatever command line of this host holds
## one of its ids for a run of its own, and another copy of this check for its own. So the ps
## first on PATH answers the whole-host listing from the rig's own list, beside it, one
## `<pid> <command line>` line a process, and hands every other call to the real ps.
mkdir -p "$rigTmp/bin"
rigRealTool ps "$rigTmp/bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
cat > "$rigTmp/bin/ps" <<'RIGPS'
#!/bin/sh
case " $* " in
	*" -A "*)
		case "$*" in
			*pid=*) cat "${0%/*}/../ps.list" 2> /dev/null ;;
			*) sed 's/^[^ ]* //' "${0%/*}/../ps.list" 2> /dev/null ;;
		esac
		exit 0
	;;
esac
exec "${0%/*}/ps.real" "$@"
RIGPS
chmod +x "$rigTmp/bin/ps"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"
[ "$( command -v ps )" = "$rigTmp/bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH, so this check would read the host's process list"
## A served call is measured by its result: on a loaded machine it must not outlast its tool's window, or
## be cut short by a message waiting in the session chat, and come back as a task handle instead.
MDAT_TOOL_TASK_SECONDS=900
MDAT_TOOL_TASK_NO_MESSAGE=yes
export MDAT_TOOL_TASK_SECONDS MDAT_TOOL_TASK_NO_MESSAGE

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

rigHolds(){ ## file, text
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	case "$( cat "$1" )" in
		*"$2"*) printf 'yes' ;;
		*)      printf 'no' ;;
	esac
}

rigFirstLine(){ ## file
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C awk 'NR == 1 { firstLine = $0 ; } END { if ( NR == 0 ) { firstLine = "empty-output" ; } print firstLine ; }' "$1"
}

rigCalls(){ ## method
	LC_ALL=C awk -v wantMethod="$1" '$0 == wantMethod { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG" 2>/dev/null || printf 'no-such-log'
}

## The refusal id the tool result carries, or none.
rigRefusalId(){
	LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigScenarioDir/out" | head -1
}

## One field of one refusal record, or a value saying there is no record.
rigRecordField(){ ## refusal id, field
	local recordFile="$rigScenarioDir/ws/.local/agents/sessions/rig-session/$1.md"
	[ -n "$1" ] && [ -f "$recordFile" ] || { printf 'no-record' ; return 0 ; }
	LC_ALL=C awk -F': ' -v wantField="$2" '$1 == wantField { print substr( $0, length( wantField ) + 3 ) ; exit ; }' "$recordFile"
}

rigRecordCount(){
	local recordCount=0 recordFile
	for recordFile in "$rigScenarioDir/ws/.local/agents/sessions"/*/refusal-*.md ; do
		[ -f "$recordFile" ] || continue
		recordCount=$(( recordCount + 1 ))
	done
	printf '%s' "$recordCount"
}

rigScenarioDir=""
RIG_DATA_ROOT=""
rigStart(){ ## scenario directory name, event-track configured (yes|no)
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/IN" "$rigScenarioDir/ws/OUT" "$rigScenarioDir/home"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	[ "$2" != "yes" ] || printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	## The answering URIGOWNER is the human-owner's account. The rig workspace is held by one standing
	## row, the granter's: the coordinator holds no write and grants none.
	printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	mkdir -p "$rigScenarioDir/ws/.local/agents"
	printf '%s:ws:workspace:Edit(/%s/**)\n' "$rigGranter" "$rigScenarioDir/ws" > "$rigScenarioDir/ws/.local/agents/permissions.registry"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
	## Each scenario has its own empty HOME, so no row of the machine's $HOME/.agents/magic-team reaches the rig.
	HOME="$rigScenarioDir/home"
	export HOME
}

## One served tool call with its session and launch values stated outright.
rigTool(){ ## session id (may be empty), tool, argument object
	( cd "$rigScenarioDir/ws" && printf '%s' "$3" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
		${1:+MDAT_SPAWN_SESSION_ID="$1"} ${RIG_DATA_ROOT:+MDAT_DATA_ROOT="$RIG_DATA_ROOT"} RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDAT_SPAWN_AGENT="$rigMember" \
		bash "$rigHarness" --intern-tool "$2" --access-read-root "$rigScenarioDir/ws" --access-write-root "$rigScenarioDir/ws/IN" ) \
		> "$rigScenarioDir/out" 2> "$rigScenarioDir/err"
}
## One grant through the tooling op, as the verdict path will call it.
rigGrant(){ ## granting member, session id, refusal id, kind
	( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT MMDAPP="$rigScenarioDir/ws" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-open "$1" \
		--session-id "$2" --refusal-id "$3" --kind "$4" ) > "$rigScenarioDir/grant.out" 2> "$rigScenarioDir/grant.err"
	LC_ALL=C sed -n 's/^\(GRANT: .*\)$/\1/p' "$rigScenarioDir/grant.out" | head -1
}
rigWriteCall(){ ## session id, path
	rigTool "$1" Write "{\"path\":\"$2\",\"content\":\"x\"}"
	rigFirstLine "$rigScenarioDir/out"
}
rigOkLine(){ ## path
	printf 'OK: wrote %s' "$1"
}
