#!/usr/bin/env bash
## The end of a duty, learning and the failing configuration check of the schedule's main loop, split off AgentsScheduleLoopCheck so each half fits the runner's own 900-second limit. Behavioural check on the schedule's three steps of the main loop (sh-lib/session/AgentsTools.DispatcherSchedule.decl.include, taken at each iteration of --intern-main-loop after its configuration check): the real loop (--one) and the real spawner run, as in AgentsSessionControlMainLoopCheck; the console, curl, date and every setting are this rig's own, and every tooling call goes through one `env -i` whose child refuses to start unless MMDAPP and MDAT_DATA_ROOT sit under this rig's tree and PATH holds no agent CLI.
## Held: the autorun (a due runs-at routine is started once a day and says so in one line, a successor waits until its predecessor completed that day, a routine of any member is asked, one whose executors are any member is not started); work duty by the flags (one work-duty session for a member with something to work on during worktime, none for a member with nothing, for human-owner or for an oncall member; magic-coordinator also during emergency and overtime); the end of a duty (a run out of its flags, with no input and idle for more than an hour, is told DISMISSED in its session thread at its next idle point, once; a demand that comes later starts nothing until the flag allows again); a member that is not eligible costs no Slack read;
## learning (a session that ended since the last look gets one inquiry into magic-librarian's inbox, once; none with learning off, for a session of the first look or for a session whose only member is magic-librarian; a session finishing by its verdict alone is learned on the next pass, and a sync that changes no review item runs no look). Offline, rig tree only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigRealTemplate in "$MDLT_ORIGIN/myx/myx.distro-agents"/sh-lib/*/spawn-brief.document.format.md ; do break ; done
[ -x "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: dispatcher not found -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigRealTemplate" ] || { echo "⛔ ERROR: the brief template is not in the package: $rigRealTemplate -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || { echo "⛔ ERROR: the rig's process helper is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || { echo "⛔ ERROR: the rig's fixture that ends control threads is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsScheduleLoopEndCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigStarted=""
## A detached session of the rig may still write into the tree for a moment after it is signalled: the removal is tried again, for ten seconds, before it says what it could not remove.
rigRemoveTree(){
	local removeLeft=10
	while [ "$removeLeft" -gt 0 ] ; do
		chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp" 2> /dev/null
		[ -e "$rigTmp" ] || return 0
		sleep 1 ; removeLeft=$(( removeLeft - 1 ))
	done
	rm -rf -- "$rigTmp"
}
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigProcSignalWithChildren KILL $rigStarted ; rigRemoveTree' EXIT
trap 'exit 1' INT TERM
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-schedule-loop.include.sh" || { echo "⛔ ERROR: the schedule rig fixture is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
rigScheduleSetup 4
## A failed start is ended by its session's control thread; at the production default this check waits five minutes for the start whose end it does not measure.
printf 'SESSION_CONTROL_CLOSING_SECONDS=2\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
## Monday 2026-10-19 in Etc/GMT-3: 13:00 (worktime), 18:00 (after it).
rigMon13=1792404000
rigAt "$rigMon13"
rigFinished(){ ## session, member, status
	mkdir -p "$rigSp/$1"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\nstart-context: spawned\nhost: %s\nworkspace: rigws\nowner: %s\nstatus: %s\nstarted-at: 2026-10-19 08:00 +0300\nresolved-at: 2026-10-19 08:30 +0300\n---\n\n# Spawn session: %s\n' "$1" "$1" "$rigHost" "$2" "$3" "$1" > "$rigSp/$1/$1.spawn.md"
}
## Learning is on from the start, and a session has ended before the loop first looks.
printf 'MDAT_SCHEDULE_LEARNING=on\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigFinished rig-hist-${rigTag}hist keeper-rig-05 spawn-succeeded

echo "-- the work-duty routine itself --"
rigDutyFile="$MDLT_ORIGIN/myx/myx.distro-agents/skillset/magic-team/magic-team/magic-team.work-duty.routine.md"
rigAssert "it is a standalone routine that declares the work-duty scan, never runs by itself, and ends its steps with idle-wait" "$( grep -c -x -e 'requires-session-kind: standalone' -e 'input-scan-def: work-duty --session-id {{session-id}}' -e 'runs-at: none' "$rigDutyFile" ):$( grep -c -F -e 'idle-wait' "$rigDutyFile" | LC_ALL=C sed -e 's/^[1-9][0-9]*$/named/' )" "3:named"
rigAssert "and the routine contract is met: the validator has no row for it" "$( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigDir/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh" --skillset-validate-routine "$rigDutyFile" 2>&1 < /dev/null | LC_ALL=C grep -c -E '^[^ ]+:[0-9]+: ' || : )" "0"

