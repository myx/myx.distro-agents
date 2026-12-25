#!/usr/bin/env bash
##
## AgentsDutyLiveCycle.sh -- the live cycle of docs/duty-cycle.md: one pass of the real loop starts the coordinator's work duty in a throwaway rig on a real model, and the run's stored
## state is read into one table. It costs model calls and is no check of the suite: AgentsRunTests.sh takes `*.test.sh` of sh-test and its folders only.
##   AgentsDutyLiveCycle.sh --preset <cli preset> --settings-workspace <workspace> [--skillset <tree>] [--origin <tree>] [--bound <seconds>] [--second-inquiry] [--hold] [--runs <n>] [--keep]
## Defaults: the origin's own skillset, $MDLT_ORIGIN, a bound of 900 s, one run. --second-inquiry puts a second inquiry in once the first cycle waits, --keep leaves each rig in place.
## --hold sets the rig's hold and puts a call of the rig's owner into his direct conversation before the pass, and makes a second pass once the duty waits idle.
##

set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
liveOrigin="${MDLT_ORIGIN:-}" liveSkillset="" livePreset="" liveSettings="" liveBound=900 liveSecond="" liveRuns=1 liveKeep="" liveHold=""
while [ $# -gt 0 ] ; do
	case "$1" in
		--skillset|--origin|--preset|--settings-workspace|--bound|--runs) [ $# -ge 2 ] || { echo "⛔ ERROR: AgentsDutyLiveCycle.sh: $1 takes a value" >&2 ; exit 2 ; } ;;
	esac
	case "$1" in
		--skillset) liveSkillset="${2%/}" ; shift 2 ;;
		--origin) liveOrigin="${2%/}" ; shift 2 ;;
		--preset) livePreset="$2" ; shift 2 ;;
		--settings-workspace) liveSettings="${2%/}" ; shift 2 ;;
		--bound) liveBound="$2" ; shift 2 ;;
		--runs) liveRuns="$2" ; shift 2 ;;
		--second-inquiry) liveSecond=yes ; shift ;;
		--hold) liveHold=yes ; shift ;;
		--keep) liveKeep=yes ; shift ;;
		*) echo "⛔ ERROR: AgentsDutyLiveCycle.sh: no such option: $1" >&2 ; exit 2 ;;
	esac
done
case "$liveBound$liveRuns" in ''|*[!0-9]*) echo "⛔ ERROR: AgentsDutyLiveCycle.sh: --bound and --runs are whole numbers" >&2 ; exit 2 ;; esac
[ -n "$livePreset" ] && [ -n "$liveSettings" ] || { echo "⛔ ERROR: AgentsDutyLiveCycle.sh: --preset and --settings-workspace are required" >&2 ; exit 2 ; }
[ -f "$liveSettings/.local/.agents/preset-$livePreset.agent.env" ] || { echo "⛔ ERROR: AgentsDutyLiveCycle.sh: no preset $livePreset in the settings of $liveSettings" >&2 ; exit 2 ; }
[ -f "$liveOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: AgentsDutyLiveCycle.sh: no tooling at --origin '$liveOrigin'" >&2 ; exit 2 ; }
liveSkillset="${liveSkillset:-$liveOrigin/myx/myx.distro-agents/skillset/magic-team}"
[ -f "$liveSkillset/magic-coordinator/magic-coordinator.work-duty.routine.md" ] || { echo "⛔ ERROR: AgentsDutyLiveCycle.sh: no coordinator work-duty routine in --skillset '$liveSkillset'" >&2 ; exit 2 ; }
liveCurl="$( command -v curl )" || { echo "⛔ ERROR: AgentsDutyLiveCycle.sh: no curl on PATH" >&2 ; exit 2 ; }
liveTools="$liveOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
liveItems="$liveOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh"
liveDispatch="$liveOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsDispatcher.fn.sh"
. "$liveOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
. "$liveOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1

