#!/usr/bin/env bash
## Behavioural check on `AgentsToolsDispatcherScheduleWorkDuty` (AgentsTools.DispatcherSchedule.decl.include), run rather than read: who the schedule starts a work-duty for, by the
## flags. The roster, the flags, the pace, the demand, the mention news, the spawner and the dismissal are stubs, so the check decides what the loop chooses and
## nothing is started. Held: in worktime a magic or keeper member with something to work on is started, and a partner, a warden and a client never; out of
## worktime, with no flag, the coordinator alone, on its own demand; under team overtime the magic members are started and the keepers are not; a member's own overtime starts that member alone; a
## member on vacation is started by nothing, a mention included, while a member next to it is; a member's live duty on vacation is left to its own lifetime, with the
## flags saying it is not allowed; a slow machine starts nothing and says so; a live duty of a partner, a warden or a client is told to go, and a magic or keeper
## member's is not; under the emergency flag a member is started for its own urgent pending task and no other. Offline.
set -u
## The list of started records is kept for MDAT_STARTED_RECORDS_SECONDS in the product, and this check makes records between its asks, so it reads them fresh.
export MDAT_STARTED_RECORDS_SECONDS=0 MDAT_DUTY_RECORDS_SECONDS=0
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigHere/schedule/AgentsTools.DispatcherSchedule.decl.include" ] || rigRefuse "the schedule's functions are not at the origin this workspace resolves: $rigHere"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWorkDutyFlagsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigReal="$MMDAPP"
rigWs="$rigTmp/ws"
rigData="$rigWs/.local/agents/team-data-root"
mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/schedule"
rigBoardStates "$rigData" pending
export MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDSC_CMD=check
set +u
. "$rigHere/schedule/AgentsTools.ScheduleFlags.decl.include"
. "$rigHere/schedule/AgentsTools.ScheduleMemberFlags.decl.include"
. "$rigHere/team-data/AgentsTools.TeamRegistry.decl.include"
. "$rigHere/schedule/AgentsTools.DispatcherSchedule.decl.include" > /dev/null 2>&1
set -u
type AgentsToolsDispatcherScheduleWorkDuty > /dev/null 2>&1 || rigRefuse "the schedule's functions are not defined by sourcing them"

