#!/usr/bin/env bash
## Behavioural check on the schedule's end of a run, run rather than read: the schedule include and the end notice of this
## package, with the hard-way kill and the notice's post counted, so no signal is sent and no post leaves the rig.
##   1. A FINISHED IDLE RUN ENDS WHOEVER STARTED IT: with holding on, a run whose record names `for-member: user-rig`, its
##      list done and its activity tool Wait, is told to go, as ruled. The control is one item still pending: it stays.
##   2. A FINISHED RUN IS NOT REPORTED AS KILLED: a stale dismissal marker beside a record that has ended leaves the hard-way
##      kill uncalled, writes no killed-by mark, and takes the stale marker away.
##   3. A SECOND PASS OVER AN ENDED RUN TELLS NOTHING: the same pass again calls no kill and writes no second notice.
##   4. ONE END IS TOLD ONCE: an end notice posted on a record leaves `end-told`, and a second call posts nothing.
## Offline: the kill and the dismissal are counters, the CheckList sits where the session store locates it.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the schedule include is not in this tree: sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsScheduleManualRunEndCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
rigHome="$rigTmp/home"
rigSkills="$rigTmp/skills"
mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/agents/schedule/dismissed" "$rigWs/.local/.agents" "$rigHome" "$rigSkills" "$rigData"
export MDAT_STARTED_RECORDS_SECONDS=0 MDAT_DUTY_RECORDS_SECONDS=0 MDAT_ROUTINE_RECORDS_SECONDS=0
printf 'MDAT_SCHEDULE_HOLDING=on\n' > "$rigWs/.local/.agents/magic-team.agent.env"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}

## THE DECISION, ASKED OF THE REAL FUNCTIONS. The hard-way kill is a counter; whether the run was told to go is the
## schedule's own dismissal marker beside its record, which the rule itself writes. The dismissal block is the real one,
## so no counter hides what the run was really told.
rigAsk(){ ## record, mode (idle|dismiss) -- the hard-way kill count, and whether the dismissal marker stands
	env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		RIG_SAID="$rigTmp/said" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig MDSC_CMD=check bash -c '
			set +e
			. "$1" > /dev/null 2>&1
			AgentsToolsManagerSessionKill(){ printf "KILLED\n" >> "$RIG_SAID" ; return 0 ; }
			: > "$RIG_SAID"
			case "$2" in
				idle) AgentsToolsDispatcherScheduleIdleNoWorkEnd "$3" > /dev/null 2>&1 ;;
				dismiss) AgentsToolsDispatcherScheduleDismiss "$3" "test: stale dismissal" > /dev/null 2>&1 ;;
			esac
		' rig "$rigInclude" "$2" "$1" 2> /dev/null
	rigAskSpawn="${1##*/}" ; rigAskSpawn="${rigAskSpawn%.spawn.md}"
	printf '%s %s\n' "$( grep -c -x KILLED "$rigTmp/said" 2> /dev/null || : )" "$( [ -e "$rigWs/.local/agents/schedule/dismissed/$rigAskSpawn" ] && printf marked || printf unmarked )"
}

rigRecord(){ ## run, parent-spawn-id, for-member (may be empty), status -- the run's own record, placed where the session store keeps it
	local recordFor=""
	[ -z "$3" ] || recordFor="for-member: $3"$'\n'
	mkdir -p "$rigWs/.local/agents/spawned/$1"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: %s\nstart-context: spawned\nowner: member-rig-idle\nroutine: magic-team.epic-build.routine.md\n%sstatus: %s\nsession-thread: CRIG00001:1760000000.000001\n---\n\n# Spawn session\n' \
		"$1" "$1" "$2" "$recordFor" "$4" > "$rigWs/.local/agents/spawned/$1/$1.spawn.md"
	printf '%s\n' "$rigWs/.local/agents/spawned/$1/$1.spawn.md"
}
rigList(){ ## run -- the run's own CheckList, placed by the session store's own locator
	local listFile=""
	env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig bash -c '
			set +e
			. "$1" > /dev/null 2>&1
			AgentsSessionChecklistFileInto listFile "$2" member-rig-idle && printf "%s\n" "$listFile"
		' rig "$rigPackage/sh-lib/session/AgentsTools.CheckListSeed.decl.include" "$1" 2> /dev/null
}
rigWaiting(){ ## run, list lines... -- the run's list and its activity at tool Wait
	local listFile
	listFile="$( rigList "$1" )"
	[ -n "$listFile" ] || rigRefuse "the session store placed no CheckList for $1, so nothing below would be measured"
	printf -- '%s' "$2" > "$listFile"
	mkdir -p "$rigWs/.local/agents/sessions/$1"
	printf '1 1 tool Wait\n' > "$rigWs/.local/agents/sessions/$1/activity"
}
rigStaleMark(){ ## run -- the schedule's dismissal marker, aged past the kill bound
	: > "$rigWs/.local/agents/schedule/dismissed/$1"
	touch -t "$( date -r "$(( $( date +%s ) - 1200 ))" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$(( $( date +%s ) - 1200 ))" +%Y%m%d%H%M.%S )" "$rigWs/.local/agents/schedule/dismissed/$1"
}

