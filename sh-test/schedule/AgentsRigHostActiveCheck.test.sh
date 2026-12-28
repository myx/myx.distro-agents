#!/usr/bin/env bash
## Behavioural check of the rig host: a team rig runs its process flow actively only where its MDAT_RIG_HOST names this host (AgentsToolsTeamDataGateActive).
## The gate, the schedule's start (AgentsToolsScheduleThreadAsk) and the schedule's pass (AgentsToolsScheduleThreadPass) in rigs of their own, the thread start and every step of a pass held as recorded stand-ins:
##   1. control: a team rig with MDAT_RIG_HOST set to this host's name is active: the gate says so, the start starts a thread and the pass runs its steps
##   2. no MDAT_RIG_HOST, an empty one, or one naming another host: passive, so the start starts nothing and says why, and the pass runs no step, keeps nothing and says why
##   3. a workspace that is no team rig starts no schedule thread and runs no rig-only step
##   4. the general steps are the service threads' own: a look of the ask starts the four, in every mode, and no pass runs a general step
##   4. a passive rig answers an explicit call: --current-flags ends 0
## Red before the change: no gate stood, so a passive rig started its thread and ran its pass as an active one.
## Offline: a rig workspace of this check's own for each case; no thread is started and no step runs.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
[ -f "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThread.decl.include" ] || { echo "⛔ ERROR: the schedule include is not at $rigPkg -- refusing to report a result" >&2 ; exit 1 ; }
. "${MDLT_ORIGIN}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigHostActiveCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigCalls="$rigTmp/calls"
## A rig workspace, its team settings holding the lines given.
rigMake(){ ## name, the settings lines (may be empty)
	mkdir -p "$rigTmp/$1/.local/.agents" "$rigTmp/home" || exit 1
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\n%s' "${2:+$2$'\n'}" > "$rigTmp/$1/.local/.agents/magic-team.agent.env"
}
## One script in a rig: the schedule include loaded, the thread start and each step of a pass a stand-in that records its name.
rigRun(){ ## workspace name, mode, script
	: > "$rigCalls"
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/$1" MDLT_ORIGIN="${rigPkg%/myx/myx.distro-agents}" MDAT_WORKSPACE_MODE="$2" rigPkg="$rigPkg" rigCalls="$rigCalls" bash -c '
		. "$rigPkg/sh-lib/team-data/AgentsTools.TeamDataGate.decl.include" || exit 1
		. "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadAskDue.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadAsk.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadPass.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadControlKeep.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadChildrenKeep.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadKnowledgeKeep.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadReleaseKeep.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThread.decl.include" || exit 1
		for rigStep in AgentsToolsOnDemandThread AgentsToolsDispatcherSchedule AgentsToolsCleanupSweep AgentsToolsSessionStoreWrite AgentsToolsProcessedRetention AgentsToolsHandbackStamp AgentsToolsDispatcherScheduleLoop AgentsToolsDispatcherScheduleStaleHoldsSweep AgentsToolsBoardDependencies AgentsToolsScheduleThreadChildrenKeep AgentsToolsScheduleThreadKnowledgeKeep AgentsToolsScheduleThreadControlKeep AgentsToolsScheduleThreadReleaseKeep AgentsToolsCleanupSweepDetached AgentsToolsSpawnedRetentionRunDetached AgentsToolsProcessedRetentionRunDetached AgentsToolsHandbackStampRunDetached ; do
			eval "$rigStep(){ printf \"%s\\n\" $rigStep >> \"\$rigCalls\" ; return 0 ; }"
		done
		AgentsToolsOnDemandThread(){ printf "AgentsToolsOnDemandThread\n" >> "$rigCalls" ; printf "started 1\n" ; }
		AgentsToolsScheduleThread(){ agentsScheduleThreadKeep=no ; return 0 ; }
		'"$3" 2> /dev/null
}
rigSteps(){ ## how many stand-ins the last script called
	awk 'END { print NR + 0 ; }' "$rigCalls"
}
rigHost="$( hostname )"
rigAsk='AgentsToolsScheduleThreadAsk'
rigWant="passive - this host is not the rig host (MDAT_RIG_HOST)"
rigPassWant="pass: passive: this host is not the rig host (MDAT_RIG_HOST), so nothing is started or kept here"

