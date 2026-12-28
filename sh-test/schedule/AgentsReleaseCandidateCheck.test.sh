#!/usr/bin/env bash
## Behavioural check of the release candidate (AgentsToolsScheduleThreadReleaseKeep in the schedule pass, AgentsToolsReleaseCandidateRun in
## AgentsTools.ReleaseCandidate.decl.include, `--apply-tool release-now`): the apply tool, the duty stop and start, the report and the spawn are stubs.
##   1. nothing listed: nothing due, with no process run and nothing said, even with a request standing
##   2. a candidate seen for the first time takes that moment as its last run, and is not due
##   3. due after a worktime start has passed since the last run, not due at the last run's own moment, and due on a request
##   4. a run in flight keeps the due run from starting, and a run that died gives up its lock
##   5. `release-now` refuses an empty candidate and a word it does not take, and writes the request for a listed one
##   6. a run of an empty candidate applies, stops, starts and reports nothing
##   7. a conflict at level, or a refusal at plan, applies nothing, stops no duty, keeps the candidate and reports why
##   8. a run that succeeds: level, plan, stop, apply, start, once each in that order; the candidate is emptied and its folder kept; one report;
##      the next candidate waits for a worktime start of its own, not for the stamp of the one applied
##   9. an apply that fails after the stop starts the duties again, once, and keeps the candidate; duties that do not stop apply nothing
##  10. the stop tells a live duty to go and waits for it; the start takes the dismissal marker away so the schedule restarts the duty
## Offline: a rig workspace of this check's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsReleaseCandidateCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigWs="$rigTmp/ws" ; rigDir="$rigWs/.local/agents/release-candidate" ; rigLog="$rigTmp/events" ; rigErr="$rigTmp/stderr"
mkdir -p "$rigWs/.local/agents" || exit 1
IFS= read -r -d '' rigStubs <<'EOF' || :
. "$rigPkg/sh-lib/common/AgentsTools.FrontmatterKey.decl.include"
. "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleMemberFlags.decl.include"
. "$rigPkg/sh-lib/schedule/AgentsTools.DispatcherSchedule.decl.include" > /dev/null 2>&1
. "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThreadReleaseKeep.decl.include" ; . "$rigPkg/sh-lib/schedule/AgentsTools.ScheduleThread.decl.include" || exit 1
. "$rigPkg/sh-lib/schedule/AgentsTools.ReleaseCandidate.decl.include" || exit 1
AgentsToolsScheduleMemberFlags(){ return 0 ; }
AgentsToolsScheduleThreadReleaseSpawn(){ printf 'spawn\n' >> "$rigLog" ; }
AgentsToolsReleaseCandidateDutiesStopInto(){ printf 'stop\n' >> "$rigLog" ; printf -v "$1" '%s' "${rigStopList:-}" ; return "${rigStopRc:-0}" ; }
AgentsToolsReleaseCandidateDutiesStart(){ printf 'start %s\n' "$1" >> "$rigLog" ; }
AgentsToolsReleaseCandidateReport(){ printf 'report %s\n' "$1" >> "$rigLog" ; }
AgentsToolsReleaseCandidate(){
	printf 'tool %s\n' "$1" >> "$rigLog"
	case "$1" in
		level) printf '%s\n' "${rigLevelOut:-LEVEL: OK}" ; return "${rigLevelRc:-0}" ;;
		plan) printf '%s\n' "${rigPlanOut:-plan ok}" ; return "${rigPlanRc:-0}" ;;
		apply) printf '%s\n' "${rigApplyOut:-put in place}" ; return "${rigApplyRc:-0}" ;;
	esac
}
EOF
rigNow="$( date +%s )"
rigShell(){ ## script: the step and the run loaded, the outside calls stubbed; the stubs' answers are rig* variables of the caller
	: > "$rigLog"
	env -u MDAT_SCHEDULE_THREAD MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" rigPkg="$rigPkg" rigLog="$rigLog" rigErr="$rigErr" rigRecord="${rigRecord:-}" rigDown="${rigDown:-}" \
		rigStopList="${rigStopList:-}" rigStopRc="${rigStopRc:-0}" rigLevelOut="${rigLevelOut:-}" rigLevelRc="${rigLevelRc:-0}" \
		rigPlanOut="${rigPlanOut:-}" rigPlanRc="${rigPlanRc:-0}" rigApplyOut="${rigApplyOut:-}" rigApplyRc="${rigApplyRc:-0}" \
		bash -c "$rigStubs"$'\n'"$1" 2> /dev/null
}
rigCandidate(){ ## one marked file in a candidate that lists it
	rm -rf "$rigDir" ; mkdir -p "$rigDir/base/myx/pkg-one/skillset" "$rigDir/source/myx/pkg-one/skillset" || exit 1
	printf 'old\n' > "$rigDir/base/myx/pkg-one/skillset/a.md" ; printf 'new\n' > "$rigDir/source/myx/pkg-one/skillset/a.md"
	printf 'myx/pkg-one/skillset/a.md\n' > "$rigDir/changed-files.txt"
}
rigEvents(){ ## the log, its lines joined by a bar, each report's text left out
	local eventLine eventAll=""
	while IFS= read -r eventLine ; do
		case "$eventLine" in report\ *) eventLine=report ;; esac
		eventAll="${eventAll:+$eventAll | }$eventLine"
	done < "$rigLog"
	printf '%s' "$eventAll"
}
rigReports(){ ## the text of each report
	local reportLine reportAll=""
	while IFS= read -r reportLine ; do
		case "$reportLine" in report\ *) reportAll="${reportAll:+$reportAll | }${reportLine#report }" ;; esac
	done < "$rigLog"
	printf '%s' "$reportAll"
}
rigHas(){ ## what, text, part
	case "$2" in *"$3"*) rigAssert "$1" named named ;; *) rigAssert "$1" "[$2]" "a text holding: $3" ;; esac
}
rigStamp(){ ## the epoch a stamp holds, or bad
	case "$( cat "$1" 2> /dev/null )" in ''|*[!0-9]*) printf bad ;; *) printf epoch ;; esac
}

