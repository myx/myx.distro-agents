#!/usr/bin/env bash
## Behavioural check that a wait's floor is the routine's (`wait-sources:`), never the member's. It runs the real Wait over a fake Slack. Held:
##   1. A SESSION WITH NO ROUTINE waits on its own sources alone: no dms:, mentions:, wake:, tagged: or inquiries: of its member, no
##      team conversation, no call to Slack, and no owed block, though its member owes a reply.
##   2. A COWORKING SESSION, whose routine declares no wait source, names its chat source and no member-wide source.
##   2a. A SESSION WHOSE ROUTINE DECLARES ONLY ITS OWN INQUIRIES names inquiries: of its member and none of dms:, mentions:, wake: or tagged:.
##   2b. A SESSION WHOSE ROUTINE DECLARES NONE, AND WHOSE KIND ROUTINE DECLARES INQUIRIES, names the inherited inquiries: alone.
##   3. A WORK-DUTY SESSION names each source its routine declares, and prints the owed block. Held before the change and after it, and
##      the control that the rig's routine is found, so the absences of row 2 are its routine's.
##   4. THE FLOOR STARTS NO PROCESS TO READ A ROUTINE'S `wait-sources:`: a shim first on PATH notes each awk, sed or grep given a routine file.
## Red before the change: every session's floor held dms:, mentions: and wake: of its member, a session with no own thread watched the
## two team conversations, and every wait opened with the member's owed replies.
## Red where the floor reads the key through a process: 4 counts an awk a wait.
## Offline: a Slack-shaped fake curl is first on PATH, every workspace is a folder of the rig's own, and no model CLI is started.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigFixtures="${rigHere%/sh-lib}/sh-test/check-fixtures"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="rig-member"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigTool" ] || rigRefuse "the team tooling is not at the origin this workspace resolves: $rigTool"
. "$rigFixtures/rig-temp.include.sh" || exit 1
. "$rigFixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitFloorByRoutineCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/skills/$rigMember"
printf '%s\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf -- '---\ntype: routine\nexecutors: %s\nwait-sources: inquiries:{{team-member}} tagged:{{team-member}} mentions:{{team-member}} dms:{{team-member}} wake:{{team-member}}\n---\n\n# rig work-duty\n' "$rigMember" \
	> "$rigTmp/skills/$rigMember/$rigMember.work-duty.routine.md"
printf -- '---\ntype: routine\nexecutors: %s\n---\n\n# rig coworking\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.coworking.routine.md"
printf -- '---\ntype: routine\nexecutors: %s\nwait-sources: inquiries:{{team-member}}\n---\n\n# rig inquiries reader\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.inbox-reader.routine.md"
## The kind routine of `coworking`, which a routine naming that kind inherits its `wait-sources:` from.
mkdir -p "$rigTmp/skills/magic-team"
printf 'magic-team\n' > "$rigTmp/skills/magic-team/magic-team.basic.md"
printf -- '---\ntype: routine\nexecutors: %s\nwait-sources: inquiries:{{team-member}}\n---\n\n# rig kind routine\n' "$rigMember" > "$rigTmp/skills/magic-team/magic-team.coworking.routine.md"
printf -- '---\ntype: routine\nexecutors: %s\nrequires-session-kind: coworking\n---\n\n# rig kinded\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.kinded.routine.md"
cp "$rigFixtures/wait-own-post-replies.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
## THE SHIM: an awk, sed or grep given a routine file is one line of routine-reads, then the real tool runs.
for rigShim in awk sed grep ; do
	rigReal="$( command -v "$rigShim" )" || rigRefuse "no $rigShim on PATH to hand the calls to"
	printf '#!/bin/sh\nfor rigArg in "$@" ; do case "$rigArg" in *.routine.md) printf "%%s %%s\\n" %s "$*" >> "%s/routine-reads" ; break ;; esac ; done\nexec "%s" "$@"\n' "$rigShim" "$rigTmp" "$rigReal" > "$rigTmp/bin/$rigShim"
	chmod +x "$rigTmp/bin/$rigShim"
