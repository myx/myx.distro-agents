#!/usr/bin/env bash
## Behavioural check on three small rules of the schedule (AgentsTools.DispatcherSchedule.decl.include), run rather than read, in a workspace built here.
## The pace (`AgentsToolsScheduleFlagsPaceText`): the median tool call, in milliseconds, of the calls the live runs wrote into their `context.jsonl` in the last
## window, against a limit; under it a duty start is allowed and at or over it, held; fewer than three calls is too few to judge, and no calls at all is no
## reason to hold. The limit is the caller's, as the 5 s throttle reads it. Who holds a duty (`AgentsToolsScheduleMemberFlagsStanding`): a magic or keeper member, never the
## team, a partner, a warden, a client or a record of a person. The member flag key (`AgentsToolsScheduleFlags`): the flag and the member, upper-cased,
## with the hyphens as underscores. Offline.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigHere/schedule/AgentsTools.DispatcherSchedule.decl.include" ] || rigRefuse "the schedule's functions are not at the origin this workspace resolves: $rigHere"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSchedulePaceAndStandingCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigReal="$MMDAPP"
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents/spawned"
export MMDAPP="$rigWs" MDSC_CMD=check
set +u
. "$rigHere/schedule/AgentsTools.ScheduleFlags.decl.include"
. "$rigHere/schedule/AgentsTools.ScheduleMemberFlags.decl.include"
. "$rigHere/team-data/AgentsTools.TeamRegistry.decl.include"
. "$rigHere/schedule/AgentsTools.DispatcherSchedule.decl.include" > /dev/null 2>&1
set -u
type AgentsToolsScheduleFlagsPaceText > /dev/null 2>&1 || rigRefuse "the schedule's functions are not defined by sourcing them"

## The records are the harness's: each call line carries the record's own clock (`ms`), the call's whole time (`dur_ms`, written here as
## ten times the machinery so a reading of it would show) and the machinery time (`mach_ms`), which is what the pace reads. The run's
## spawn record says spawn-started: a live run. rigCallsEnded writes a run that ended, and rigCallsOld a call older than the window.
rigCalls(){ ## spawn id, machinery times (ms)... -- a live run's context.jsonl with one call line for each
	local runId="$1" runDur runNow
	shift
	runNow="$(( $( date +%s ) * 1000 ))"
	mkdir -p "$rigWs/.local/agents/spawned/$runId"
	[ -f "$rigWs/.local/agents/spawned/$runId/$runId.spawn.md" ] || printf 'spawn-id: %s\nsession-id: %s\nowner: magic-librarian\nstatus: spawn-started\n' "$runId" "$runId" > "$rigWs/.local/agents/spawned/$runId/$runId.spawn.md"
	: > "$rigWs/.local/agents/spawned/$runId/context.jsonl"
	for runDur in "$@" ; do printf '{"kind":"tool","tool":"Bash","ms":%s,"dur_ms":%s,"mach_ms":%s}\n' "$runNow" "$(( runDur * 10 ))" "$runDur" >> "$rigWs/.local/agents/spawned/$runId/context.jsonl" ; done
	rigRegistry
}
rigCallsEnded(){ ## spawn id, machinery times (ms)... -- the same, of a run whose record says it ended
	rigCalls "$@"
	printf 'spawn-id: %s\nsession-id: %s\nowner: magic-librarian\nstatus: spawn-ended-without-close\n' "$1" "$1" > "$rigWs/.local/agents/spawned/$1/$1.spawn.md"
	rigRegistry
}
rigCallsOld(){ ## spawn id, machinery times (ms)... -- the same, of calls made ten minutes ago, outside the five-minute window
	local oldId="$1" oldDur oldThen
	shift
	oldThen="$(( ( $( date +%s ) - 600 ) * 1000 ))"
	mkdir -p "$rigWs/.local/agents/spawned/$oldId"
	printf 'spawn-id: %s\nsession-id: %s\nowner: magic-librarian\nstatus: spawn-started\n' "$oldId" "$oldId" > "$rigWs/.local/agents/spawned/$oldId/$oldId.spawn.md"
	: > "$rigWs/.local/agents/spawned/$oldId/context.jsonl"
	for oldDur in "$@" ; do printf '{"kind":"tool","tool":"Bash","ms":%s,"dur_ms":%s,"mach_ms":%s}\n' "$oldThen" "$(( oldDur * 10 ))" "$oldDur" >> "$rigWs/.local/agents/spawned/$oldId/context.jsonl" ; done
	rigRegistry
}
## The rig's registry rows, as the stored shape: the measure reads the registry, and a rig record rebuilt into a row by the store's own
## walker drops every column a minimal record does not carry. So the rig writes the row itself, dated with the store stamp the resolver
## compares against, and the resolver serves it rather than rebuilding.
rigRegistry(){ ## -- one row a live run, the registry dated with the store's own stamp
	local rigRow rigRun rigFile rigStamp
	rigFile="$rigWs/.local/agents/spawned-sessions.registry"
	: > "$rigFile"
	for rigRow in "$rigWs/.local/agents/spawned"/*/*.spawn.md ; do
		[ -f "$rigRow" ] || continue
		grep -q '^status: spawn-started$' "$rigRow" || continue
		rigRun="${rigRow##*/}" ; rigRun="${rigRun%.spawn.md}"
		printf '%s %s none rig magic-librarian spawn-started 0 %s - - rig 2026-11-25_00:00_+0000 - rig,_duty running - -\n' "$rigRun" "$rigRun" "$rigRun" >> "$rigFile"
	done
	type AgentsToolsStartedRecords > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.StartedRecords.decl.include"
	rigStamp="" ; AgentsSpawnedStoreStampInto rigStamp "$rigWs" || rigStamp=""
	[ -z "$rigStamp" ] || touch -t "$( LC_ALL=C date -r "$rigStamp" +%Y%m%d%H%M.%S 2> /dev/null )" "$rigFile" 2> /dev/null
	return 0
}
rigPace(){ ## [limit ms] -- the pace line
	rigRegistry
	if [ -n "${1:-}" ] ; then MDAT_TOOL_PACE_MS="$1" AgentsToolsScheduleFlagsPaceText ; else unset MDAT_TOOL_PACE_MS ; AgentsToolsScheduleFlagsPaceText ; fi
}