echo "-- 0. the subject loads --"
rigShell 'for rigName in AgentsToolsScheduleThreadReleaseKeep AgentsToolsScheduleThreadReleaseSpawn AgentsToolsReleaseCandidateRun AgentsToolsReleaseCandidateDutiesStopInto AgentsToolsReleaseCandidateDutiesStart ; do type "$rigName" > /dev/null 2>&1 || printf "missing %s\n" "$rigName" >> "$rigLog" ; done'
rigAssert "the step, the run, the stop and the start are all defined" "$( rigEvents )" ""

echo "-- 1. nothing listed: nothing due, no process, nothing said --"
rm -rf "$rigDir"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; PATH= AgentsToolsScheduleThreadReleaseKeep 2> "$rigErr"'
rigAssert "no folder: no start" "$( rigEvents )" ""
rigAssert "no folder: nothing on stderr, so no process outside the shell ran" "$( cat "$rigErr" 2> /dev/null )" ""
mkdir -p "$rigDir" ; : > "$rigDir/changed-files.txt" ; printf '1\n' > "$rigDir/release-request.stamp"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; PATH= AgentsToolsScheduleThreadReleaseKeep 2> "$rigErr"'
rigAssert "an empty list with a request standing: no start" "$( rigEvents )" ""
rigAssert "an empty list: nothing on stderr" "$( cat "$rigErr" 2> /dev/null )" ""
rigAssert "an empty list leaves the request as it was" "$( cat "$rigDir/release-request.stamp" )" "1"

echo "-- 2. first sight of a candidate --"
rigCandidate
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "no start at first sight" "$( rigEvents )" ""
rigAssert "the moment of first sight is kept as the last run" "$( cat "$rigDir/release-last.stamp" 2> /dev/null )" "$rigNow"

