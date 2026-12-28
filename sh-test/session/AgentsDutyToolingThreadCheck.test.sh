#!/usr/bin/env bash
## Behavioural check on S23.4, run rather than read: A WORK-DUTY NAMES BOTH ITS TOOLING THREAD AND ITS SESSION THREAD, and a tag from another run of its member wakes it.
## The schedule starts a duty with `--spawn-session --session-thread:event-track` (AgentsToolsScheduleWork). Held here:
##   1. --spawn-session takes --session-thread:<event-track|magic-team> and refuses any other mode, so the schedule's own start is not turned away;
##   2. a duty with a session is dismissed in its own session, by the tooling's mark and block, and nothing is posted;
##   3. a record with no session at all is not told to go, and says why.
## What a duty's record holds after a real start, and that no header reaches the team channel, is AgentsWorkDutySingleThreadCheck's.
## Offline: the fake curl is the Slack send identity check's. The tree is this rig's own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyToolingThreadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2>/dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigSkills="$rigTmp/skills" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigTmp/bin" "$rigSkills/magic-team" "$rigSkills/keeper-myx" "$rigSkills/magic-coordinator"
rigBoardStates "$rigData" backlog
cp "$rigPackage/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
printf '#!/usr/bin/env bash\n## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER, records the context, and hands back.\ncat > "$RIG_SCENARIO/brief"\nprintf "📦 PostHandback\\n"\nprintf "rig-cli\\n" > "$MDAT_SPAWN_LAUNCH_MARKER"\n' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"
printf '# rig armed\n' > "$rigSkills/keeper-myx/keeper-myx.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
printf '# rig armed\n' > "$rigSkills/magic-coordinator/magic-coordinator.armed.md"
printf -- '---\nexecutors: keeper-myx\nmaintainers: keeper-myx\nrequires-session-kind: standalone\n---\n# rig work-duty routine fixture\n' > "$rigSkills/keeper-myx/keeper-myx.work-duty.routine.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_EVENT_TRACK=CRIG00002\nSLACK_CHANNEL_HUMAN_OWNER=CRIG00003\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
: > "$rigTmp/calls" ; : > "$rigTmp/bodies"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigEnv(){ ## the rig's environment, then the command
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TMP="$rigTmp" RIG_FN="$rigTool" "$@"
}