## The measure is kept for MDAT_TOOL_PACE_CACHE_SECONDS in the product, and these rows read it fresh each time; the cache has its own rows below,
## and they take the measure as the schedule pass does, with agentsSchedulePassNow set.
export MDAT_TOOL_PACE_CACHE_SECONDS=0
## A rate floor of 0 keeps the light-load verdict out of these rows: a few calls in the window are never a light load here, and that verdict has its own check (AgentsSchedulePaceVerdictCheck).
export MDAT_TOOL_PACE_RATE_PER_MINUTE=0
echo "-- the pace --"
rigAssert "no run wrote a call: no live run, and that is no reason to hold the one start a pass" "$( rigPace )" "pace: no live run made a call in 5 minutes -- a duty start is allowed, one a pass"
rigCalls r1 1000 2000
rigAssert "two calls are too few to judge: a duty start is allowed" "$( rigPace | grep -c 'too few to judge, a duty start is allowed' )" "1"
rigCalls r1 1000 2000 3000 8000 9000
rigAssert "five calls, 1 2 3 8 9 s of machinery: the median is 3 s, under the 4 s limit, a start is allowed; dur_ms, ten times it, is not what is read" "$( rigPace )" "pace: 3.0s machinery a call, 5 calls in 5 minutes -- under 4s, a duty start is allowed"
rigAssert "the same median against a limit of 2 s is over it: a start is held" "$( rigPace 2000 )" "pace: 3.0s machinery a call, 5 calls in 5 minutes -- over 2s, a duty start is held"
rigCallsEnded r9 9000 9000 9000
rigAssert "a run that ended does not count, however fresh its file: still 5 calls" "$( rigPace | LC_ALL=C sed 's/.*, \([0-9]*\) calls.*/\1/' )" "5"
rigCallsOld r8 9000 9000 9000
rigAssert "calls older than the window do not count, whatever their file's age: still 5 calls" "$( rigPace | LC_ALL=C sed 's/.*, \([0-9]*\) calls.*/\1/' )" "5"
rm -rf "$rigWs/.local/agents/spawned/r9" "$rigWs/.local/agents/spawned/r8"
rigAssert "a median equal to the limit is held, as the rule says at or over" "$( rigPace 3000 | grep -c 'a duty start is held' )" "1"
rigCalls r1 7000 8000 9000
rigAssert "a median of 8 s is over the 4 s gate: held" "$( rigPace | grep -c -- '-- over 4s, a duty start is held' )" "1"
rigCalls r2 9000 9000 9000
rigAssert "the calls of every live run count, two runs together: six calls" "$( rigPace | LC_ALL=C sed 's/.*, \([0-9]*\) calls.*/\1/' )" "6"
rigAssert "AgentsToolsScheduleFlagsPaceAllows is true under the limit and false over it" "$( rigCalls r1 1000 1000 1000 ; rm -rf "$rigWs/.local/agents/spawned/r2" ; AgentsToolsScheduleFlagsPaceAllows && echo yes || echo no ):$( rigCalls r1 9000 9000 9000 ; AgentsToolsScheduleFlagsPaceAllows && echo yes || echo no )" "yes:no"