echo "-- 3. due after a worktime start, or on a request --"
printf '%s\n' "$(( rigNow - 8 * 86400 ))" > "$rigDir/release-last.stamp"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "a worktime start has passed since a run eight days ago: one start" "$( rigEvents )" "spawn"
printf '%s\n' "$rigNow" > "$rigDir/release-last.stamp"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "none has passed since a run at this very moment: no start in two passes" "$( rigEvents )" ""
printf '%s\n' "$rigNow" > "$rigDir/release-request.stamp"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "a request standing: one start, though no worktime start has passed" "$( rigEvents )" "spawn"
rm -f "$rigDir/release-request.stamp"

echo "-- 4. a run in flight --"
printf '%s\n' "$(( rigNow - 8 * 86400 ))" > "$rigDir/release-last.stamp"
mkdir -p "$rigDir/release-run.lock" ; printf '%s\n' "$$" > "$rigDir/release-run.lock/pid"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "a live holder of the lock: no second start" "$( rigEvents )" ""
printf '999999\n' > "$rigDir/release-run.lock/pid"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "a dead holder: the due run is started" "$( rigEvents )" "spawn"
rigAssert "a dead holder's lock is given up" "$( [ -d "$rigDir/release-run.lock" ] && echo present || echo gone )" "gone"

echo "-- 5. release-now --"
rigRelease(){ ## words: the apply tool's release-now, called as the console calls it
	env MMDAPP="$rigWs" bash -c '. "$1" ; shift ; AgentsToolsApplyTool release-now "$@"' _ "$rigPkg/sh-lib/schedule/AgentsTools.ApplyTool.decl.include" "$@" 2>&1
}
rm -rf "$rigDir" ; mkdir -p "$rigDir" ; : > "$rigDir/changed-files.txt"
rigGot="$( rigRelease )" ; rigRc=$?
rigAssert "an empty candidate is refused" "$rigRc" "1"
rigHas "the refusal names the cause" "$rigGot" "lists no change"
rigAssert "no request is written for it" "$( [ -e "$rigDir/release-request.stamp" ] && echo written || echo none )" "none"
rigCandidate
rigRc=0 ; rigRelease extra > /dev/null || rigRc=$?
rigAssert "a word it does not take is refused" "$rigRc" "1"
rigAssert "and writes no request" "$( [ -e "$rigDir/release-request.stamp" ] && echo written || echo none )" "none"
rigRc=0 ; rigRelease > /dev/null || rigRc=$?
rigAssert "a listed candidate is accepted" "$rigRc" "0"
rigAssert "the request is a stamp of the epoch" "$( rigStamp "$rigDir/release-request.stamp" )" "epoch"
printf '%s\n' "$rigNow" > "$rigDir/release-last.stamp"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "the pass starts the release the request asked for" "$( rigEvents )" "spawn"

echo "-- 6. an empty candidate --"
rm -rf "$rigDir" ; mkdir -p "$rigDir" ; : > "$rigDir/changed-files.txt" ; printf '1\n' > "$rigDir/release-request.stamp"
rigStopList="dutyA"
rigShell 'AgentsToolsReleaseCandidateRun ; printf "rc %s\n" "$?" >> "$rigLog"'
rigAssert "no tool, no stop, no start of any duty, no report" "$( rigEvents )" "rc 0"
rigAssert "the request is consumed" "$( [ -e "$rigDir/release-request.stamp" ] && echo standing || echo consumed )" "consumed"
printf '%s\n' "$(( rigNow - 8 * 86400 ))" > "$rigDir/release-last.stamp"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "an empty list a worktime start after its stamp: no process started" "$( rigEvents )" ""
unset rigStopList

