#!/usr/bin/env bash
## Behavioural check on the CheckList as the queue. A spawn that finds the limit of runs reached is not made: it is filed as an inquiry for the coordinator and added as an
## item to the CheckList of the coordinator's running work-duty (AgentsToolsSpawnLimitReached, AgentsToolsSpawnQueue, AgentsTools.SpawnSessionParent.decl.include). Held:
##   1. The cap: unset, 0 or no number is 12, the cap where no setting names one; below it is not reached; at it, reached, and prints `<running> <limit>`. The population is the
##      spawned-sessions registry's rows of this host reading running, and the process table is never read.
##   2. The queue, a duty running: the request is filed as an inquiry (its routine, members, description and task in the text) and the duty's list holds one pending item naming it.
##   3. The queue, no duty running: the inquiry is filed, and the answer says there is no list (none).
##   4. A refused filing says why: the writer's own reason reaches the caller's stderr, never swallowed.
## The end to end start (--spawn-session at the limit) is held by AgentsMagicSpawnSessionCheck.
## Every call goes through the front door production loads (AgentsContext.UseAgentsTools.exec.include), because the queue's own file
## assumes a caller that loaded AgentsToolsBareName and nothing else loads it for a direct caller. The store is a rig
## store under $MMDAPP/.local/, which is the only store the store writers accept. magic-coordinator is seated in the rig's
## skillset, because the writer refuses an unseated recipient. No stand-in stands in for the writer: the inquiry is read back
## from the rig's own inbox, and the refusal is the writer's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/spawn/AgentsTools.SpawnSessionParent.decl.include" ] || rigRefuse "the include is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/spawn-limit.rig.include.sh" || rigRefuse "the rig's spawn-limit fixture is missing from the package"
rigTmp="$( rigTempDir AgentsSpawnQueueCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigPids=""
trap 'for rigEach in $rigPids ; do kill -9 "$rigEach" 2> /dev/null ; done ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigWs/.local/agents/team-data-root" rigSkills="$rigTmp/skills" rigDuty="rigduty"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/home" "$rigTmp/bin" "$rigData/board" \
	"$rigSkills/magic-coordinator" "$rigSkills/magic-developer"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