## What the loop asks of the rest of the tooling, and what this check says.
rigFlags="" rigMemberFlags="" rigLive="" rigDemand="" rigTagNews="" rigSlow="" rigRestart=""
rigSpawnLog="$rigTmp/spawn.log" rigDismissLog="$rigTmp/dismiss.log" rigLifeLog="$rigTmp/life.log"
## A member stands only where its folder holds its armed file (AgentsToolsScheduleMemberFlagsStanding), so each roster folder is a real one of this rig with that file.
rigRoster=""
for rigRow in magic-coordinator:c magic-developer:d magic-tester:t keeper-myx:k keeper-app:a partner-nrt-ndxs:p warden-x:w client-nrt:n magic-team:m human-owner:h ; do
	mkdir -p "$rigTmp/r/${rigRow#*:}" && : > "$rigTmp/r/${rigRow#*:}/${rigRow%%:*}.armed.md"
	rigRoster="${rigRoster:+$rigRoster
}${rigRow%%:*}	$rigTmp/r/${rigRow#*:}"
done
AgentsToolsTeamRegistryDirectoryText(){ printf '%s\n' "$rigRoster" ; }
AgentsToolsTeamRegistryReferenceOnly(){ return 1 ; }
AgentsToolsScheduleFlagsCurrentFlags(){ printf '%s\n' "$rigFlags" ; }
AgentsToolsScheduleFlagsPaceText(){ if [ -n "$rigSlow" ] ; then printf 'pace: 9000 of 300 calls in 30 minutes -- over 7000, a duty start is held\n' ; else printf 'pace: 1000 of 300 calls in 30 minutes -- under 7000, a duty start is allowed\n' ; fi ; }
AgentsToolsScheduleFlagsPaceAllows(){ [ -z "$rigSlow" ] ; }
AgentsToolsDispatcherScheduleDutyStaleClose(){ return 0 ; }
AgentsToolsScheduleMemberFlagsMemberFlag(){ case " $rigMemberFlags " in *" $1:$2 "*) printf 'on\n' ;; esac ; return 0 ; }
## A duty started in this scene is live from then on, as the record a real start leaves would say: the pass runs in a capture, so the started
## members are read from the spawn log's file and not from a variable the capture cannot change.
AgentsToolsDispatcherScheduleWorkDutyRecord(){ case " $rigLive $( [ -f "$rigSpawnLog.members" ] && LC_ALL=C tr '\n' ' ' < "$rigSpawnLog.members" ) " in *" $1 "*) printf '/rec/%s.spawn.md\n' "$1" ; return 0 ;; esac ; return 1 ; }
AgentsToolsDispatcherScheduleDutyLifetime(){ printf '%s allowed=%s\n' "$2" "$3" >> "$rigLifeLog" ; }
AgentsToolsDispatcherScheduleDutyRestartDue(){ case " $rigRestart " in *" $1 "*) return 0 ;; esac ; return 1 ; }
AgentsToolsDispatcherScheduleDemand(){ case " $rigDemand " in *" $1 "*) return 0 ;; esac ; return 1 ; }
AgentsToolsDispatcherScheduleTagNews(){ case " $rigTagNews " in *" $1 "*) return 0 ;; esac ; return 1 ; }
AgentsToolsDispatcherScheduleTeamTags(){ return 0 ; }
AgentsToolsDispatcherScheduleDmTags(){ return 0 ; }
AgentsToolsDispatcherScheduleTagCarry(){ return 0 ; }
AgentsToolsDispatcherScheduleTagGive(){ return 0 ; }
AgentsToolsDispatcherSchedule(){ printf 'magic-team.work-duty.routine.md\n' ; }
## A duty started is a duty live from then on (the record a real start leaves), so the next pass starts the next member and not this one again.
AgentsToolsDispatcherScheduleSpawn(){ printf '%s\n' "${2:-$1}" >> "$rigSpawnLog" ; case "$1" in work-duty.*) printf '%s\n' "${1#work-duty.}" >> "$rigSpawnLog.members" ;; esac ; return 0 ; }
AgentsToolsDispatcherScheduleDismiss(){ printf '%s\n' "$1" >> "$rigDismissLog" ; }

rigReset(){ rm -f "$rigSpawnLog" "$rigSpawnLog.members" "$rigDismissLog" "$rigLifeLog" "$rigData"/board/pending/*.md "$rigWs/.local/agents/spawned"/*/*.spawn.md 2>/dev/null ; rigFlags="" rigMemberFlags="" rigLive="" rigDemand="" rigTagNews="" rigSlow="" rigRestart="" ; }
rigStarted(){ [ -f "$rigSpawnLog.members" ] && LC_ALL=C sort "$rigSpawnLog.members" | tr '\n' ' ' | sed 's/ $//' ; printf '' ; }
## ONE START A PASS (the owner's rule): the passes run until one starts nothing, six at most, so a row reads what a few passes start.
rigRunLoop(){
	local loopPass=0 loopBefore
	rigOut=""
	while [ "$loopPass" -lt 6 ] ; do
		loopPass=$(( loopPass + 1 ))
		loopBefore="$( wc -l 2> /dev/null < "$rigSpawnLog.members" || echo 0 )"
		rigOut="$rigOut${rigOut:+$'\n'}$( AgentsToolsDispatcherScheduleWorkDuty 2>&1 )"
		[ "$( wc -l 2> /dev/null < "$rigSpawnLog.members" || echo 0 )" != "$loopBefore" ] || break
	done
}
rigRecord(){ ## member, status -- a spawn record of a work-duty run
	mkdir -p "$rigWs/.local/agents/spawned/$1"
	printf '%s\n' '---' "spawn-id: $1-run" "status: $2" "owner: $1" 'routine: magic-team.work-duty.routine.md' '---' > "$rigWs/.local/agents/spawned/$1/$1-run.spawn.md"
}
rigWork="worktime: yes
weekend: no
holidays: no
emergency: no
overtime: no"

rigReset
rigFlags="$rigWork" rigDemand="magic-developer keeper-myx magic-coordinator partner-nrt-ndxs client-nrt warden-x"
rigRunLoop
rigAssert "worktime: the magic and keeper members with work are started; a partner, a warden and a client never" "$( rigStarted )" "keeper-myx magic-coordinator magic-developer"