done
rigKeyReads(){ ## -- how many processes the last wait gave a routine file to read its `wait-sources:`
	awk '/want=wait-sources/ { wantCount++ ; } END { print wantCount + 0 ; }' "$rigTmp/routine-reads" 2> /dev/null
}

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigDir="" rigSession="" rigOut="" rigWs=""
rigScene(){ ## scenario name, routine file name (empty for none)
	rigDir="$rigTmp/$1" rigSession="rig-sess-$1" rigWs="$rigDir/ws"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/sessions/$rigSession" "$rigWs/.local/agents/schedule/owed" "$rigDir/data"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=DRIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-RIG\n' > "$rigWs/.local/.agents/$rigMember.agent.env"
	## One reply the member has owed for an hour and more, a message that names it by handle (the owed rule), so a wait that prints the owed block shows it.
	printf '%s\tslack:CRIGXXX01:1700000001.000001\tURIGOTHER\tRIG-OWED an old question for @%s\n' "$(( $( date +%s ) - 7200 ))" "$rigMember" > "$rigWs/.local/agents/schedule/owed/$rigMember"
	: > "$rigDir/api.log"
	if [ -n "${2:-}" ] ; then
		printf -- '---\nspawn-id: %s\nsession-id: %s\nowner: %s\nroutine: %s\nstatus: spawn-started\n---\n' "$rigSession" "$rigSession" "$rigMember" "$2" \
			| rigOwnerSpawnPut "$rigSession" || rigRefuse "the spawn record of $rigSession could not be written"
	fi
}
rigWait(){ ## output basename
	local waitPid waitWatch
	rigOut="$rigDir/$1.out"
	: > "$rigTmp/routine-reads"
	env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_WAIT_POLL_SECONDS -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_CONVERSATION_THREADS -u MDAT_TEAM_MEMBER \
		"PATH=$rigTmp/bin:$PATH" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigDir/data" "MDAT_SKILLSET_ROOT=$rigTmp/skills" "MDAT_SESSION_ID=$rigSession" \
		MDAT_WAIT_POLL_SECONDS=1 MDAT_WAIT_SETTLE_SECONDS=1 MDAT_WAIT_REMIND=off MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off \
		"$rigTool" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "$rigSession" --wait-timeout 3 > "$rigOut" 2> "$rigDir/$1.err" &
	waitPid=$!
	( waitLeft=60 ; while [ "$waitLeft" -gt 0 ] ; do kill -0 "$waitPid" 2> /dev/null || exit 0 ; sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
	  printf 'rig: the wait did not return within 60s, and was killed\n' >> "$rigDir/$1.err" ; kill -TERM "$waitPid" 2> /dev/null ; sleep 2 ; kill -KILL "$waitPid" 2> /dev/null ) &
	waitWatch=$!
	wait "$waitPid" 2> /dev/null
	## The watcher ends by itself within a second of the wait: a kill would leave its sleep running past this check.
	wait "$waitWatch" 2> /dev/null || :
	grep -q -E '^WAIT-RESULT: ' "$rigOut" || rigRefuse "the wait gave no result: $( head -3 "$rigDir/$1.err" )"
}
## The sources the wait says it read, one a line, from its own filters line.
rigSources(){ sed -n 's/^# filters: sources=\(.*\) floors=.*$/\1/p' "$rigOut" | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep . ; }
rigHasSource(){ ## exact source -- yes or no
	rigSources | grep -q -x -F -- "$1" && printf yes || printf no
}
rigMemberWide(){ ## -- the member-wide sources the wait named, space-separated, or none
	local wideList=""
	wideList="$( rigSources | LC_ALL=C grep -E "^(dms|mentions|wake|tagged|inquiries):$rigMember\$" | LC_ALL=C tr '\n' ' ' )"
	printf '%s' "${wideList:-none}"
}

echo "-- 1. a session with no routine waits on its own sources alone --"
rigScene noroutine ""
rigWait noroutine
rigAssert "it names no dms:, mentions:, wake:, tagged: or inquiries: of its member" "$( rigMemberWide )" none
rigAssert "it watches no team conversation" "$( rigHasSource slack:magic-team ):$( rigHasSource slack:human-owner )" "no:no"
rigAssert "it makes no call to Slack" "$( LC_ALL=C grep -c . "$rigDir/api.log" | LC_ALL=C tr -d ' ' )" 0
rigAssert "it prints no owed block, though the member owes a reply" "$( grep -c '^OWED REPLIES:' "$rigOut" | LC_ALL=C tr -d ' ' )" 0
rigAssert "control: it holds its own chat source" "$( rigHasSource "chat:$rigSession" )" yes

echo "-- 2. a coworking session names its chat source and no member-wide source --"
rigScene coworking "$rigMember.coworking.routine.md"
rigWait coworking
rigAssert "it names its chat source" "$( rigHasSource "chat:$rigSession" )" yes
rigAssert "and no member-wide source" "$( rigMemberWide )" none

echo "-- 2a. a session whose routine declares only its own inquiries names that alone --"
rigScene inboxonly "$rigMember.inbox-reader.routine.md"
rigWait inboxonly
rigAssert "it names inquiries:$rigMember and no other member-wide source" "$( rigMemberWide )" "inquiries:$rigMember "

echo "-- 2b. a session whose routine declares none names what its kind routine declares --"
rigScene kinded "$rigMember.kinded.routine.md"
rigWait kinded
rigAssert "it names the inherited inquiries:$rigMember and no other member-wide source" "$( rigMemberWide )" "inquiries:$rigMember "
rigAssert "no process read a routine's wait-sources: for it" "$( rigKeyReads )" 0

echo "-- 3. a work-duty session names what its routine declares, and prints the owed block --"
rigScene workduty "$rigMember.work-duty.routine.md"
rigWait workduty
for rigWay in dms mentions wake tagged inquiries ; do
	rigAssert "it names $rigWay:$rigMember" "$( rigHasSource "$rigWay:$rigMember" )" yes
done
rigAssert "it prints the owed block" "$( grep -c '^OWED REPLIES:' "$rigOut" | LC_ALL=C tr -d ' ' )" 1
echo "-- 4. the floor starts no process to read a routine's wait-sources: --"
rigAssert "no process read the routine's wait-sources: for the work-duty wait" "$( rigKeyReads )" 0
printf 'processes given a routine file in the work-duty wait: %s\n' "$( awk '/[.]routine[.]md/ { routineCount++ ; } END { print routineCount + 0 ; }' "$rigTmp/routine-reads" )"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT FLOOR BY ROUTINE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_FLOOR_BY_ROUTINE: OK (%d assertions, offline)\n' "$rigPassCount"
