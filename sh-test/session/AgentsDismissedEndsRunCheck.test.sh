#!/usr/bin/env bash
## Behavioural check: a dismissal of a run that gave its handback before it ends that run.
## The handback's order to the dismissal is no reason to wait on. The dismissal takes the mark
## `dismissed.handback` beside it, the Wait's last line says to end, and the tooling ends the run.
## A run that has not handed back yet keeps waiting for it, and a dismissal addressed to another
## member changes nothing here.
## Offline: a Slack-shaped fake curl answers the served calls, another replays canned model
## rounds, the skillset is a fixture, and the run is a stand-in process of this rig, named by an
## id no other process on the machine carries.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigMember="rig-helper"
rigLead="rig-lead"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "the harness is not at the origin this workspace resolves: $rigHarness"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-reply.include.sh" || rigRefuse "the rig's reply fixture is missing from the package"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDismissedEndsRunCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigRunPids=""
trap 'rigProcSignal KILL $rigRunPids ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/served" "$rigTmp/loop" "$rigTmp/tmp" "$rigTmp/home" "$rigTmp/skills"
for rigName in "$rigMember" "$rigLead" magic-coordinator ; do
	mkdir -p "$rigTmp/skills/$rigName"
	printf -- '---\nmaintainers: rig\n---\n%s\n' "$rigName" > "$rigTmp/skills/$rigName/$rigName.basic.md"
done
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/served/curl" || rigRefuse "the fake curl fixture of the served calls is missing from the package"
cp "$rigTest/check-fixtures/harness-arm-gate.curl.stub.sh" "$rigTmp/loop/curl" || rigRefuse "the fake curl fixture of the model loop is missing from the package"
for rigModel in claude codex ; do
	printf '#!/bin/sh\necho "%s $*" >> "%s/model-calls"\nexit 1\n' "$rigModel" "$rigTmp" > "$rigTmp/served/$rigModel"