## The member this check's calls act as is seated too: the inbox writer refuses an unseated sender as it refuses an
## unseated recipient, and the check must measure the writer's real behaviour rather than its own rig's gap.
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-developer/magic-developer.basic.md"
## Both inboxes are made by the inbox's own maker: the coordinator's, which the queue files into, and the acting
## member's, whose own inquiry the queue's second request is appended to rather than filed twice.
rigInboxReady "$rigData" magic-coordinator magic-developer || rigRefuse "the rig's inboxes could not be made"
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
rigSpawnLimitPsRig "$rigTmp/bin" || rigRefuse "the rig's own process list could not be made"
sleep 900 > /dev/null 2>&1 < /dev/null &
rigSpawnLimitStandIn=$!
rigPids="$rigPids $rigSpawnLimitStandIn"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The live queue, reached the way production reaches it: the front door first, then the spawn include that holds it.
## The front door sets `local` in this function's scope and reads this function's own arguments, so the call is one function.
rigFn(){ ## the function and its arguments... -- `<rc>:<what it printed>`; MDAT_SPAWN_LIMIT from rigLimit
	local fnOut fnRc
	fnOut="$( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_STARTED_RECORDS_SECONDS=0 \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" RIG_TMP="$rigTmp" \
		MDAT_SPAWN_AGENT=magic-developer MDAT_SESSION_ID=rig-caller ${rigLimit:+MDAT_SPAWN_LIMIT="$rigLimit"} \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			rigCall(){
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.exec.include" || return 98
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSandbox.decl.include" > /dev/null 2>&1 || return 97
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSessionParent.decl.include" || return 96
				"$@"
			}
			rigCall "$@"
		' rig "$@" 2> "$rigTmp/stderr" )"
	fnRc=$?
	printf '%s:%s' "$fnRc" "$fnOut"
}
rigLimit=""
rigRun(){ rigSpawnLimitRecord "$@" || rigRefuse "the record of $1 could not be written" ; }
rigRegistry(){ rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records" ; }
## The cap's two opening numbers, `<count> <limit>`: the runs it counted follow them, and AgentsSpawnLimitLiveRunsCheck
## holds those.
rigCapNums(){ ## what rigFn printed
	printf '%s\n' "$1" | LC_ALL=C sed -n 's/^[^:]*:\([0-9]*\) \([0-9]*\).*/\1 \2/p' | sed -n 1p
}

echo "-- 1. the cap: 12 where no setting names one, and this host's live runs --"
## The store the cap counts, each run written and its state word taken by the shared rig fixture: a session reads
## running through the control thread's own read, never a state file written here by hand. A run the fixture marks
## running names the rig's own stand-in process as its launch, so the cap reads it as alive.
rigRun run-one "$rigHost" spawn-started running
rigRegistry
rigAssert "no limit set is the cap of 12, not reached by one run" "$( rigFn AgentsToolsSpawnLimitReached )" "1:"
rigLimit="0"
rigAssert "a limit of 0 is none" "$( rigFn AgentsToolsSpawnLimitReached )" "1:"
rigLimit="many"
rigAssert "a limit that is no number is none" "$( rigFn AgentsToolsSpawnLimitReached )" "1:"
rigLimit="3"
rigRun run-elsewhere rig-other-host spawn-started running
rigRun run-done "$rigHost" spawn-succeeded finished
rigRegistry
rigAssert "another host's running row and this host's finished row count nothing: one run of three" "$( rigFn AgentsToolsSpawnLimitReached )" "1:"
rigRun run-two "$rigHost" spawn-started running
rigRun run-three "$rigHost" spawn-started running
rigRegistry
rigAssert "three runs of three: reached, and says so" "$( rigCapNums "$( rigFn AgentsToolsSpawnLimitReached )" )" "3 3"
rigLimit=""

echo "-- 2. the queue, a duty running --"
## The duty is a live process of this check's own, named on a record the store wrote: the queue reads liveness from that
## record's run-process, never from this check's say so.
sleep 600 > /dev/null 2>&1 < /dev/null &
rigDutyPid=$!
rigPids="$rigPids $rigDutyPid"
rigStart="$( LC_ALL=C ps -o lstart= -p "$rigDutyPid" 2> /dev/null | awk 'NF { $1 = $1 ; gsub( / /, "_" ) ; print ; exit ; }' )"
[ -n "$rigStart" ] || rigRefuse "the stand-in duty has no start time"
printf -- '---\nspawn-id: %s\nsession-id: rig-duty-session\nowner: magic-coordinator\nstatus: spawn-started\nroutine: magic-coordinator.work-duty.routine.md\nhost: %s\nrun-process: %s %s\nstarted-at: 2026-12-08 03:00 +0100\n---\n\n# Spawn session: %s\n' \
	"$rigDuty" "$rigHost" "$rigDutyPid" "$rigStart" "$rigDuty" | rigOwnerSpawnPut "$rigDuty" || rigRefuse "the duty's record could not be written"
rigRegistry
rigOut="$( rigFn AgentsToolsSpawnQueue "2 2" magic-team.coworking.routine.md "keeper-a keeper-b" "the description" "the task text" )"
rigItem="$( printf '%s\n' "$rigOut" | sed -n 's/^SPAWN_QUEUE_ITEM=//p' )"
rigAssert "the answer says it is queued, names the inquiry and the duty's session" "$( printf '%s\n' "$rigOut" | grep -c '^0:SPAWN_QUEUED=true$' ):$( printf '%s\n' "$rigItem" | LC_ALL=C grep -c '^inquiry-[0-9TZ]*-queued-spawn-[A-Za-z0-9]*$' ):$( printf '%s\n' "$rigOut" | grep -c '^SPAWN_QUEUE_CHECKLIST=rig-duty-session:magic-coordinator$' )" "1:1:1"
rigFiled="$rigData/inboxes/magic-coordinator/incoming/$rigItem.md"
rigAssert "the inquiry is in the coordinator's inbox, filed by the member that acts here" \
	"$( [ -f "$rigFiled" ] && printf filed || printf absent ):$( sed -n 's/^from: //p' "$rigFiled" 2> /dev/null )" "filed:magic-developer"
rigAssert "its text carries the routine, the members, the description and the task" "$( grep -c -e 'routine: magic-team.coworking.routine.md' -e 'members: keeper-a keeper-b' -e 'description: the description' -e '^the task text$' "$rigFiled" 2> /dev/null )" "4"
rigAssert "the duty's list holds one pending item naming the inquiry" "$( grep -c -F -e "- [ ] queued spawn of magic-team.coworking.routine.md: start it when a run ends ($rigItem)" "$rigWs/.local/agents/spawned/$rigDuty/magic-coordinator.checklist.md" 2> /dev/null )" "1"

echo "-- 3. the queue, no duty running --"
kill -9 "$rigDutyPid" 2> /dev/null
rigLeft=50 ; while kill -0 "$rigDutyPid" 2> /dev/null && [ "$rigLeft" -gt 0 ] ; do sleep 0.1 ; rigLeft=$(( rigLeft - 1 )) ; done
rm -rf "$rigWs/.local/agents/liveness" "$rigWs/.local/agents/spawned/$rigDuty/magic-coordinator.checklist.md"
## The writer appends a request to its sender's open inquiry on the same subject instead of filing a second one, so every
## request that must file afresh is preceded by a drain: the coordinator marks its open items handled, with a reason, which
## is what its duty does and what the inbox's own operation accepts for an inquiry with no answer on record.
rigDrainInbox(){
	local drainOne
	for drainOne in "$rigData/inboxes/magic-coordinator/incoming"/inquiry-*.md ; do
		[ -f "$drainOne" ] || continue
		rigMarkInbox "${drainOne##*/}" > "$rigTmp/mark.out" 2>&1 || rigRefuse "an open inquiry could not be marked processed: $( head -3 "$rigTmp/mark.out" )"
	done
}
rigMarkInbox(){ ## the item filename -- the inbox operation, in the rig's own store
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=magic-coordinator MDAT_SESSION_ID=rig-caller \
		bash "$rigPackage/sh-scripts/DistroAgentsItems.fn.sh" --mark-inbox-processed "$1" --team-member magic-coordinator --reason "the queue's own check drained it between two requests"
}
rigDrainInbox
rigOut="$( rigFn AgentsToolsSpawnQueue "2 2" magic-team.coworking.routine.md "keeper-a" "a second description" "a second task" )"
rigItem="$( printf '%s\n' "$rigOut" | sed -n 's/^SPAWN_QUEUE_ITEM=//p' )"
rigAssert "the answer says there is no list" "$( printf '%s\n' "$rigOut" | grep -c '^0:SPAWN_QUEUED=true$' ):$( printf '%s\n' "$rigOut" | grep -c '^SPAWN_QUEUE_CHECKLIST=none$' )" "1:1"
rigAssert "the inquiry is filed all the same, and no list was made" "$( [ -f "$rigData/inboxes/magic-coordinator/incoming/$rigItem.md" ] && printf filed || printf absent ):$( [ -e "$rigWs/.local/agents/spawned/$rigDuty/magic-coordinator.checklist.md" ] && printf made || printf none )" "filed:none"

echo "-- 4. a refused filing says why --"
## The recipient is unseated, which is the live writer's own refusal: the inquiry cannot be filed at all, and the queue
## returns 1. A refusal that says nothing leaves the operator with 'the request could not be queued' and no cause.
mv "$rigSkills/magic-coordinator" "$rigSkills/off-magic-coordinator" || rigRefuse "the seated coordinator could not be moved aside"
rm -f "$rigTmp/stderr"
rigOut="$( rigFn AgentsToolsSpawnQueue "2 2" magic-team.coworking.routine.md "keeper-a" "a third description" "a third task" )"
rigAssert "a refused filing returns 1" "$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n 's/^\([0-9]*\):.*/\1/p' )" "1"
rigAssert "and the writer's own reason is on the caller's stderr" "$( grep -c -F 'no member record of that name on this machine: magic-coordinator' "$rigTmp/stderr" )" "1"
mv "$rigSkills/off-magic-coordinator" "$rigSkills/magic-coordinator" || rigRefuse "the seated coordinator could not be put back"
rigDrainInbox
rigOut="$( rigFn AgentsToolsSpawnQueue "2 2" magic-team.coworking.routine.md "keeper-a" "a fourth description" "a fourth task" )"
rigItem="$( printf '%s\n' "$rigOut" | sed -n 's/^SPAWN_QUEUE_ITEM=//p' )"
rigAssert "and the same call files once the recipient is seated again" \
	"$( printf '%s\n' "$rigOut" | grep -c '^0:SPAWN_QUEUED=true$' ):$( [ -f "$rigData/inboxes/magic-coordinator/incoming/$rigItem.md" ] && printf filed || printf absent )" "1:filed"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN QUEUE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_QUEUE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