echo "-- 1. a finished idle run ends whoever started it --"
rigManual="$( rigRecord rig-run-manual rig-parent-1 user-rig spawn-started )"
rigWaiting rig-run-manual '- [x] the work it was given
- [x] the report it gave
'
rigAssert "holding on, a person's run whose list is done and which waits: it is marked to go, as ruled, and not killed" \
	"$( rigAsk "$rigManual" idle )" "0 marked"
rigTold="$( rigRecord rig-run-told none "" spawn-started )"
rigWaiting rig-run-told '- [x] the work it was given
- [ ] the item it still owes
'
rigAssert "CONTROL: one item still pending: it stays" \
	"$( rigAsk "$rigTold" idle )" "0 unmarked"

echo "-- 2. a run that finished is not reported as killed --"
rigDone="$( rigRecord rig-run-done rig-parent-1 user-rig spawn-succeeded )"
rigStaleMark rig-run-done
rigAssert "a stale dismissal marker beside a finished record: the hard-way kill is not called" \
	"$( rigAsk "$rigDone" dismiss | LC_ALL=C cut -d' ' -f1 )" "0"
rigAssert "and no killed-by mark is written on its record" \
	"$( grep -c '^killed-by:' "$rigDone" )" "0"
rigAssert "and the stale marker is taken away, so the next pass finds nothing to repeat" \
	"$( [ -e "$rigWs/.local/agents/schedule/dismissed/rig-run-done" ] && printf kept || printf gone )" "gone"

echo "-- 3. a second pass over an ended run tells nothing --"
rigEnded="$( rigRecord rig-run-ended rig-parent-1 "" spawn-ended-without-close )"
printf 'killed-by: schedule\nkilled-at: 2026-12-19 22:09 +0200\n' >> "$rigEnded"
rigStaleMark rig-run-ended
rigAsk "$rigEnded" dismiss > /dev/null
rigAssert "a second pass over the ended record: the hard-way kill is not called again" \
	"$( rigAsk "$rigEnded" dismiss | LC_ALL=C cut -d' ' -f1 )" "0"

echo "-- 4. one end is told once --"
## The posting function is a counter: the end notice's own decision is what is measured, and no post leaves the rig.
rigOnce="$( rigRecord rig-run-once rig-parent-1 "" spawn-ended-without-close )"
rigTold2="$( env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
	RIG_SAID="$rigTmp/said" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig MDSC_CMD=check bash -c '
		set +e
		. "$1" > /dev/null 2>&1
		. "$2" > /dev/null 2>&1
		AgentsToolsSpawnProxyNotices(){ printf "POSTED\n" >> "$RIG_SAID" ; agentsSpawnProxyNoticePosted=yes ; return 0 ; }
		: > "$RIG_SAID"
		AgentsToolsSpawnProxyNoticesEndNotice "$3" missing > /dev/null
		printf "SAID1=%s " "$agentsSpawnProxyEndNoticeSaid"
		AgentsToolsSpawnProxyNoticesEndNotice "$3" missing > /dev/null
		printf "SAID2=%s\n" "$agentsSpawnProxyEndNoticeSaid"
	' rig "$rigPackage/sh-lib/spawn/AgentsTools.SpawnSandbox.decl.include" "$rigPackage/sh-lib/spawn/AgentsTools.SpawnProxyNoticesEndNotice.decl.include" "$rigOnce" 2> /dev/null )"
rigAssert "the end notice is posted once, and the second call tells nothing" \
	"$rigTold2 $( grep -c -x POSTED "$rigTmp/said" 2> /dev/null || : )" "SAID1=posted SAID2=none 1"
rigAssert "and the record keeps the end-told mark" \
	"$( grep -c '^end-told:' "$rigOnce" )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCHEDULE MANUAL RUN END CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SCHEDULE_MANUAL_RUN_END: OK (%d assertions, offline)\n' "$rigPassCount"