echo "-- 7. a refusal applies nothing --"
rigCandidate ; printf '1\n' > "$rigDir/release-request.stamp"
rigLevelRc=1 ; rigLevelOut=$'levelled from live: myx/pkg-one/x\n🙋 WARNING: CONFLICT: live moved under a file this work changed: myx/pkg-one/skillset/a.md\nLEVEL: CONFLICT'
rigShell 'AgentsToolsReleaseCandidateRun ; printf "rc %s\n" "$?" >> "$rigLog"'
rigAssert "a conflict at level: the level alone, no stop, no start, one report" "$( rigEvents )" "tool level | report | rc 1"
rigHas "the report says it is not applied and kept" "$( rigReports )" "release candidate not applied, kept: level:"
rigHas "the report names the conflict" "$( rigReports )" "CONFLICT: live moved under a file this work changed"
rigAssert "the candidate is kept: its list" "$( cat "$rigDir/changed-files.txt" )" "myx/pkg-one/skillset/a.md"
rigAssert "the candidate is kept: its source" "$( cat "$rigDir/source/myx/pkg-one/skillset/a.md" )" "new"
rigAssert "the request is consumed by the refused run" "$( [ -e "$rigDir/release-request.stamp" ] && echo standing || echo consumed )" "consumed"
unset rigLevelRc rigLevelOut
rigPlanRc=4 ; rigPlanOut=$'MOVED, DOES NOT MERGE: myx/pkg-one/skillset/a.md\nplan: not ready'
rigShell 'AgentsToolsReleaseCandidateRun ; printf "rc %s\n" "$?" >> "$rigLog"'
rigAssert "a refusal at plan: level and plan, no stop, no start, one report" "$( rigEvents )" "tool level | tool plan | report | rc 1"
rigHas "the report names the refusal" "$( rigReports )" "release candidate not applied, kept: plan: MOVED, DOES NOT MERGE"
unset rigPlanRc rigPlanOut

echo "-- 8. a run that succeeds --"
rigCandidate ; rigStopList="dutyA"
: > "$rigDir/levelled.sums" ; : > "$rigDir/applied-steps.txt" ; : > "$rigDir/applied-at.txt"
rigShell 'AgentsToolsReleaseCandidateRun ; printf "rc %s\n" "$?" >> "$rigLog"'
rigAssert "level, plan, stop, apply, start, report, in that order, once each" "$( rigEvents )" "tool level | tool plan | stop | tool apply | start dutyA | report | rc 0"
rigAssert "the report names what was applied" "$( rigReports )" "release candidate applied: pkg-one/skillset/a.md"
rigAssert "the list is empty" "$( [ -e "$rigDir/changed-files.txt" ] && [ ! -s "$rigDir/changed-files.txt" ] && echo empty || echo "not empty" )" "empty"
rigAssert "base and source are cleared and their folders kept" "$( [ -d "$rigDir/base" ] && [ -d "$rigDir/source" ] && [ -z "$( LC_ALL=C find "$rigDir/base" -mindepth 1 -maxdepth 1 )" ] && [ -z "$( LC_ALL=C find "$rigDir/source" -mindepth 1 -maxdepth 1 )" ] && echo cleared || echo kept )" "cleared"
rigAssert "the lane's own files are gone" "$( LC_ALL=C find "$rigDir" -maxdepth 1 \( -name packages.txt -o -name apply-order.txt -o -name levelled.sums -o -name applied-steps.txt -o -name applied-at.txt \) | awk 'END { print NR ; }' )" "0"
rigAssert "the duties start once in the run" "$( grep -c '^start' "$rigLog" )" "1"
rigAssert "the last-run stamp is given back with the candidate" "$( [ -e "$rigDir/release-last.stamp" ] && echo kept || echo gone )" "gone"
[ ! -e "$rigDir/release-last.stamp" ] || printf '%s\n' "$(( rigNow - 8 * 86400 ))" > "$rigDir/release-last.stamp"
printf 'myx/pkg-one/skillset/a.md\n' > "$rigDir/changed-files.txt"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "a candidate listed a week after a release is not due at once: no start" "$( rigEvents )" ""
rigAssert "it takes its first sight as its last run, so it waits for the next worktime start" "$( cat "$rigDir/release-last.stamp" 2> /dev/null )" "$rigNow"
: > "$rigDir/changed-files.txt"
printf '%s\n' "$(( rigNow - 8 * 86400 ))" > "$rigDir/release-last.stamp"
rigShell 'agentsSchedulePassNow='"$rigNow"' ; AgentsToolsScheduleThreadReleaseKeep'
rigAssert "the emptied candidate is due no more, whatever its stamp" "$( rigEvents )" ""