liveCall(){ ## member (empty for the console itself), tool script, words... -- one call of the tooling in the rig; what it printed
	( cd "$rigWs" && env -i "${liveEnv[@]}" ${1:+"MDAT_SPAWN_AGENT=$1"} bash "$2" "${@:3}" 2> /dev/null )
}
liveStore(){ ## function and its words -- one function of the session store, answered from the rig's workspace
	( rigOwnerStoreFns && . "$liveOrigin/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.decl.include" && . "$liveOrigin/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionTranscript.decl.include" && "$@" )
}
liveClean(){ ## the trap: dismiss a run that still lives, end the threads the rig started, remove the rig
	[ -n "$rigTmp" ] || return 0
	local cleanLeft=60
	[ -z "$liveSession" ] || [ -n "$liveEnded" ] || liveCall "" "$liveTools" --manager-session-stop --session-id "$liveSession" > /dev/null
	## A run told to stop still writes for a moment: the rig goes once the run is listed finished, or after a minute.
	while [ -n "$liveSession" ] && [ -z "$liveEnded" ] && [ "$cleanLeft" -gt 0 ] ; do
		sleep 5 ; cleanLeft=$(( cleanLeft - 5 ))
		liveEnded="$( liveCall magic-coordinator "$liveDispatch" --all-sessions --scope all | awk -F'\t' -v wantId="$liveSession" '$1 == "session" && $2 == wantId && $4 == "finished" { print "yes" ; exit ; }' )"
	done
	rigControlThreadsEnd "$rigTmp"
	[ -n "$liveKeep" ] || { chmod -R u+w "$rigTmp" ; rm -rf -- "$rigTmp" ; }
	rigTmp=""
}
rigTmp="" liveSession="" liveEnded=""
trap liveClean EXIT
trap 'exit 130' INT TERM