echo "-- 1. control: a team rig on its rig host is active --"
rigMake active "MDAT_RIG_HOST=$rigHost"
rigAssert "the gate says active" "$( rigRun active team-rig 'AgentsToolsTeamDataGateActive && echo active || echo passive' )" active
rigAssert "the start starts a thread" "$( rigRun active team-rig "$rigAsk" ) $( LC_ALL=C grep -cx AgentsToolsOnDemandThread "$rigCalls" )" "started 1 1"
rigAssert "the pass runs its loop once" "$( rigRun active team-rig 'AgentsToolsScheduleThreadPass' > /dev/null ; LC_ALL=C grep -cx AgentsToolsDispatcherScheduleLoop "$rigCalls" )" 1
rigAssert "and its other five rig-only steps after it" "$( [ "$( rigSteps )" -ge 6 ] && echo many )" many
rigAssert "it runs the six rig-only steps once each" "$( rigRun active team-rig 'AgentsToolsScheduleThreadPass > /dev/null' ; for rigStep in AgentsToolsDispatcherScheduleLoop AgentsToolsDispatcherScheduleStaleHoldsSweep AgentsToolsBoardDependencies AgentsToolsScheduleThreadReleaseKeep AgentsToolsProcessedRetentionRunDetached AgentsToolsHandbackStampRunDetached ; do LC_ALL=C grep -cx "$rigStep" "$rigCalls" ; done | tr '\n' ' ' )" "1 1 1 1 1 1 "

echo "-- 2. passive: no setting, an empty one, another host --"
rigMake unset ""
rigMake empty "MDAT_RIG_HOST="
rigMake other "MDAT_RIG_HOST=not-$rigHost.invalid"
for rigCase in unset empty other ; do
	rigAssert "$rigCase: the gate says passive" "$( rigRun "$rigCase" team-rig 'AgentsToolsTeamDataGateActive && echo active || echo passive' )" passive
	rigAssert "$rigCase: the start starts nothing and says why" "$( rigRun "$rigCase" team-rig "$rigAsk" ) $( rigSteps )" "$rigWant 0"
	rigAssert "$rigCase: the pass runs no step, keeps nothing and says why" "$( rigRun "$rigCase" team-rig 'AgentsToolsScheduleThreadPass ; echo "rc=$? keep=$agentsScheduleThreadKeep"' | tr '\n' '/' ) $( rigSteps )" "$rigPassWant/rc=0 keep=no/ 0"
done

echo "-- 3. a workspace that is no team rig runs no rig-only step --"
rigMake plain ""
rigAssert "just agents with no setting: the gate says active, and the ask starts no thread and says it is off" "$( rigRun plain just-agents 'AgentsToolsTeamDataGateActive && echo active || echo passive' ) $( rigRun plain just-agents "$rigAsk" ) $( rigSteps )" "active off - this workspace is no team rig 0"
rigAssert "just agents: a look of the ask starts the four service threads and no schedule thread" "$( rigRun plain just-agents 'AgentsToolsScheduleThreadAskDue' > /dev/null ; LC_ALL=C grep -cx AgentsToolsOnDemandThread "$rigCalls" || : )" 4
rigAssert "a team rig on its rig host: a look of the ask starts the four service threads too" "$( rigRun active team-rig 'AgentsToolsScheduleThreadAskDue' > /dev/null ; LC_ALL=C grep -cx AgentsToolsOnDemandThread "$rigCalls" || : )" 4
rigAssert "just agents: the pass runs none of the six rig-only steps and none of the five general ones" "$( rigRun plain just-agents 'AgentsToolsScheduleThreadPass > /dev/null' ; for rigStep in AgentsToolsDispatcherScheduleLoop AgentsToolsDispatcherScheduleStaleHoldsSweep AgentsToolsBoardDependencies AgentsToolsScheduleThreadReleaseKeep AgentsToolsProcessedRetentionRunDetached AgentsToolsHandbackStampRunDetached AgentsToolsScheduleThreadChildrenKeep AgentsToolsScheduleThreadKnowledgeKeep AgentsToolsScheduleThreadControlKeep AgentsToolsCleanupSweepDetached AgentsToolsSpawnedRetentionRunDetached ; do LC_ALL=C grep -cx "$rigStep" "$rigCalls" ; done | tr '\n' ' ' )" "0 0 0 0 0 0 0 0 0 0 0 "
rigAssert "a team rig: its pass runs none of the five general ones either" "$( rigRun active team-rig 'AgentsToolsScheduleThreadPass > /dev/null' ; for rigStep in AgentsToolsScheduleThreadChildrenKeep AgentsToolsScheduleThreadKnowledgeKeep AgentsToolsScheduleThreadControlKeep AgentsToolsCleanupSweepDetached AgentsToolsSpawnedRetentionRunDetached ; do LC_ALL=C grep -cx "$rigStep" "$rigCalls" ; done | tr '\n' ' ' )" "0 0 0 0 0 "