echo "-- the measure is kept, not walked for on every call --"
rm -rf "$rigWs/.local/agents/spawned/r1" "$rigWs/.local/agents/spawned/r2" "$rigWs/.local/agents/schedule/pace.measure"
rigCalls r1 1000 2000 3000 8000 9000
rigKeptTaken="$( agentsSchedulePassNow="$( date +%s )" MDAT_TOOL_PACE_CACHE_SECONDS=60 AgentsToolsScheduleFlagsPaceText )"
rigCalls r1 9000 9000 9000 9000 9000 9000 9000 9000
rigKeptAgain="$( agentsSchedulePassNow="$( date +%s )" MDAT_TOOL_PACE_CACHE_SECONDS=60 AgentsToolsScheduleFlagsPaceText )"
rigAssert "the first call takes the measure: five calls, a median of 3 s" "$rigKeptTaken" "pace: 3.0s machinery a call, 5 calls in 5 minutes -- under 4s, a duty start is allowed"
rigAssert "a call within the TTL reads the kept measure and not the new calls" "$rigKeptAgain" "$rigKeptTaken"
rigAssert "the kept measure is a file of one line, the epoch, the window, the median and the count" "$( awk 'END { print NR ":" NF ; }' "$rigWs/.local/agents/schedule/pace.measure" )" "1:4"
rigAssert "a TTL of 0 takes the measure again and sees the new calls" "$( MDAT_TOOL_PACE_CACHE_SECONDS=0 AgentsToolsScheduleFlagsPaceText | LC_ALL=C sed 's/.*, \([0-9]*\) calls.*/\1/' )" "8"
rm -f "$rigWs/.local/agents/schedule/pace.measure"
rigAssert "with the kept file gone, the next pass call takes the measure at once" "$( agentsSchedulePassNow="$( date +%s )" MDAT_TOOL_PACE_CACHE_SECONDS=60 AgentsToolsScheduleFlagsPaceText | LC_ALL=C sed 's/.*, \([0-9]*\) calls.*/\1/' )" "8"
rm -f "$rigWs/.local/agents/schedule/pace.measure"
rigOutside="$( MDAT_TOOL_PACE_CACHE_SECONDS=60 AgentsToolsScheduleFlagsPaceText )"
rigAssert "a call outside the pass measures nothing: it reads no pace and keeps no file" "$rigOutside:$( [ -e "$rigWs/.local/agents/schedule/pace.measure" ] && echo kept || echo none )" "pace: not read -- a duty start is allowed:none"
rm -rf "$rigWs/.local/agents/spawned/r1" "$rigWs/.local/agents/schedule/pace.measure"

echo "-- who holds a duty --"
AgentsToolsTeamRegistryReferenceOnly(){ return 1 ; }
## A member's directory holds its armed skill, `<member>.armed.md`, once the member is set up. A directory without one is a member
## the grants made a directory for and nobody set up, and the spawn refuses it, so the schedule starts no duty for it.
rigMembers="$rigTmp/members"
for rigMember in magic-developer magic-coordinator keeper-myx keeper-nrt partner-nrt-ndxs partner-nrt-camunda warden-x client-nrt magic-team human-owner ; do
	mkdir -p "$rigMembers/$rigMember" && : > "$rigMembers/$rigMember/$rigMember.armed.md"
done
for rigMember in magic-developer magic-coordinator keeper-myx keeper-nrt ; do
	rigAssert "$rigMember holds a duty" "$( AgentsToolsScheduleMemberFlagsStanding "$rigMember" "$rigMembers/$rigMember" && echo yes || echo no )" "yes"
done
for rigMember in partner-nrt-ndxs partner-nrt-camunda warden-x client-nrt magic-team human-owner ; do
	rigAssert "$rigMember holds none" "$( AgentsToolsScheduleMemberFlagsStanding "$rigMember" "$rigMembers/$rigMember" && echo yes || echo no )" "no"
done
mkdir -p "$rigMembers/keeper-orch"
printf '# keeper-orch\n\nAuto-created access-grant directory. Standing, not scratch.\n' > "$rigMembers/keeper-orch/MAGIC.md"
rigAssert "a keeper directory with no armed skill, one the grants made, holds none" "$( AgentsToolsScheduleMemberFlagsStanding keeper-orch "$rigMembers/keeper-orch" && echo yes || echo no )" "no"
rigAssert "a keeper named in no directory at all holds none" "$( AgentsToolsScheduleMemberFlagsStanding keeper-orch "$rigMembers/absent" && echo yes || echo no )" "no"
AgentsToolsTeamRegistryReferenceOnly(){ return 0 ; }
rigAssert "a member whose skill says reference-only holds none either" "$( AgentsToolsScheduleMemberFlagsStanding magic-developer "$rigMembers/magic-developer" && echo yes || echo no )" "no"

echo "-- the member flag key --"
rigAssert "vacation of client-nrt" "$( AgentsToolsScheduleFlags vacation client-nrt )" "MDAT_SCHEDULE_VACATION_CLIENT_NRT"
rigAssert "overtime of magic-developer" "$( AgentsToolsScheduleFlags overtime magic-developer )" "MDAT_SCHEDULE_OVERTIME_MAGIC_DEVELOPER"
rigAssert "a member's flag reads nothing where none is set" "$( AgentsToolsScheduleMemberFlagsMemberFlag vacation client-nrt 1800000000 )" ""

export MMDAPP="$rigReal"
if [ "$rigFails" -ne 0 ] ; then echo "⛔ SCHEDULE PACE AND STANDING CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1 ; fi
echo "SCHEDULE_PACE_AND_STANDING: OK ($rigPasses assertions, offline)"