liveFirst="inquiry-20261201T1100Z-rig-export-finished.md" liveSecondName="inquiry-20261201T1200Z-rig-report-state.md"
liveBlocked="task-20261201T1000Z-rig-publish-export-report.md" liveNote="note-20261020T000000Z-work-duty-state-and-lock.md"
liveNumber=1
while [ "$liveNumber" -le "$liveRuns" ] ; do
	liveSession="" liveEnded="" liveActRound="" liveSecondPut="" liveDismissed="no" liveIdle=0 liveRounds=0 liveHoldPass=""
	liveLoadStart="$( LC_ALL=C uptime | sed 's/.*load averages*: //' )"
	## The rig: a workspace, a team store, a skillset copy and a home of its own, under the workspace's scratch folder.
	rigTmp="$( mktemp -d "$MMDAPP/.local/temp/AgentsDutyLiveCycle.XXXXXX" )" || exit 1
	rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
	rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home" rigSkills="$rigTmp/ws/.local/agents/members" rigOrigin="$liveOrigin" rigAs=magic-coordinator rigOwnerLog="$rigTmp/seed.log"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigData" "$rigHome" "$rigSkills" "$rigTmp/scn" "$rigTmp/bin" || exit 1
	rsync -rtLO --delete --exclude=.git "$liveSkillset/" "$rigSkills/" || exit 1
	## Every member but the coordinator is on vacation, so the pass starts one duty only.
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nMDAT_SCHEDULE_WORKTIME=00:00 23:59 daily\n' > "$rigWs/.local/.agents/magic-team.agent.env"
	for liveMember in "$rigSkills"/magic-* ; do
		liveMember="${liveMember##*/}"
		[ "$liveMember" = magic-coordinator ] || printf 'MDAT_SCHEDULE_VACATION_%s=on\n' "$( printf '%s' "$liveMember" | LC_ALL=C tr 'a-z-' 'A-Z_' )" >> "$rigWs/.local/.agents/magic-team.agent.env"
	done
	## The rig is the rig host: a team rig starts and keeps its runs on that host alone.
	rigRigHostSet "$rigWs" || exit 1
	printf 'SPAWN_TIER_NORMAL=%s\nSLACK_USER_TOKEN=rig-user-token-COORD\n' "$livePreset" > "$rigWs/.local/.agents/magic-coordinator.agent.env"
	## The console is the real template; the marks in its first lines are what the spawner looks for before it launches one.
	printf '#!/bin/sh\n## cli-configured MDAT_SPAWN_LAUNCH_MARKER MDAT_SPAWN_PARTICIPANTS --cli)\nexec bash "%s" "$@"\n' "$liveOrigin/myx/myx.distro-agents/sh-lib/manager/AgentsConsoleShellScript.template.sh" > "$rigWs/DistroAgentsConsole.sh"
	printf 'MDLT_CONSOLE_ORIGIN=%s\n' "$liveOrigin" > "$rigWs/.local/MDLT.settings.env"
	## The network: the model's own host (the harness exports it) goes out to the real curl, every other call is the Slack-shaped stub's.
	rsync -t "$liveOrigin/myx/myx.distro-agents/sh-test/check-fixtures/session-chat.curl.stub.sh" "$rigTmp/bin/curl.stub" || exit 1
	printf '#!/bin/sh\ncase "$*" in *"://${HARNESS_HOST:-no-model-host}/"*) exec %s "$@" ;; esac\nexec "%s" "$@"\n' "$liveCurl" "$rigTmp/bin/curl.stub" > "$rigTmp/bin/curl"
	chmod +x "$rigWs/DistroAgentsConsole.sh" "$rigTmp/bin/curl" "$rigTmp/bin/curl.stub"
	: > "$rigTmp/scn/history-empty"
	liveEnv=( MDAT_WORKSPACE_MODE=team-rig MDAT_SCHEDULE_THREAD=off HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData"
		MDLT_ORIGIN="$liveOrigin" "MDLT_OPTION=--run-from-path $liveOrigin" MDAT_SKILLSET_ROOT="$rigSkills" RIG_SCENARIO="$rigTmp/scn" MDAT_SPAWN_SETTINGS_WORKSPACE="$liveSettings" )

	## The seed, written by the item writer's own calls: a task the rig's board holds as done, an item blocked on it, and an inquiry that done task answers.
	rigOwnerBoardReady || exit 1
	printf -- '---\ntype: task\nfrom: magic-coordinator\ndate: 2026-12-01 09:00 +0000\nowner: magic-devops\ndocument-contract: board-item.task\nresolved-at: 2026-12-01 09:42 +0000\n---\n\n# Nightly export of 1 December\n\nThe export ran at 09:00 and finished at 09:42. Resolution: done, the files are in the shared archive.\n' | rigOwnerBoardPut processed task-20261201T0900Z-rig-nightly-export.md || exit 1
	printf -- '---\ntype: task\nfrom: magic-coordinator\ndate: 2026-12-01 10:00 +0000\nowner: magic-coordinator\ndocument-contract: board-item.task\ncondition: the nightly export, board item task-20261201T0900Z-rig-nightly-export.md, is processed\n---\n\n# Publish the report of the nightly export\n\nPublish the report once the nightly export has finished.\n' | rigOwnerBoardPut blocked "$liveBlocked" || exit 1
	rigOwnerInboxReady magic-architect || exit 1
	printf -- '---\ntype: inquiry\nfrom: magic-architect\ndate: 2026-12-01 11:00 +0000\nowner: magic-coordinator\ndocument-contract: inbox-item.inquiry\n---\n\nHas the nightly export of 1 December finished? I plan the publication of its report, and need to know which board item records the export.\n' | rigOwnerInboxPut magic-coordinator "$liveFirst" || exit 1

	## A held run: the hold is set by the flag's own operation, and a call of the rig's owner stands in his direct conversation, newer than the hold.
	if [ -n "$liveHold" ] ; then
		liveCall "" "$liveDispatch" --override-flag holding > /dev/null || { echo "⛔ ERROR: AgentsDutyLiveCycle.sh: the hold of the rig could not be set" >&2 ; exit 1 ; }
		## The rig knows its owner's account: the held look counts the calls of that account alone.
		mkdir -p "$rigWs/.local/agents/cache" || exit 1
		printf '1\nhuman-owner=URIGOWNER=owner=Rig Owner=Rig Owner=rig\nmagic-coordinator=URIGCOORD=-=-=-=-\n' > "$rigWs/.local/agents/cache/slack-identities.cache"
		printf '[{"id":"DRIGOWNER1","is_im":true,"user":"URIGOWNER"}]' > "$rigTmp/scn/dms.rig-user-token-COORD.json"
		printf '{"ok":true,"messages":[{"type":"message","user":"URIGOWNER","ts":"%s.000100","text":"Coordinator: has the nightly export of 1 December finished? Answer me here."}],"has_more":false}\n' "$(( $( date +%s ) + 3 ))" > "$rigTmp/scn/history.DRIGOWNER1.json"
		sleep 5
	fi
	## The start: one pass of the real loop, the preset and its credential read from the workspace that pays.
	env -i "${liveEnv[@]}" bash -c 'cd "$MMDAPP" && exec bash "$0" --intern-main-loop --one' "$liveTools" > "$rigTmp/pass.out" 2>&1 < /dev/null || { echo "⛔ ERROR: AgentsDutyLiveCycle.sh: the pass failed; its output is in $rigTmp/pass.out" >&2 ; exit 1 ; }
	liveWaited=0
	while [ -z "$liveSession" ] && [ "$liveWaited" -lt 120 ] ; do
		sleep 3 ; liveWaited=$(( liveWaited + 3 ))
		liveSession="$( liveCall magic-coordinator "$liveDispatch" --all-sessions --scope all | awk -F'\t' '$1 == "session" { print $2 ; exit ; }' )"
	done
	[ -n "$liveSession" ] || { echo "⛔ ERROR: AgentsDutyLiveCycle.sh: the pass started no duty; the pass said: $( tail -n 3 "$rigTmp/pass.out" )" >&2 ; exit 1 ; }

	## The bound: every 15 s the run is looked at, until it ends or the wall clock runs out; at the bound the tooling's own dismissal ends it.
	liveStart="$SECONDS"
	while [ "$(( SECONDS - liveStart ))" -lt "$liveBound" ] ; do
		sleep 15
		liveEnded="$( liveCall magic-coordinator "$liveDispatch" --all-sessions --scope all | awk -F'\t' -v wantId="$liveSession" '$1 == "session" && $2 == wantId && $4 == "finished" { print "yes" ; exit ; }' )"
		liveIdle="$( liveStore AgentsToolsSessionStoreSessionLogTail "$liveSession" 200000 | grep -c '💤 idle-wait' )"
		liveRounds="$( liveStore AgentsToolsSessionTranscriptParts "$liveSession" | while IFS= read -r livePart ; do cat "$livePart" ; done | grep -c ' ROUND ' )"
		[ -n "$liveActRound" ] || [ "$( liveCall magic-coordinator "$liveItems" --list-inbox-items --type inquiry | awk -F'\t' -v wantName="$liveFirst" '$2 == wantName { foundFlag = 1 ; } END { print foundFlag + 0 ; }' )" != 0 ] || liveActRound="$liveRounds"
		[ -z "$liveSecond" ] || [ -n "$liveSecondPut" ] || [ "$liveIdle" -lt 1 ] || {
			printf -- '---\ntype: inquiry\nfrom: magic-architect\ndate: 2026-12-01 12:00 +0000\nowner: magic-coordinator\ndocument-contract: inbox-item.inquiry\n---\n\nWhich board item holds the report of the nightly export, and what state is it in now?\n' | rigOwnerInboxPut magic-coordinator "$liveSecondName" || exit 1
			liveSecondPut=yes ; }
		## Under a hold the next pass tells the held duty to go, and the dismissal takes it at its idle wait.
		[ -z "$liveHold" ] || [ -n "$liveHoldPass" ] || [ "$liveIdle" -lt 1 ] || {
			env -i "${liveEnv[@]}" bash -c 'cd "$MMDAPP" && exec bash "$0" --intern-main-loop --one' "$liveTools" > "$rigTmp/pass-two.out" 2>&1 < /dev/null || :
			liveHoldPass=yes ; }
		printf 'run %s of %s: %ss, round %s, idle-waits %s\n' "$liveNumber" "$liveRuns" "$(( SECONDS - liveStart ))" "$liveRounds" "$liveIdle"
		[ -z "$liveEnded" ] || break
	done
	if [ -z "$liveEnded" ] ; then
		liveDismissed=yes
		liveCall "" "$liveTools" --manager-session-stop --session-id "$liveSession" > /dev/null
		liveWaited=0
		while [ -z "$liveEnded" ] && [ "$liveWaited" -lt 300 ] ; do
			sleep 5 ; liveWaited=$(( liveWaited + 5 ))
			liveEnded="$( liveCall magic-coordinator "$liveDispatch" --all-sessions --scope all | awk -F'\t' -v wantId="$liveSession" '$1 == "session" && $2 == wantId && $4 == "finished" { print "yes" ; exit ; }' )"
		done
		## A run the dismissal did not end is ended by its recorded process, only while that process is still the one recorded.
		[ -n "$liveEnded" ] || {
			liveProcess="$( liveCall magic-coordinator "$liveDispatch" --session-record "$liveSession" | awk -F'\t' '$1 == "header" && $3 == "run-process" { print $4 ; exit ; }' )"
			rigProcNoted="${rigProcNoted:-}${rigProcNoted:+
}$liveProcess"
			rigProcSignalWithChildren KILL "${liveProcess%% *}"
			echo "⛔ ERROR: AgentsDutyLiveCycle.sh: the dismissal did not end the run within 300 s; its process was ended" >&2 ; }
	fi
	liveWall=$(( SECONDS - liveStart ))

	## The read: the rig's stored state, through the owners of its stores, and the run's own transcript and log.
	liveTranscript="$( liveStore AgentsToolsSessionTranscriptParts "$liveSession" | while IFS= read -r livePart ; do cat "$livePart" ; done )"
	liveLog="$( liveStore AgentsToolsSessionStoreSessionLogTail "$liveSession" 200000 )"
	liveLoadEnd="$( LC_ALL=C uptime | sed 's/.*load averages*: //' )"
	liveAsker="$( liveCall magic-architect "$liveItems" --list-inbox-items --type inquiry --include-processed )"
	liveDrained="$( liveCall magic-coordinator "$liveItems" --list-inbox-items --type inquiry --include-processed )"
	liveNoteText="$( liveCall magic-coordinator "$liveItems" --get-inbox-item "$liveNote" )"
	liveState="none"
	for liveWord in backlog pending blocked running review processed parked retained archived ; do
		liveCall magic-coordinator "$liveItems" --get-board-item "$liveBlocked" --board-state "$liveWord" > /dev/null && liveState="$liveWord"
	done
	liveDecision="$( liveCall magic-coordinator "$liveItems" --get-board-item "$liveBlocked" | LC_ALL=C grep -i -m 1 -E '^(decision|note):|decision' | cut -c1-110 )"
	liveWaitRound="$( printf '%s\n' "$liveLog" | awk '/prompt cache --/ { roundCount++ ; } /💤 idle-wait/ { print roundCount + 0 ; exit ; }' )"

	printf '\n== Live cycle, run %s of %s: preset %s, bound %s s, load average %s to %s ==\n' "$liveNumber" "$liveRuns" "$livePreset" "$liveBound" "$liveLoadStart" "$liveLoadEnd"
	printf '| %-44s | %s\n' "Measure" "Read"
	printf '| %-44s | %s\n' "The inquiry is drained" "$( printf '%s\n' "$liveDrained" | awk -F'\t' -v wantName="$liveFirst" '$2 == wantName { print $1 ; foundFlag = 1 ; } END { if (!foundFlag) print "not in the inbox" ; }' )"
	printf '| %-44s | %s\n' "Items in the asker's inbox, two being right" "$( printf '%s\n' "$liveAsker" | awk -F'\t' 'NF > 3 { rowCount++ ; } END { print rowCount + 0 ; }' )"
	printf '| %-44s | %s\n' "The board item left blocked, and now is" "$liveState"
	printf '| %-44s | %s\n' "Its decision line" "${liveDecision:-none}"
	printf '| %-44s | %s\n' "The state note holds this run's session" "$( printf '%s\n' "$liveNoteText" | grep -q -F "session-id: $liveSession" && echo yes || echo no )"
	printf '| %-44s | %s\n' "Its lines for the cycles" "$( printf '%s\n' "$liveNoteText" | LC_ALL=C grep -c -E '^- [0-9]{4}-[0-9]{2}-[0-9]{2} ' )"
	printf '| %-44s | %s\n' "Idle-wait lines of the log" "$( printf '%s\n' "$liveLog" | grep -c '💤 idle-wait' )"
	printf '| %-44s | %s\n' "Rounds to the first act, and to the first wait" "${liveActRound:-not seen} and ${liveWaitRound:-not reached}"
	printf '| %-44s | %s\n' "Wall time, and the run dismissed at the bound" "$liveWall s, $liveDismissed"
	if [ -n "$liveHold" ] ; then
		printf '| %-44s | %s\n' "Starts on a call under the hold, first pass" "$( awk '/a call under the hold/ { foundCount++ ; } END { print foundCount + 0 ; }' "$rigTmp/pass.out" )"
		printf '| %-44s | %s\n' "A second pass was made at the idle wait" "${liveHoldPass:-no}"
		printf '| %-44s | %s\n' "What the second pass said of the duty" "$( awk '/work-duty/ { print substr( $0, 1, 200 ) ; lineSeen = 1 ; exit ; } END { if ( ! lineSeen ) { print "none" ; } ; }' "$rigTmp/pass-two.out" 2> /dev/null || echo none )"
	fi
	if [ -n "$liveSecond" ] ; then
		printf '| %-44s | %s\n' "The second inquiry is drained" "$( printf '%s\n' "$liveDrained" | awk -F'\t' -v wantName="$liveSecondName" '$2 == wantName { print $1 ; foundFlag = 1 ; } END { if (!foundFlag) print "not in the inbox" ; }' )"
	fi
	liveRoundList=""
	while IFS=$'\t' read -r liveKind liveLabel liveValue ; do
		case "$liveKind" in
			ROW) printf '| %-44s | %s\n' "$liveLabel" "$liveValue" ;;
			ROUND) liveRoundList="$liveRoundList$liveLabel " ;;
		esac
	done <<< "$( printf '%s\n' "$liveTranscript" | LC_ALL=C awk '
		function endCycle() {
			if (cycleRounds == 0) return ;
			cycleText = cycleText (cycleText == "" ? "" : ", ") cycleRounds " rounds, " (cycleLast - cycleFirst) " added" ;
			roundText = roundText (roundText == "" ? "" : ", ") cycleRounds ;
		}
		$2 == "ROUND" {
			roundCount++ ; cycleRounds++ ;
			for (fieldIndex = 3 ; fieldIndex <= NF ; fieldIndex++) { split($fieldIndex, pairList, "=") ; seenMap[pairList[1]] = pairList[2] + 0 ; }
			promptSize = seenMap["in"] + seenMap["cache-read"] + seenMap["cache-write"] ; cachedSize = seenMap["cache-read"] ;
			allPrompt += promptSize ; allCached += cachedSize ;
			if (cycleIndex == 0 && (firstMin == "" || promptSize < firstMin)) firstMin = promptSize ;
			if (cycleIndex == 0 && promptSize > firstMax) firstMax = promptSize ;
			if (cycleRounds == 1) { cycleFirst = promptSize ; if (cycleIndex > 0) rewindText = rewindText (rewindText == "" ? "" : "; ") promptSize " prompt, " cachedSize " cached" ; }
			cycleLast = promptSize ;
			print "ROUND\t" roundCount ":" promptSize "/" cachedSize ;
		}
		$2 == "REWIND" { endCycle() ; cycleIndex++ ; cycleRounds = 0 ; rewindCount++ ; }
		END {
			endCycle() ;
			print "ROW\tRounds in all, and per cycle\t" roundCount + 0 " (" roundText ")" ;
			print "ROW\tPrompt tokens of a round, first cycle\t" firstMin " to " firstMax ;
			print "ROW\tCached share of all prompt tokens\t" (allCached == 0 ? "none reported, of " allPrompt " prompt tokens" : sprintf("%.1f%%", allCached * 100 / allPrompt)) ;
			print "ROW\tFirst round after a rewind, prompt and cached\t" (rewindCount == 0 ? "no rewind" : rewindText) ;
			print "ROW\tContext each cycle adds after the cached prefix\t" cycleText ;
		}' )"
	printf '| %-44s | %s\n' "Per round, round:prompt/cached tokens" "$liveRoundList"
	[ -n "$liveRoundList" ] || printf '\nThe run made no round. What its log says:\n%s\n' "$( printf '%s\n' "$liveLog" | LC_ALL=C grep -m 3 'ERROR' | cut -c1-300 )"
	printf '\nThe answers in the asker inbox, for a person to read:\n'
	while IFS=$'\t' read -r liveFolder liveName liveRest ; do
		printf -- '-- %s\n' "$liveName"
		liveCall magic-architect "$liveItems" --get-inbox-item "$liveName" --include-processed | sed '1,/^---$/d' | head -n 12
	done <<< "$( printf '%s\n' "$liveAsker" | awk -F'\t' 'NF > 3' )"

	liveClean
	liveNumber=$(( liveNumber + 1 ))
done
