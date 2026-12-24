#!/usr/bin/env bash
## Behavioural check on the coordinator duty pointer: a work-duty started for one Slack message (--conversation) does not set it; a work-duty started on demand does.
## Offline: a fake console, a fake curl first on PATH, every tree this rig's own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTest="$rigPackage/sh-test"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyPointerStartCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigSpawnLeftEnd ; rm -rf -- "$rigTmp"' EXIT
rigSpawnRunning(){ ## -- the pids of this check's own spawn proxies still running, one a line
	ps -A -ww -o pid=,args= 2> /dev/null | awk -v selfPid="$$" '$1 != selfPid && /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy rig-keeper/ && /--context rig-duty-pointer/ { print $1 ; }'
}
rigSpawnLeftEnd(){ ## -- ends this check's own proxies and the processes they started
	local leftPids
	leftPids="$( rigSpawnRunning )"
	[ -z "$leftPids" ] || rigProcSignalWithChildren KILL $leftPids
	return 0
}
rigWs="$rigTmp/ws" rigSkills="$rigTmp/skills" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigSkills/magic-team" "$rigSkills/rig-keeper" "$rigSkills/magic-coordinator" || rigRefuse "cannot make the rig"
cat > "$rigTmp/bin/curl" <<'CURL'
#!/bin/sh
for a in "$@" ; do case "$a" in https://slack.com/api/*) m="${a#https://slack.com/api/}" ;; esac ; done
printf '%s\n' "$m" >> "$RIG_SCENARIO/calls"
case "$m" in
	auth.test) printf '{"ok":true,"url":"https://rig.invalid/","user_id":"URIGBOT01"}\n' ;;
	conversations.replies|conversations.history) printf '{"ok":true,"messages":[{"ts":"1700000000.000500","bot_id":"BRIG00001","text":"rig"}],"has_more":false}\n' ;;
	chat.postMessage) printf '{"ok":true,"channel":"CRIGREQ01","ts":"1700000000.000600","message":{"ts":"1700000000.000600","user":"URIGBOT01"}}\n' ;;
	*) printf '{"ok":true}\n' ;;
esac
CURL
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"
cp "$rigPackage/skillset/magic-team/magic-team/magic-team.work-duty.routine.md" "$rigSkills/magic-team/magic-team.work-duty.routine.md"
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the context.' \
	'rigN="$( find "$RIG_SCENARIO" -maxdepth 1 -name "brief.*" | wc -l | LC_ALL=C tr -d " " )"' \
	'cat > "$RIG_SCENARIO/brief.$MDAT_SPAWN_AGENT.$rigN"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' \
	'printf "📦 PostHandback\n"' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"
for rigMember in rig-keeper magic-coordinator ; do
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
	printf '# rig armed\n' > "$rigSkills/$rigMember/$rigMember.armed.md"
done
printf -- '---\nname: magic-team\ndescription: rig team\n---\n' > "$rigSkills/magic-team/SKILL.md"
mkdir -p "$rigSkills/magic-team/magic-team" && printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-team/magic-team/magic-team.basic.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nMDAT_WORKSPACE_MODE=team-rig\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigPass=0 ; rigFail=0
rigAssert(){ if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 )) ; else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi ; }
rigSpawn(){ ## result name, extra args...
	local spawnName="$1" ; shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TMP="$rigTmp" RIG_FN="$rigTool" RIG_DATA="$rigData" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy "$@"
		' rig-duty-pointer "$@" --dispatch-doc:none --wait --context rig-duty-pointer <<< "RIG-TASK-TEXT" > "$rigTmp/$spawnName.out" 2>&1
	printf '%s' "$?" > "$rigTmp/$spawnName.rc"
	## The proxy returns before its detached children end: wait for its own to go before the next case.
	local settleLeft=450
	while [ "$settleLeft" -gt 0 ] && [ -n "$( rigSpawnRunning )" ] ; do sleep 0.2 ; settleLeft=$(( settleLeft - 1 )) ; done
}
rigPointer="$rigWs/.local/agents/schedule/duty-session/rig-keeper"
echo "-- a work-duty started for one Slack message leaves the pointer unset --"
rigSpawn call rig-keeper --routine magic-team.work-duty.routine.md --session-new --conversation CRIGREQ01:1700000000.000500
rigAssert "the call-started duty ran" "$( cat "$rigTmp/call.rc" )" "0"
rigAssert "the pointer file was not written by the call-started duty" "$( [ -e "$rigPointer" ] && cat "$rigPointer" || echo absent )" "absent"
echo "-- control: a work-duty started on demand sets the pointer --"
rigSpawn duty rig-keeper --routine magic-team.work-duty.routine.md --session-new
rigAssert "the duty start ran" "$( cat "$rigTmp/duty.rc" )" "0"
rigAssert "the pointer names the duty session" "$( [ -s "$rigPointer" ] && echo set || echo unset )" "set"
if [ "$rigFail" -ne 0 ] ; then echo "⛔ DUTY POINTER START CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1 ; fi
printf 'DUTY_POINTER_START: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
