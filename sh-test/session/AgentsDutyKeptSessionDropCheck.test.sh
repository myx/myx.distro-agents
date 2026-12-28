#!/usr/bin/env bash
## Behavioural check on the duty keep-alive's kept-session drop: a duty whose session was killed, or that finished, is never rejoined; the next due pass opens a fresh one.
## Held for the schedule's start and for the spawn proxy, each with its control that joins an unmarked kept session; the kill mark survives a second read.
## Offline: the rig's own workspace, records and board; curl, the console and the schedule's own start are stand-ins.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include" ] || { echo "⛔ ERROR: the schedule's include is not at the origin this workspace resolves -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: the tooling's entry point is not at the origin this workspace resolves -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyKeptSessionDropCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
rigMember=magic-coordinator rigKeptSession=keptsess-rig-01
mkdir -p "$rigWs/.local/agents/schedule/duty-session" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigData" "$rigTmp/bin" "$rigHome" "$rigWs/.local/.agents" "$rigWs/.local/agents/members/$rigMember" || exit 1

## The rig's own edge: a curl that reaches no socket and answers a Slack refusal, and a console that starts nothing.
cat > "$rigTmp/bin/curl" <<'RIGCURL'
#!/bin/sh
cat > /dev/null
printf '{"ok":false,"error":"rig"}\n'
exit 0
RIGCURL
chmod +x "$rigTmp/bin/curl" || exit 1
cat > "$rigWs/DistroAgentsConsole.sh" <<'RIGCONSOLE'
#!/bin/sh
## --cli-configured stand-in: records the CLI it was started with, where a launch marker is set.
[ -z "$MDAT_SPAWN_LAUNCH_MARKER" ] || printf 'claude-native\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
echo rig-child-output
exit 0
RIGCONSOLE
chmod +x "$rigWs/DistroAgentsConsole.sh" || exit 1
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.armed.md"
printf -- '---\ntype: routine\nexecutors: %s\nmaintainers: %s\ninvitees: none\nrequires-session-kind: standalone\nreview-by: none\n---\n# rig work duty\n\n## Steps\n\n1. rig\n' \
	"$rigMember" "$rigMember" > "$rigWs/.local/agents/members/$rigMember/$rigMember.work-duty.routine.md"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The rig's own tree, rebuilt for each row. `killed` and `finished` are yes|no; `kept` writes the kept id file.