rigReset
rigFlags="worktime: no
overtime: no
emergency: no" rigDemand="magic-developer keeper-myx magic-coordinator"
rigRunLoop
rigAssert "out of worktime with no flag: only the coordinator is started, on its own demand; no other member, with work or not" "$( rigStarted )" "magic-coordinator"

rigReset
rigFlags="worktime: no
overtime: yes (3600 seconds left)
emergency: no" rigDemand="magic-developer magic-tester keeper-myx keeper-app magic-coordinator partner-nrt-ndxs"
rigRunLoop
rigAssert "team overtime: the magic members with work are started, and the keepers and partners are not" "$( rigStarted )" "magic-coordinator magic-developer magic-tester"

rigReset
rigFlags="worktime: no
overtime: no
emergency: no" rigDemand="keeper-myx magic-developer" rigMemberFlags="overtime:keeper-myx"
rigRunLoop
rigAssert "a member's own overtime starts that member out of hours, and no other" "$( rigStarted )" "keeper-myx"

rigReset
rigFlags="$rigWork" rigDemand="magic-developer magic-tester" rigTagNews="magic-developer" rigMemberFlags="vacation:magic-developer"
rigRunLoop
rigAssert "a member on vacation is not started in worktime, a mention of it included, and the member next to it is" "$( rigStarted )" "magic-tester"

rigReset
rigFlags="worktime: no
overtime: no
emergency: no" rigTagNews="keeper-myx magic-developer" rigMemberFlags="vacation:magic-developer"
rigRunLoop
rigAssert "out of hours a mention starts a member, and not one on vacation" "$( rigStarted )" "keeper-myx"

rigReset
rigFlags="$rigWork" rigLive="magic-developer" rigMemberFlags="vacation:magic-developer"
rigRunLoop
rigAssert "a live duty of a member on vacation is left to its own lifetime, with the flags saying it is not allowed, and no second is started" "$( rigStarted ):$( grep -c '^magic-developer allowed=no$' "$rigLifeLog" )" ":1"

rigReset
rigFlags="$rigWork" rigLive="magic-tester"
rigRunLoop
rigAssert "a live duty of a member within its flags is left to its lifetime, allowed" "$( grep -c '^magic-tester allowed=yes$' "$rigLifeLog" ):$( rigStarted )" "1:"

rigReset
rigFlags="$rigWork" rigDemand="magic-developer" rigSlow=yes
rigRunLoop
rigAssert "a slow machine starts nothing, and the pass says its pace" "$( rigStarted ):$( printf '%s\n' "$rigOut" | grep -c 'a duty start is held' )" ":1"

rigReset
rigFlags="worktime: no
overtime: no
emergency: yes (3000 seconds left)" rigDemand="magic-coordinator"
printf '%s\n' '---' 'owner: keeper-myx' 'mark: urgent' '---' | rigStoreItem "$rigData" board pending task-a.md
printf '%s\n' '---' 'owner: keeper-app' 'mark: normal' '---' | rigStoreItem "$rigData" board pending task-b.md
rigRunLoop
rigAssert "emergency out of hours: a member is started for its own urgent pending task, the coordinator by the flag, and no member with only an ordinary task" "$( rigStarted )" "keeper-myx magic-coordinator"

rigReset
rigFlags="$rigWork"
rigRecord partner-nrt-ndxs spawn-started
rigRecord magic-developer spawn-started
rigRecord client-nrt spawn-ended
rigRunLoop
rigAssert "a live duty of a partner is told to go at its idle point, and one of a magic member is not; one that has ended is no live duty" "$( [ -f "$rigDismissLog" ] && sed 's#.*/##' "$rigDismissLog" | tr '\n' ' ' | sed 's/ $//' )" "partner-nrt-ndxs-run.spawn.md"

if [ "$rigFails" -ne 0 ] ; then export MMDAPP="$rigReal" ; echo "⛔ WORK DUTY FLAGS CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1 ; fi
export MMDAPP="$rigReal"
echo "WORK_DUTY_FLAGS: OK ($rigPasses assertions, offline)"