echo "-- the autorun --"
rigOneRun first ; rigWaitStarts
rigAssert "a routine due at 09:00 daily, asked at 13:00 Monday, is started through the spawner: one line says so" "$( rigSaid first 'autorun: started keeper-rig-01.auto.routine.md' )" "1"
rigAssert "...and a spawn record of that routine stands, owned by its executor" "$( rigRecordsOf keeper-rig-01.auto.routine.md ):$( grep -l -x 'owner: keeper-rig-01' $( grep -l -x 'routine: keeper-rig-01.auto.routine.md' "$rigSp"/*/*.spawn.md ) | wc -l | LC_ALL=C tr -d ' ' )" "1:1"
rigAssert "its successor, which follows it, waits quietly: not started, and no line of it" "$( rigRecordsOf keeper-rig-01.chain.routine.md ):$( rigSaid first 'keeper-rig-01.chain' )" "0:0"
rigAssert "a routine whose executors are any member is not started, and not complained of" "$( rigRecordsOf keeper-rig-02.anyone.routine.md ):$( rigSaid first 'keeper-rig-02.anyone' )" "0:0"
rigAssert "the configuration check of the loop ran before the schedule's lines" "$( [ "$( LC_ALL=C grep -n -F 'configuration check passed' "$rigDir/first.err" | sed -n 1p | LC_ALL=C cut -d: -f1 )" -lt "$( LC_ALL=C grep -n -F 'autorun: started' "$rigDir/first.err" | sed -n 1p | LC_ALL=C cut -d: -f1 )" ] && printf before )" "before"
## The predecessor completed: the record the spawner made is closed as a well-ended run, today.
for rigRecord in $( grep -l -x 'routine: keeper-rig-01.auto.routine.md' "$rigSp"/*/*.spawn.md ) ; do
	LC_ALL=C sed -i.bak -e 's/^status: .*/status: spawn-succeeded/' -e '/^resolved-at: /d' "$rigRecord" && rm -f "$rigRecord.bak"
	awk '{ print ; } /^started-at: / { sub( /^started-at: /, "" ) ; print "resolved-at: " $0 ; }' "$rigRecord" > "$rigRecord.next" && mv -f "$rigRecord.next" "$rigRecord"
done
rigAt $(( rigMon13 + 60 ))
rigOneRun second ; rigWaitStarts
rigAssert "the next iteration starts the successor, now that its predecessor completed today" "$( rigSaid second 'autorun: started keeper-rig-01.chain.routine.md' ):$( rigRecordsOf keeper-rig-01.chain.routine.md )" "1:1"
rigAssert "and starts the first one no more: it ran today" "$( rigRecordsOf keeper-rig-01.auto.routine.md ):$( rigSaid second 'autorun: started keeper-rig-01.auto.routine.md' )" "1:0"

echo "-- work duty by the flags --"
rigAt $(( rigMon13 + 120 ))
rigItem keeper-rig-02 ; rigItem keeper-rig-03
## The schedule starts one duty a pass (the human-owner's rule), so the two duties are started by two passes, a second apart on the rig's clock.
rigOneRun duty1 ; rigWaitStarts
rigAt $(( rigMon13 + 121 ))
rigOneRun duty1b ; rigWaitStarts
rigAssert "worktime, and an item in the inbox: the duty of keeper-rig-02 and of keeper-rig-03 is started, one a pass" "$(( $( rigSaid duty1 'work-duty: started the duty of keeper-rig-02' ) + $( rigSaid duty1b 'work-duty: started the duty of keeper-rig-02' ) )):$(( $( rigSaid duty1 'work-duty: started the duty of keeper-rig-03' ) + $( rigSaid duty1b 'work-duty: started the duty of keeper-rig-03' ) ))" "1:1"
rigAssert "each is a session of the work-duty routine owned by that member: one each, and none for a member with nothing to work on" "$( rigDutyCount keeper-rig-02 ):$( rigDutyCount keeper-rig-03 ):$( rigDutyCount keeper-rig-04 )" "1:1:0"
rigItem oncall-rig ; rigItem human-owner
rigAssert "an oncall member and human-owner get none, whatever is in their inbox: no line of them" "$( rigDutyCount oncall-rig ):$( rigDutyCount human-owner ):$( rigSaid duty1 'oncall-rig' ):$( rigSaid duty1 'human-owner' )" "0:0:0:0"
echo "-- the end of a duty --"
## The duty of keeper-rig-02 as a live run in a Wait, and that of keeper-rig-03 as one at work.
rigLive keeper-rig-02 idle ; rigSpawn02="$rigLiveSpawn" ; rigLive keeper-rig-03 working ; rigSpawn03="$rigLiveSpawn"
rigAt 1792422000
rigOneRun end1
## Out of worktime only the coordinator runs: another member's duty is told to go at once, whatever input it still has, unless a person called it; the run at work is told too and takes DISMISSED at its next Wait, as every dismissal is taken.
rigAssert "worktime is over: each member's duty is told to go at once, the run in its Wait and the run at work, with DISMISSED in each session thread (the lifetime is AgentsDutyLifetimeCheck's)" "$( rigSaid end1 "work-duty: $rigSpawn02 of keeper-rig-02 is told to go" ):$( rigSaid end1 "work-duty: $rigSpawn03 of keeper-rig-03 is told to go" ):$( grep -l -F DISMISSED "$rigScn"/post.* 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' )" "1:1:2"
rm -f "$rigData/inboxes/keeper-rig-02/incoming/note-20261019T0900Z-rig-work.md"
rigOneRun end2
rigOneRun end2b
rigAssert "the runs already told are not told twice" "$( rigSaid end2 'is told to go' ):$( rigSaid end2b 'is told to go' ):$( grep -l -F DISMISSED "$rigScn"/post.* 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' )" "0:0:2"
printf '2026-10-19T10:05:00Z wait going idle\n' >> "$rigStores/$rigSpawn03/milestones"
printf '1 1 tool Wait\n' > "$rigStores/$rigSpawn03/activity"
rm -f "$rigData/inboxes/keeper-rig-03/incoming/note-20261019T0900Z-rig-work.md"
rigOneRun end3
rigAssert "...nor at the idle point of the run that was at work" "$( rigSaid end3 'is told to go' ):$( grep -l -F DISMISSED "$rigScn"/post.* 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' )" "0:2"
rigItem keeper-rig-04
rigTagsBefore="$( cksum < "$rigWs/.local/agents/schedule/team-channel" )"
rigOneRun end4
rigAssert "the demand of a member outside its flag starts nothing: the duty of keeper-rig-04 is not started" "$( rigStartsOf keeper-rig-04 ):$( rigSaid end4 'the duty of keeper-rig-04' )" "0:0"
rigAssert "...and costs no read of the team channel: no member is eligible, so its record is as it was" "$( cksum < "$rigWs/.local/agents/schedule/team-channel" )" "$rigTagsBefore"
rigItem magic-coordinator
rigOneRun end5 ; rigWaitStarts
rigAssert "out of worktime the coordinator alone runs: with an item for it, its duty is started" "$( rigSaid end5 'work-duty: started the duty of magic-coordinator' )" "1"
rigDispatch --override-flag overtime
rigOneRun end6 ; rigWaitStarts
rigAssert "with overtime, no second start: its duty is on already" "$( rigSaid end6 'work-duty: started the duty of magic-coordinator' )" "0"
rigAssert "...and it is the coordinator's own duty routine, which the others have none of" "$( rigRecordsOf magic-coordinator.work-duty.routine.md ):$( rigRecordsOf magic-team.work-duty.routine.md | awk '{ print ( $1 > 0 ) ? "team-duties-too" : "none" ; }' )" "1:team-duties-too"
## The day after, the holds of the evening's failed starts have ended on the rig's clock, so the coordinator's duty may take the first pass's one start: the demand is answered by one of two passes, a second apart.
rigAt $(( rigMon13 + 86400 ))
rigOneRun back1 ; rigWaitStarts
rigAt $(( rigMon13 + 86401 ))
rigOneRun back1b ; rigWaitStarts
rigAssert "worktime again: the demand of keeper-rig-04 is answered" "$(( $( rigSaid back1 'work-duty: started the duty of keeper-rig-04' ) + $( rigSaid back1b 'work-duty: started the duty of keeper-rig-04' ) ))" "1"

echo "-- learning --"
rigAssert "learning was on at the first look, and the session that had ended before it is history: marked, no inquiry (the sessions the loop started itself ended since, and have theirs)" "$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-hist-${rigTag}hist.md" 2> /dev/null | grep -c . || : ):$( [ -e "$rigWs/.local/agents/schedule/learned/rig-hist-${rigTag}hist" ] && printf marked )" "0:marked"
## Each rig session has a name of its own, so its learning inquiry's title shares too few words with another's to be taken for the same subject, never appended to an open one (--upsert-inbox-inquiry); only a session with something to learn from is analysed (a reflection filed from it, or a learn mark on it), and each ended session below has the mark, so what decides is the learning flag and the members of the session.
rigLearnMark(){ ## session -- the learn mark on that session
	mkdir -p "$rigWs/.local/agents/sessions/$1" && : > "$rigWs/.local/agents/sessions/$1/learn"
}
rigFinished rig-new-${rigTag}new keeper-rig-06 spawn-succeeded ; rigLearnMark rig-new-${rigTag}new
rigFinished rig-lib-${rigTag}lib magic-librarian spawn-succeeded ; rigLearnMark rig-lib-${rigTag}lib
rigOneRun learnA
rigAssert "a session that ended since, learning on: one inquiry into magic-librarian's inbox, and a line says so" "$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-new-${rigTag}new.md" 2> /dev/null | grep -c . || : ):$( rigSaid learnA "learning: session rig-new-${rigTag}new ended: one inquiry to magic-librarian" )" "1:1"
rigAssert "the inquiry names the session and holds the words of the template" "$( grep -l -F "rig-new-${rigTag}new" "$rigData"/inboxes/magic-librarian/incoming/inquiry-*-learning-rig-new-* | wc -l | LC_ALL=C tr -d ' ' ):$( grep -q 'retro' "$rigData"/inboxes/magic-librarian/incoming/inquiry-*-learning-rig-new-* && printf words )" "1:words"
rigAssert "a session whose only member is magic-librarian gets none" "$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-lib-${rigTag}lib.md" 2> /dev/null | grep -c . || : )" "0"
rigDispatch --override-flag --no learning
rigFinished rig-off-${rigTag}off keeper-rig-07 spawn-succeeded ; rigLearnMark rig-off-${rigTag}off
rigOneRun learnB
rigAssert "the next iteration sends no second one for the first, and none for a session that ended with learning off" "$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-new-${rigTag}new.md" 2> /dev/null | grep -c . || : ):$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-off-${rigTag}off.md" 2> /dev/null | grep -c . || : )" "1:0"
rigDispatch --override-flag learning
rigOneRun learnC
rigAssert "...and none later, when learning is on again" "$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-new-${rigTag}new.md" 2> /dev/null | grep -c . || : ):$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-off-${rigTag}off.md" 2> /dev/null | grep -c . || : )" "1:0"
## A session that ends while none starts is learned within one pass: its record, open at one look, is closed in place and the next pass, a minute on, looks again, its started list moved.
rigFinished rig-end-${rigTag}end keeper-rig-08 spawn-started ; rigLearnMark rig-end-${rigTag}end
rigOneRun learnD
rigFinished rig-end-${rigTag}end keeper-rig-08 spawn-succeeded
rigAt $(( rigMon13 + 86400 + 60 ))
rigOneRun learnE
rigAssert "a session closed in place while no other starts is learned by the next pass: one inquiry" "$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-end-${rigTag}end.md" 2> /dev/null | grep -c . || : )" "1"
## A session that finishes by a verdict alone is learned on the next pass: its run ended and handed back, so it awaits review at one look; the verdict takes the park mark away (placed where the session store names it) and moves the handback item out of the board's review state, and nothing else changes.
rigFinished rig-park-${rigTag}park keeper-rig-09 spawn-succeeded ; rigLearnMark rig-park-${rigTag}park
rigOwnerStore AgentsToolsSessionStorePaths rigParkMark "rig-park-${rigTag}park" parked && : > "$rigParkMark" || { echo "⛔ ERROR: could not place the park mark -- refusing to report a result" >&2 ; exit 1 ; }
printf -- '---\ntype: task\nowner: keeper-rig-09\n---\n\n# rig handback\n' | rigOwnerBoardPut review task-20261019T0900Z-rig-park-handback.md || { echo "⛔ ERROR: could not put the handback item in review -- refusing to report a result" >&2 ; exit 1 ; }
rigAt $(( rigMon13 + 86400 + 120 ))
rigOneRun learnF
rigAssert "a session parked for its verdict is not learned while it waits" "$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-park-${rigTag}park.md" 2> /dev/null | grep -c . || : )" "0"
sleep 1
( rigOwnerStoreFns && . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SpawnProxyClose.decl.include > /dev/null 2>&1 && AgentsToolsSpawnProxyParkClear "$rigSp/rig-park-${rigTag}park/rig-park-${rigTag}park.spawn.md" ) || { echo "⛔ ERROR: could not clear the park mark -- refusing to report a result" >&2 ; exit 1 ; }
rigOwnerBoardMove review processed task-20261019T0900Z-rig-park-handback.md || { echo "⛔ ERROR: could not move the handback item out of review -- refusing to report a result" >&2 ; exit 1 ; }
rigAt $(( rigMon13 + 86400 + 180 ))
rigOneRun learnG
rigAssert "a session that finishes by its verdict alone is learned on the next pass: one inquiry" "$( find "$rigData/inboxes/magic-librarian/incoming" -name "*-learning-rig-park-${rigTag}park.md" 2> /dev/null | grep -c . || : )" "1"
## A sync that changes no review runs no look: a team-data sync moves the review folder's own clock with every item as it was, and a look writes what it saw to learned/.started, so a pass that skips it leaves that file alone.
rigOwnerBoardWrite review task-20261019T0901Z-rig-standing-review.md -- '---\ntype: task\nowner: keeper-rig-09\n---\n\n# rig review\n' || { echo "⛔ ERROR: could not put a standing review item -- refusing to report a result" >&2 ; exit 1 ; }
rigAt $(( rigMon13 + 86400 + 240 ))
rigOneRun learnH
type AgentsToolsFileMtime > /dev/null 2>&1 || . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.FileMtime.decl.include
AgentsToolsFileMtime rigSeenBefore "$rigWs/.local/agents/schedule/learned/.started" || { echo "⛔ ERROR: the time of $rigWs/.local/agents/schedule/learned/.started could not be read -- refusing to report a result" >&2 ; exit 1 ; }
sleep 1
: > "$rigData/board/review/.rig-sync" && rm -f "$rigData/board/review/.rig-sync"
rigAt $(( rigMon13 + 86400 + 300 ))
rigOneRun learnI
AgentsToolsFileMtime rigSeenAfter "$rigWs/.local/agents/schedule/learned/.started" || { echo "⛔ ERROR: the time of $rigWs/.local/agents/schedule/learned/.started could not be read -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "a sync-style touch of the review folder, with no review changed, runs no look" "$rigSeenAfter" "$rigSeenBefore"

echo "-- a failing configuration check starts nothing --"
## Two days on, the autorun of keeper-rig-01.auto is due again; without any Slack token the check fails, and the iteration fails with it.
rigAt $(( rigMon13 + 2 * 86400 ))
cp "$rigWs/.local/.agents/magic-team.agent.env" "$rigDir/team.env.kept" ; cp "$rigWs/.local/.agents/magic-coordinator.agent.env" "$rigDir/coord.env.kept"
LC_ALL=C sed -i.bak -e '/^SLACK_BOT_TOKEN=/d' "$rigWs/.local/.agents/magic-team.agent.env" && rm -f "$rigWs/.local/.agents/magic-team.agent.env.bak"
LC_ALL=C sed -i.bak -e '/^SLACK_USER_TOKEN=/d' "$rigWs/.local/.agents/magic-coordinator.agent.env" && rm -f "$rigWs/.local/.agents/magic-coordinator.agent.env.bak"
rm -f "$rigWs/.local/agents/main-loop.config-check.last"
rigWaitStarts
rigAutoBefore="$( rigRecordsOf keeper-rig-01.auto.routine.md )" ; rigDutyBefore="$( rigDutyCount keeper-rig-04 )"
rigItem keeper-rig-04
rigOneRun nocheck ; rigWaitStarts
rigAssert "the iteration fails and says why, and says that the schedule's starts are skipped" "$rigOneRc:$( rigSaid nocheck 'configuration check FAILED' ):$( rigSaid nocheck "the schedule's starts are skipped" )" "1:1:1"
rigAssert "nothing was started: the routine that is due, and the duty of a member with work to do" "$( rigSaid nocheck 'autorun: started' ):$( rigSaid nocheck 'work-duty: started' ):$( rigRecordsOf keeper-rig-01.auto.routine.md ):$( rigDutyCount keeper-rig-04 )" "0:0:$rigAutoBefore:$rigDutyBefore"
cp "$rigDir/team.env.kept" "$rigWs/.local/.agents/magic-team.agent.env" ; cp "$rigDir/coord.env.kept" "$rigWs/.local/.agents/magic-coordinator.agent.env"
## Every start fails in this rig (no agent CLI) and holds its key for ten minutes on the rig's clock, so the clock runs eleven minutes on, past any hold, and the hold ends as the pass reads it.
rigAt $(( rigMon13 + 2 * 86400 + 660 ))
rigOneRun withcheck ; rigWaitStarts
rigAssert "once the check passes the very next iteration starts what is due" "$rigOneRc:$( rigSaid withcheck 'configuration check passed' ):$( rigSaid withcheck 'autorun: started keeper-rig-01.auto.routine.md' )" "0:1:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SCHEDULE LOOP END CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SCHEDULE_LOOP_END: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