echo "-- 9. an apply that fails, and duties that do not stop --"
rigCandidate ; rigStopList="dutyA" ; rigApplyRc=5 ; rigApplyOut=$'STOPPED: the rename of x failed\nNOT done: the rest'
rigShell 'AgentsToolsReleaseCandidateRun ; printf "rc %s\n" "$?" >> "$rigLog"'
rigAssert "a failed apply: the duties are started again, once, one report" "$( rigEvents )" "tool level | tool plan | stop | tool apply | start dutyA | report | rc 1"
rigHas "the report names the stop of the apply" "$( rigReports )" "release candidate not applied, kept: apply (rc 5): STOPPED: the rename of x failed"
rigAssert "the candidate is kept: its list" "$( cat "$rigDir/changed-files.txt" )" "myx/pkg-one/skillset/a.md"
unset rigApplyRc rigApplyOut
rigCandidate ; rigStopRc=1
rigShell 'AgentsToolsReleaseCandidateRun ; printf "rc %s\n" "$?" >> "$rigLog"'
rigAssert "duties that do not stop: no apply, the start once, one report" "$( rigEvents )" "tool level | tool plan | stop | start dutyA | report | rc 1"
rigHas "the report says the duties did not stop" "$( rigReports )" "the running duties did not stop in time"
unset rigStopRc rigStopList

echo "-- 10. the stop and the start --"
rigRecord="$rigTmp/dutyA.spawn.md" ; rigDown="$rigTmp/down" ; rm -f "$rigDown"
IFS= read -r -d '' rigDutyStubs <<'EOF' || :
. "$rigPkg/sh-lib/schedule/AgentsTools.ReleaseCandidate.decl.include"
AgentsToolsDispatcherScheduleStartedDutyRecords(){ printf '%s\n' "$rigRecord" ; }
AgentsToolsFrontmatterKey(){ printf 'spawn-started' ; }
AgentsToolsFrontmatterKeyInto(){ printf -v "$1" '%s' spawn-started ; }
AgentsToolsDispatcherSchedule(){ : ; }
AgentsToolsRunProcesses(){ : ; }
AgentsToolsLivenessOf(){ if [ -e "$rigDown" ] ; then printf 'gone' ; else printf 'alive' ; fi ; }
AgentsToolsDispatcherScheduleDismiss(){ printf 'dismiss %s %s\n' "${1##*/}" "$3" >> "$rigLog" ; : > "$rigDown" ; }
sleep(){ printf 'sleep %s\n' "$1" >> "$rigLog" ; }
EOF
rigShell "$rigDutyStubs"'
AgentsToolsReleaseCandidateDutiesStopInto rigTold ; printf "rc %s told %s\n" "$?" "$( printf "%s" "$rigTold" | LC_ALL=C tr "\n" "," )" >> "$rigLog"'
rigAssert "a live duty is told to go at once, its spawn id kept, and waited for" "$( rigEvents )" "dismiss dutyA.spawn.md now | sleep 20 | rc 0 told dutyA"
mkdir -p "$rigWs/.local/agents/schedule/dismissed" ; : > "$rigWs/.local/agents/schedule/dismissed/dutyA" ; : > "$rigWs/.local/agents/schedule/dismissed/dutyB"
rigShell "$rigDutyStubs"'
AgentsToolsReleaseCandidateDutiesStart "dutyA"$'"'"'\n'"'"'"dutyC"'
rigAssert "the start takes the marker of a duty the stop told to go" "$( [ -e "$rigWs/.local/agents/schedule/dismissed/dutyA" ] && echo present || echo gone )" "gone"
rigAssert "and leaves the marker of one it did not" "$( [ -e "$rigWs/.local/agents/schedule/dismissed/dutyB" ] && echo present || echo gone )" "present"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ RELEASE CANDIDATE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'RELEASE_CANDIDATE: OK (%d assertions, offline, rig workspace only)\n' "$rigPass"