echo "-- 4. a passive rig answers an explicit call --"
rigExplicitRc=0
( cd "$rigTmp/unset" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/unset" MDLT_ORIGIN="${rigPkg%/myx/myx.distro-agents}" MDLT_OPTION="--run-from-path ${rigPkg%/myx/myx.distro-agents}" MDAT_WORKSPACE_MODE=team-rig \
	bash "$rigPkg/sh-scripts/DistroAgentsDispatcher.fn.sh" --current-flags ) > "$rigTmp/flags.out" 2> /dev/null || rigExplicitRc=$?
rigAssert "--current-flags ends 0 and prints its flags" "$rigExplicitRc $( LC_ALL=C grep -c '^worktime: ' "$rigTmp/flags.out" )" "0 1"

echo "-- 5. the daemon is disabled on the rig host: the marker stands --"
rigMake marked "MDAT_RIG_HOST=$rigHost"
mkdir -p "$rigTmp/marked/.local/agents/schedule-thread" && : > "$rigTmp/marked/.local/agents/mdci-daemon-disabled.flag"
rigMarkedWant="passive - the daemon is disabled on this host (mdci-daemon-disabled.flag)"
rigMarkedPassWant="pass: passive: the daemon is disabled on this host (mdci-daemon-disabled.flag), so nothing is started or kept here"
rigAssert "the start starts nothing and says why" "$( rigRun marked team-rig "$rigAsk" ) $( rigSteps )" "$rigMarkedWant 0"
rigAssert "the pass runs no step, keeps nothing and says why" "$( rigRun marked team-rig 'AgentsToolsScheduleThreadPass ; echo "rc=$? keep=$agentsScheduleThreadKeep"' | tr '\n' '/' ) $( rigSteps )" "$rigMarkedPassWant/rc=0 keep=no/ 0"
rigRun marked team-rig 'AgentsToolsScheduleThreadAskDue' > /dev/null
rigAssert "the look of the ask is not spent" "$( [ -e "$rigTmp/marked/.local/agents/schedule-thread/ask-due.stamp" ] && echo stamped || echo none )" none
rm -f "$rigTmp/marked/.local/agents/mdci-daemon-disabled.flag"
rigAssert "control: with the marker gone, the same rig starts a thread" "$( rigRun marked team-rig "$rigAsk" ) $( LC_ALL=C grep -cx AgentsToolsOnDemandThread "$rigCalls" )" "started 1 1"
rigRun marked team-rig 'AgentsToolsScheduleThreadAskDue' > /dev/null
rigAssert "control: and the look of the ask is spent" "$( [ -e "$rigTmp/marked/.local/agents/schedule-thread/ask-due.stamp" ] && echo stamped || echo none )" stamped

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ RIG HOST ACTIVE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'RIG_HOST_ACTIVE: OK (%d assertions, offline, rig workspaces only)\n' "$rigPass"