rigState(){ ## killed, finished, kept
	chmod -R u+w -- "$rigWs" 2> /dev/null
	## The records and every index derived from them; the member's folder is the rig's edge and stays.
	rm -rf -- "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/agents/schedule" "$rigWs/.local/agents/liveness" 2> /dev/null
	rm -f -- "$rigWs/.local/agents/spawned-sessions.registry" "$rigWs/.local/agents/pending-replies.registry" 2> /dev/null
	mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions/$rigKeptSession" "$rigWs/.local/agents/schedule/duty-session" || exit 1
	[ "$3" = no ] || printf '%s\n' "$rigKeptSession" > "$rigWs/.local/agents/schedule/duty-session/$rigMember"
	{
		printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\nstart-context: spawned\n' "$rigKeptSession" "$rigKeptSession"
		printf 'host: %s\nworkspace: ws\nowner: %s\nroutine: %s\nstatus: spawn-failed\n' "$( hostname -s 2> /dev/null )" "$rigMember" "$rigMember.work-duty.routine.md"
		printf 'started-at: %s\n' "$( date '+%Y-%m-%d %H:%M %z' )"
		printf 'run-process: 999999 x\n'
		[ "$1" = no ] || printf 'killed-by: human-owner\nkilled-at: %s\n' "$( date '+%Y-%m-%d %H:%M %z' )"
		printf -- '---\n\n# Spawn session: %s\n' "$rigKeptSession"
	} | rigOwnerSpawnPut "$rigKeptSession" || exit 1
	if [ "$2" != no ] ; then
		## The finished mark is `handback.given`, an epoch, in the folder the checklist locator names.
		local stateMarkFolder="$( env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_MEMBER="$rigMember" RIG_SESSION="$rigKeptSession" bash -c '
			set +e +u
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.CheckListSeed.decl.include" || exit 1
			locatedFile=""
			AgentsSessionChecklistFileInto locatedFile "$RIG_SESSION" "$RIG_MEMBER" || exit 1
			printf "%s" "${locatedFile%/*}"
		' )"
		case "$stateMarkFolder" in /*) ;; *) printf '⛔ ERROR: the checklist locator named no folder, so the finished mark has no place\n' >&2 ; exit 1 ;; esac
		date +%s > "$stateMarkFolder/handback.given"
	fi
	: > "$rigTmp/calls"
}
rigRun(){ ## result file, command... -- one guarded command in the rig's own trees, the stand-ins first on PATH
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_CALLS="$rigTmp/calls" RIG_MEMBER="$rigMember" RIG_ROUTINE="$rigMember.work-duty.routine.md" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec "$@"
		' rig "${@:2}" > "$1" 2>&1
}
## The start the schedule makes, its spawner stood in for: it records the arguments and starts nothing.
rigScheduleStart(){
	rigRun "$rigTmp/start.out" bash -c '
		set +e +u
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include" || exit 1
		DistroAgentsTools(){ printf "%s\n" "$*" >> "$RIG_CALLS" ; return 0 ; }
		AgentsToolsDispatcherScheduleDayFirst(){ printf "\n" ; return 0 ; }
		## The thread-ending guard and the team-data gate belong to other concerns, and they vary with the machine.
		AgentsToolsDispatcherScheduleStartingAllowed(){ return 0 ; }
		AgentsToolsDispatcherScheduleSpawn "work-duty.$RIG_MEMBER" --session-thread:event-track --routine "$RIG_ROUTINE" "$RIG_MEMBER"
	' || :
	## The start runs its spawner in a subshell of its own, so the call is waited for.
	local startLeft=100
	while [ ! -s "$rigTmp/calls" ] && [ "$startLeft" -gt 0 ] ; do sleep 0.1 ; startLeft=$(( startLeft - 1 )) ; done
}
rigStartJoined(){ ## -- the kept id the start was told to join, or `fresh`
	awk -v joinFlag="--join-session" '
		{ for ( fieldAt = 1 ; fieldAt <= NF ; fieldAt++ ) if ( $fieldAt == joinFlag && fieldAt < NF ) { print $( fieldAt + 1 ) ; joinFound = 1 ; exit ; } ; }
		END { if ( ! joinFound ) print "fresh" ; }
	' "$rigTmp/calls" 2> /dev/null
}
## The spawn proxy, run for real against the rig: the session its receipt names. The run it started is ended, and only while its command still names this rig.
rigProxy(){
	rigRun "$rigTmp/proxy.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy "$rigMember" \
		--routine "$rigMember.work-duty.routine.md" --dispatch-doc:none || :
	local proxyPid="$( LC_ALL=C awk -F= '$1 == "PID" { print $2 ; exit ; }' "$rigTmp/proxy.out" 2> /dev/null )"
	case "$proxyPid" in
		''|*[!0-9]*) ;;
		*) case "$( ps -o command= -p "$proxyPid" 2> /dev/null )" in *"$rigTmp"*) kill -9 "$proxyPid" 2> /dev/null || : ;; esac ;;
	esac
	awk -F= '$1 == "SESSION_ID" { print $2 ; exit ; }' "$rigTmp/proxy.out" 2> /dev/null
}

echo "-- 1. a killed session's kept id is dropped by the schedule's own start --"
rigState yes no yes
rigScheduleStart
rigAssert "the start joins no session, so it opens a fresh one" "$( rigStartJoined )" "fresh"
rigAssert "the kept id file is gone" "$( { IFS= read -r keptNow && printf '%s' "$keptNow" ; } 2> /dev/null < "$rigWs/.local/agents/schedule/duty-session/$rigMember" || echo absent )" "absent"

echo "-- 2. a finished session's kept id is dropped the same way --"
rigState no yes yes
rigScheduleStart
rigAssert "the start joins no session, so it opens a fresh one" "$( rigStartJoined )" "fresh"
rigAssert "the kept id file is gone" "$( { IFS= read -r keptNow && printf '%s' "$keptNow" ; } 2> /dev/null < "$rigWs/.local/agents/schedule/duty-session/$rigMember" || echo absent )" "absent"

echo "-- 3. the control: a kept session with neither mark, founded today, is joined --"
rigState no no yes
rigScheduleStart
rigAssert "the start joins the kept session" "$( rigStartJoined )" "$rigKeptSession"
rigAssert "the kept id stays" "$( { IFS= read -r keptNow && printf '%s' "$keptNow" ; } 2> /dev/null < "$rigWs/.local/agents/schedule/duty-session/$rigMember" || echo absent )" "$rigKeptSession"

echo "-- 4. the spawn proxy opens a fresh session rather than joining a killed one --"
rigState yes no yes
rigProxySession="$( rigProxy )"
rigAssert "the proxy starts a session, and it is not the killed one" "$( [ -n "$rigProxySession" ] && [ "$rigProxySession" != "$rigKeptSession" ] && printf fresh || printf joined )" "fresh"
## The fresh start keeps its own session for the next start, so the file never names the killed one.
rigAssert "the kept id no longer names the killed session" \
	"$( { IFS= read -r keptNow && [ "$keptNow" = "$rigKeptSession" ] ; } 2> /dev/null < "$rigWs/.local/agents/schedule/duty-session/$rigMember" && printf kept || printf dropped )" "dropped"
rigState no no yes
rigAssert "the proxy's own control joins the unmarked kept session" "$( rigProxy )" "$rigKeptSession"

echo "-- 5. the kill mark is written on the record and survives a read --"
rigState no no no
MDLT_ORIGIN="$MDLT_ORIGIN" MMDAPP="$rigWs" bash -c '
	set +e +u
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/run/AgentsTools.ManagerSessionKill.decl.include" || exit 1
	AgentsToolsManagerSessionKillMark "$1" human-owner "2026-11-23 17:56 +0200"
' rig "$rigWs/.local/agents/spawned/$rigKeptSession/$rigKeptSession.spawn.md" || :
rigMarkOnce="$( awk 'NR == 1 { next ; } $0 == "---" { exit ; } sub( /^killed-at: /, "" ) { print ; exit ; }' "$rigWs/.local/agents/spawned/$rigKeptSession/$rigKeptSession.spawn.md" )"
rigAssert "the mark names a stamp, not an empty field" "$( [ -n "$rigMarkOnce" ] && printf stamped || printf empty )" "stamped"
rigAssert "a second read of the same file finds the same stamp" "$( awk 'NR == 1 { next ; } $0 == "---" { exit ; } sub( /^killed-at: /, "" ) { print ; exit ; }' "$rigWs/.local/agents/spawned/$rigKeptSession/$rigKeptSession.spawn.md" )" "$rigMarkOnce"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ DUTY KEPT SESSION DROP CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'DUTY_KEPT_SESSION_DROP: OK (%d assertions, offline)\n' "$rigPassCount"