echo "-- 1. --spawn-session takes the thread mode the schedule passes --"
rigBadOut="$( rigEnv bash -c 'cd "$MMDAPP" && exec bash "$RIG_FN" --spawn-session --session-thread:bogus --routine keeper-myx.work-duty.routine.md keeper-myx' 2>&1 < /dev/null )" ; rigBadRc=$?
rigAssert "a mode that is neither event-track nor magic-team is refused" "$rigBadRc:$( printf '%s' "$rigBadOut" | grep -c -F 'the mode is event-track or magic-team' )" "1:1"
rigGoodOut="$( rigEnv bash -c 'cd "$MMDAPP" && exec bash "$RIG_FN" --spawn-session --session-thread:event-track --routine keeper-myx.work-duty.routine.md keeper-myx' 2>&1 < /dev/null )" ; rigGoodRc=$?
rigAssert "event-track is taken: the start is made, and the option is not called invalid" "$rigGoodRc:$( printf '%s' "$rigGoodOut" | grep -c -F 'invalid option' )" "0:0"
[ "$rigGoodRc" = 0 ] || printf '%s\n' "$rigGoodOut" | head -5 | cut -c1-300
rigWaited=0
while grep -l -x -F 'status: spawn-started' "$rigWs/.local/agents/spawned"/*/*.spawn.md > /dev/null 2>&1 && [ "$rigWaited" -lt 60 ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
rigRecord="$( ls "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | head -1 )"
rigAssert "its record names both its tooling thread and its session thread" "$( grep -c '^agent-log-thread: ' "$rigRecord" || : ):$( grep -c '^session-thread: ' "$rigRecord" || : )" "1:1"

echo "-- 2. a duty with a tooling thread is dismissed in its own session, and nothing is posted there --"
rigDutyRecord(){ ## spawn id, extra header line -- a duty's record, and the sandbox it sits in
	mkdir -p "$rigWs/.local/agents/spawned/$1"
	printf -- '---\nowner: keeper-myx\nstatus: spawn-started\n%s\n---\n' "$2" > "$rigWs/.local/agents/spawned/$1/$1.spawn.md"
}
rigDismiss(){ ## spawn id -- one call of the dismissal, its run idle (the activity and the hold probes are the rig's)
	rigEnv bash -c '
		cd "$MMDAPP" && . "$RIG_FN" && . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionSeats.decl.include" && . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include" || exit 98
		AgentsToolsSessionStoreSessionActivityInto(){ printf -v "$1" '%s' 1 ; printf -v "$2" '%s' idle ; }
		AgentsToolsSessionDismissHeld(){ return 1 ; }
		AgentsToolsDispatcherScheduleDismiss "$MMDAPP/.local/agents/spawned/$1/$1.spawn.md" "rig is done"
	' rig-dismiss "$1" 2>&1 < /dev/null
}
rigDismissedState(){ ## spawn id, session id -> who the mark names/whether the chat block tells the member/the thread of each block
	local stateMark stateTold stateWhere
	stateMark="$( cat "$rigWs/.local/agents/sessions/$1/dismissed" 2> /dev/null )"
	stateTold="$( rigEnv bash -c 'cd "$MMDAPP" && . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChat.decl.include" && AgentsToolsSessionChatDismissedAtInto toldAt "$1" keeper-myx && printf %s "${toldAt:+told}"' rig-told "$2" 2>&1 < /dev/null )"
	stateWhere="$( cut -f3 "$rigWs/.local/agents/sessions/$2/session.chat.index" 2> /dev/null )"
	printf '%s/%s/%s' "${stateMark:-none}" "${stateTold:-untold}" "${stateWhere:-none}"
}
## The fake curl records every post, shown by the start above, so an unchanged count below means nothing was posted.
[ -s "$rigTmp/bodies" ] || rigRefuse "the fake curl recorded no post of the start, so a post could not be seen"
rigDutyRecord rig-duty-tooling $'agent-log-thread: CRIG00002:1760000000.000100\nsession-id: rig-session-tooling'
rigBodiesBefore="$( grep -c '' "$rigTmp/bodies" || : )"
rigToldOut="$( rigDismiss rig-duty-tooling )"
rigAssert "it is told to go" "$( printf '%s' "$rigToldOut" | grep -c -F 'rig-duty-tooling of keeper-myx is told to go' )" "1"
rigAssert "its mark and a DISMISSED block addressed to it are recorded" "$( rigDismissedState rig-duty-tooling rig-session-tooling )" "magic-coordinator/told/local"
rigAssert "and nothing is posted" "$( grep -c '' "$rigTmp/bodies" || : )" "$rigBodiesBefore"

echo "-- 3. a record with no session id is not told to go, a tooling thread or not --"
rigDutyRecord rig-duty-none 'agent-log-thread: CRIG00002:1760000000.000300'
rigBodiesBefore="$( grep -c '' "$rigTmp/bodies" || : )"
rigNoneOut="$( rigDismiss rig-duty-none )"
rigAssert "it says it has no session, and posts nothing" "$( printf '%s' "$rigNoneOut" | grep -c -F 'rig-duty-none of keeper-myx is not told to go: it has no session to dismiss' ):$( grep -c '' "$rigTmp/bodies" || : )" "1:$rigBodiesBefore"
rigAssert "and nothing is recorded for it" "$( [ -e "$rigWs/.local/agents/sessions/rig-duty-none/dismissed" ] && echo marked || echo unmarked ):$( [ -e "$rigWs/.local/agents/schedule/dismissed/rig-duty-none" ] && echo kept || echo none )" "unmarked:none"

echo "-- 4. a record with no thread of its own has its block recorded under the thread its session folder names --"
rigDutyRecord rig-duty-session 'session-id: rig-session-threaded'
mkdir -p "$rigWs/.local/agents/sessions/rig-session-threaded"
printf '%s\n' 'CRIG00002:1760000000.000200' > "$rigWs/.local/agents/sessions/rig-session-threaded/session.thread"
rigBodiesBefore="$( grep -c '' "$rigTmp/bodies" || : )"
rigSessionOut="$( rigDismiss rig-duty-session )"
rigAssert "it is told to go" "$( printf '%s' "$rigSessionOut" | grep -c -F 'rig-duty-session of keeper-myx is told to go' )" "1"
rigAssert "its mark and a DISMISSED block in that thread are recorded" "$( rigDismissedState rig-duty-session rig-session-threaded )" "magic-coordinator/told/CRIG00002:1760000000.000200"
rigAssert "and nothing is posted" "$( grep -c '' "$rigTmp/bodies" || : )" "$rigBodiesBefore"

echo "-- 5. a record with no thread anywhere, and a session, is dismissed in its own session --"
rigDutyRecord rig-duty-local 'session-id: rig-session-local'
mkdir -p "$rigWs/.local/agents/sessions/rig-session-local"
rigBodiesBefore="$( grep -c '' "$rigTmp/bodies" || : )"
rigLocalOut="$( rigDismiss rig-duty-local )"
rigAssert "it is told to go" "$( printf '%s' "$rigLocalOut" | grep -c -F 'rig-duty-local of keeper-myx is told to go' )" "1"
rigAssert "its mark, which its next idle-wait reads, and a DISMISSED block are recorded" "$( rigDismissedState rig-duty-local rig-session-local )" "magic-coordinator/told/local"
rigAssert "and nothing is posted" "$( grep -c '' "$rigTmp/bodies" || : )" "$rigBodiesBefore"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ DUTY TOOLING THREAD CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
echo "DUTY_TOOLING_THREAD: OK ($rigPasses assertions, offline)"