done
chmod +x "$rigTmp/served/"* "$rigTmp/loop/"*
rigPathBase="/usr/bin:/bin"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The thread opener is older than every post the fake curl answers for, so a message is always a
## reply to something already there.
rigThread="CSESS001:1700000000.000202"
rigDismissal="1700000200.000001"
rigNo=0
rigDir="" rigSpawn="" rigRunPid=""
rigScene(){ ## scenario name, who the DISMISSED is addressed to (empty: none in the thread), handback given already (yes|no)
	rigNo=$(( rigNo + 1 ))
	rigDir="$rigTmp/$1"
	rigSpawn="rig-dismissed-$$-$rigNo-$RANDOM"
	mkdir -p "$rigDir/ws/.local/.agents" "$rigDir/ws/.local/agents/pending" "$rigDir/ws/.local/agents/spawned/rig-folder" "$rigDir/data" "$rigDir/ws/.local/agents/sessions/$rigSpawn"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigDir/ws/.local/.agents/magic-team.agent.env"
	printf -- '---\nspawn-id: %s\nparent-spawn-id: none\nowner: %s\nstatus: spawn-started\n---\n' "$rigSpawn" "$rigMember" > "$rigDir/ws/.local/agents/spawned/rig-folder/$rigSpawn.spawn.md"
	[ "$3" != "yes" ] || date +%s > "$rigDir/ws/.local/agents/spawned/rig-folder/handback.given"
	: > "$rigDir/curl.log"
	printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"RIG-OPENER"}%s],"has_more":false}\n' "${rigThread#*:}" \
		"${2:+,{\"ts\":\"$rigDismissal\",\"user\":\"URIGBOT01\",\"text\":\"*_${rigLead}_* @$rigLead → *_${2}_* @$2.\\nDISMISSED\",\"metadata\":{\"event_type\":\"magic_sender\",\"event_payload\":{\"sender\":\"$rigLead\"}}}}" \
		> "$rigDir/replies.${rigThread#*:}.json"
	python3 -I -B -c 'import time; time.sleep(600)' -- --session-id "$rigSpawn" > /dev/null 2>&1 &
	rigRunPid=$! ; rigRunPids="$rigRunPids $rigRunPid" ; rigProcNote "$rigRunPid" ; disown "$rigRunPid" 2> /dev/null || :
}
rigAlive(){ ## pid
	kill -0 "$1" 2> /dev/null && printf alive || printf gone
}
rigGoneWithin(){ ## pid, seconds -- waits for the process to end
	local goneLeft="$2"
	while kill -0 "$1" 2> /dev/null && [ "$goneLeft" -gt 0 ] ; do sleep 1 ; goneLeft=$(( goneLeft - 1 )) ; done
	rigAlive "$1"
}
rigCall(){ ## tool, arguments JSON, further environment words (NAME=value)... -- the spawned session's own served call
	local callTool="$1" callArgs="$2" ; shift 2
	( cd "$rigDir/ws" && printf '%s' "$callArgs" | env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u ANTHROPIC_API_KEY -u OPENAI_API_KEY -u MDAT_SESSION_ID -u MDAT_SPAWN_CALLER_WAITS \
		PATH="$rigTmp/served:$rigPathBase" RIG_SCENARIO="$rigDir" RIG_CURL_LOG="$rigDir/curl.log" MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigDir/data" \
		MDAT_SESSION_THREAD="$rigThread" MDAT_SPAWN_SESSION_ID="$rigSpawn" MDAT_SPAWN_AGENT="$rigMember" MDAT_SKILLSET_ROOT="$rigTmp/skills" "$@" \
		bash "$rigHarness" --intern-tool "$callTool" > "$rigDir/tool.out" 2> "$rigDir/tool.err" )
}
rigFirst(){ LC_ALL=C sed -n '1p' "$rigDir/tool.out" ; }
rigLast(){ LC_ALL=C grep . "$rigDir/tool.out" | LC_ALL=C tail -n 1 ; }
rigHas(){ ## fixed text -- how many lines of the result hold it
	LC_ALL=C grep -c -F -- "$1" "$rigDir/tool.out"
}
rigMark(){ ## what the session's store keeps of its dismissal
	local markDir="$rigDir/ws/.local/agents/sessions/$rigSpawn"
	printf '%s|%s' "$( cat "$markDir/dismissed" 2> /dev/null )" "$( [ -e "$markDir/dismissed.handback" ] && printf handback || printf none )"
}
rigSaid(){ ## file, fixed text -- how many of its lines hold it, 0 where there is no such file
	local saidCount
	saidCount="$( LC_ALL=C grep -c -F -- "$2" "$1" 2> /dev/null )" || :
	printf '%s' "${saidCount:-0}"
}
rigEndedLine='the tooling ends this run: it was dismissed, its handback is given, and it did not end by itself'
rigWait='{"sources":"slack:session-current","since_utime":"1700000100","timeout":3}'
rigNextBack='NEXT: you are dismissed -- give your handback if you have not, then end your run'
rigNextEnd='NEXT: you are dismissed and your handback is given -- end your run now, and call nothing more'

echo "-- a run that gave its handback before the dismissal: the dismissal ends it --"
rigScene handedBack "$rigMember" yes
[ "$( PATH="$rigTmp/served:$rigPathBase" command -v curl )" = "$rigTmp/served/curl" ] || rigRefuse "the fake curl is not first on the rig's PATH"
[ "$( rigAlive "$rigRunPid" )" = "alive" ] || rigRefuse "the rig's stand-in run did not start, so no ending could be measured"
rigCall Wait "$rigWait"
[ "$( rigFirst )" = "WAIT-RESULT: DISMISSED" ] || rigRefuse "the Wait never returned the dismissal, so nothing below would be measured: $( rigFirst ) $( head -2 "$rigDir/tool.err" | LC_ALL=C tr '\n' ' ' )"
rigAssert "the dismissal is kept, with the handback that was already given" "$( rigMark )" "$rigDismissal | URIGBOT01|handback"
rigAssert "and its last line says to end, not to hand back again"       "$( rigLast )" "$rigNextEnd"
rigAssert "the tooling ends the run"                                    "$( rigGoneWithin "$rigRunPid" 20 )" gone
rigAssert "and its log says who ended it, and why"                      "$( rigSaid "$rigDir/ws/.local/agents/sessions/$rigSpawn/session.log" "$rigEndedLine" )" 1

echo "-- a run that has not handed back yet: the dismissal keeps waiting for its handback --"
rigScene notHandedBack "$rigMember" no
rigCall Wait "$rigWait"
rigAssert "the dismissal is kept, and no handback is claimed for it"    "$( rigMark )" "$rigDismissal | URIGBOT01|none"
rigAssert "its last line says to give the handback and then end"        "$( rigLast )" "$rigNextBack"
sleep 4
rigAssert "and the run lives, to give its handback"                     "$( rigAlive "$rigRunPid" )" alive

echo "-- a handback given, and the DISMISSED addressed to another member: nothing here ends --"
rigScene otherMember "$rigLead" yes
rigCall Wait "$rigWait"
rigAssert "the message is returned, and no dismissal is kept"           "$( rigFirst ):$( rigMark )" "WAIT-RESULT: RECEIVED:|none"
sleep 4
rigAssert "and the run lives on"                                        "$( rigAlive "$rigRunPid" )" alive

printf '%s\n' "----"
if [ "$rigFailCount" -ne 0 ] ; then
	printf 'DISMISSED_ENDS_RUN: FAILED (%d of %d assertions, offline, rig tree only)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))"
	exit 1
fi
printf 'DISMISSED_ENDS_RUN: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
