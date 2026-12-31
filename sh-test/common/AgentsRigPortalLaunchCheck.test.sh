#!/usr/bin/env bash
## AgentsRigPortalLaunchCheck -- a session started from the rig portal, and the coordinator brought into it, run on a scratch rig: the prompt, whose name the start carries, the answer, and what is refused with nothing started.
## A stand-in console records what it is given and a fake curl answers Slack; no real CLI is started. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTest="$rigPackage/sh-test"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigTest/check-fixtures/rig-processes.include.sh" || exit 1
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || exit 1
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalLaunchCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws" ; rigSkills="$rigWs/.local/agents/members" ; rigSc="$rigTmp/sc"
trap ': > "$rigSc/release" ; rigProcSignalKept KILL "$rigSc"/began.* ; rigControlThreadsEnd "$rigTmp" ; chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp" 2> /dev/null || { sleep 3 ; rm -rf -- "$rigTmp" ; }' EXIT
mkdir -p "$rigTmp/bin" "$rigSc" "$rigTmp/data/board" "$rigTmp/home/.agents/magic-team" "$rigWs/.local/.agents" "$rigSkills/magic-team" "$rigSkills/magic-coordinator" "$rigSkills/keeper-x" "$rigSkills/keeper-y" "$rigSkills/keeper-ref" || exit 1
cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the fake curl could not be placed"
cp "$rigTest/check-fixtures/manager-spawn-member.console.stub.sh" "$rigWs/DistroAgentsConsole.sh" && chmod +x "$rigWs/DistroAgentsConsole.sh" || rigRefuse "the stand-in console could not be placed"
cp "$rigTest/check-fixtures/rig-processes.include.sh" "$rigSc/rig-processes.include.sh" || rigRefuse "the process helper of the stand-in console could not be placed"
for rigName in magic-team magic-coordinator keeper-x keeper-y keeper-ref ; do
	printf -- '---\nname: %s\nstatus: %s\ninvocation_mode: auto\n---\n\n# %s\n' "$rigName" "$( [ "$rigName" = keeper-ref ] && echo reference-only || echo active )" "$rigName" > "$rigSkills/$rigName/SKILL.md"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigName/$rigName.basic.md"
	printf '# rig armed\n' > "$rigSkills/$rigName/$rigName.armed.md"
done
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\ninvitees: magic-team\nrequires-session-kind: coworking\n---\n# rig coworking routine fixture\n' > "$rigSkills/magic-team/magic-team.coworking.routine.md"
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig standalone routine fixture\n' > "$rigSkills/magic-team/magic-team.standalone.routine.md"
printf -- '---\nexecutors: magic-team\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\nreports-to: none\nreview-by: none\n---\n# rig work-duty routine fixture\n' > "$rigSkills/magic-team/magic-team.work-duty.routine.md"
printf '%s\t%s\tsource-symlink\tmyx/pkg/skillset/%s\t%s\n' keeper-x "$rigWs" keeper-x "$rigSkills/keeper-x" keeper-y "$rigWs" keeper-y "$rigSkills/keeper-y" magic-coordinator "$rigWs" magic-coordinator "$rigSkills/magic-coordinator" > "$rigTmp/home/.agents/magic-team/members.registry"
printf 'ws\t%s\n' "$rigWs" > "$rigTmp/home/.agents/magic-team/directories.registry"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_NORMAL=rig-cli\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
cd "$rigWs" || exit 1

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
## The answer is taken through a pipe, as the service takes it, while the stand-in console is still running.
rigLaunch(){ ## member, goal
	rigAct "$( python3 -c 'import json, sys; print(json.dumps({"action": "launch", "member": sys.argv[1], "goal": sys.argv[2]}))' "$1" "$2" )"
}
rigAct(){ ## the arguments of the act, as JSON, another command than `execute-action` or nothing
	rigStatus=0
	rigAnswer="$( printf '{"person": {"account": "ada", "tier": "tier-owner"}, "role": "", "arguments": %s}\n' "$1" \
		| env -i MDAT_SCHEDULE_THREAD=off MDAT_COMMS_READER=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
			MDAT_DATA_ROOT="$rigTmp/data" RIG_SCENARIO="$rigSc" RIG_RUN=120 bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" "${2:-execute-action}" 2> "$rigTmp/err" )" || rigStatus=$?
}
rigStarted(){ ls "$rigWs/.local/agents/spawned" 2> /dev/null | grep -c . || : ; }
rigHeader(){ ## header of the record of the run started
	LC_ALL=C awk -v wantHeader="$1" '$0 == "---" { if ( ++dashCount > 1 ) { exit ; } next ; } index( $0, wantHeader ": " ) == 1 { print substr( $0, length( wantHeader ) + 3 ) ; exit ; }' "$rigWs/.local/agents/spawned/$rigId/$rigId.spawn.md" 2> /dev/null
}

rigLaunch nobody-here "Light the hall"
rigAssert "a member nobody has is refused, and nothing is started" "$rigStatus $( grep -c 'no such team member: nobody-here' "$rigTmp/err" ) $( rigStarted )" "1 1 0"
rigLaunch keeper-ref "Light the hall"
rigAssert "a member that is a record only is refused, and nothing is started" "$rigStatus $( rigStarted )" "1 0"
rigLaunch "../keeper-x" "Light the hall"
rigAssert "a name that is no name of a member is refused" "$rigStatus $( tail -n 1 "$rigTmp/err" ) $( rigStarted )" "1 no such member 0"
rigLaunch "--kind" "Light the hall"
rigAssert "an option is no member" "$rigStatus $( tail -n 1 "$rigTmp/err" ) $( rigStarted )" "1 no such member 0"
rigLaunch keeper-x $' \n '
rigAssert "a start with nothing to do is refused" "$rigStatus $( tail -n 1 "$rigTmp/err" ) $( rigStarted )" "1 the goal is empty 0"

rigGoal=$'Light the "hall" $(id) `id`\nand the office, 100% \\n'
rigLaunch keeper-x "$rigGoal"
rigId="$( printf '%s\n' "$rigAnswer" | python3 -c 'import json, sys; print(json.load(sys.stdin)["arguments"]["device"])' 2> /dev/null )"
rigAssert "a start answers with the session it made" "$rigStatus $( printf '%s\n' "$rigAnswer" | sed "s/${rigId:-none}/ID/" )" '0 {"command":"action-done","arguments":{"action":"launch","device":"ID"}}'
rigAssert "one run is started" "$( rigStarted )" "1"
rigLeft=30 ; while [ -n "$rigId" ] && [ ! -s "$rigSc/pid.$rigId" ] && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the answer does not wait for the run" "$( [ -s "$rigSc/pid.$rigId" ] && [ ! -e "$rigSc/done.$rigId" ] && echo running )" "running"
rigAssert "the member is given the goal, whole" "$( awk -f "$rigTest/manager/AgentsManagerSpawnMemberPrompt.awk" "$rigSc/brief.$rigId" 2> /dev/null )" "$rigGoal"
rigAssert "the record names the member, its routine and the person" "$( rigHeader owner ) $( rigHeader routine ) $( rigHeader reports-to )" "keeper-x magic-team.coworking.routine.md user-portal-ada"

rigAct "{\"device\": \"$rigId\"}" kill-plan
rigAssert "the plan of a kill names the run that works, whose own shell closes its record" "$rigStatus $rigAnswer" "0 {\"command\":\"kill-plan\",\"arguments\":{\"id\":\"$rigId\",\"runs\":[{\"run\":\"$rigId\",\"member\":\"keeper-x\",\"stays\":false}],\"questions\":[],\"records\":0}}"

rigAct '{"action": "control", "device": "s-none"}'
rigAssert "no watcher is started for a session no one has" "$rigStatus $( tail -n 1 "$rigTmp/err" )" "1 no such session"
rigControlThreadsEnd "$rigTmp"
rigAct "{\"action\": \"control\", \"device\": \"$rigId\"}"
rigAssert "the watcher of a session that works is started where it is gone" "$rigStatus $rigAnswer" '0 {"command":"action-done","arguments":{"action":"control","device":"'"$rigId"'","outcome":"started"}}'
rigAct "{\"action\": \"control\", \"device\": \"$rigId\"}"
rigAssert "a watcher that is there is not started twice" "$rigStatus $rigAnswer" '0 {"command":"action-done","arguments":{"action":"control","device":"'"$rigId"'","outcome":"alive"}}'

## the run writes its close into the rig, so the rig is removed after it
: > "$rigSc/release"
rigLeft=60 ; while [ -n "$rigId" ] && [ "$( rigHeader status )" = spawn-started ] && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the run closes by itself" "$( rigHeader status )" "spawn-succeeded"

rigControlThreadsEnd "$rigTmp"
rigAct "{\"action\": \"control\", \"device\": \"$rigId\"}"
rigAssert "a session that is over needs no watcher" "$rigStatus $rigAnswer" '0 {"command":"action-done","arguments":{"action":"control","device":"'"$rigId"'","outcome":"not-needed"}}'

rm -f "$rigSc/release"
rigAct '{"action": "join", "device": "s-none"}'
rigAssert "the coordinator is not brought into a session no one has" "$rigStatus $( tail -n 1 "$rigTmp/err" ) $( rigStarted )" "1 no such session 1"
rigFirst="$rigId"
rigAct "{\"action\": \"join\", \"device\": \"$rigFirst\"}"
rigId="$( ls "$rigWs/.local/agents/spawned" 2> /dev/null | grep -v -x -F -e "$rigFirst" | sed -n 1p )"
rigAssert "the coordinator is brought into the session, as one run more" "$rigStatus $rigAnswer $( rigStarted ) $( rigHeader owner ) $( [ "$( rigHeader session-id )" = "$rigFirst" ] && echo same )" "0  2 magic-coordinator same"
rigLeft=30 ; while [ -n "$rigId" ] && [ ! -s "$rigSc/brief.$rigId" ] && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "its task names the person and the session" "$( grep -c -F "You are joined, by user-portal-ada at the console, to the session $rigFirst" "$rigSc/brief.$rigId" 2> /dev/null )" "1"
: > "$rigSc/release"
rigLeft=60 ; while [ -n "$rigId" ] && [ "$( rigHeader status )" = spawn-started ] && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the run of the coordinator closes by itself" "$( rigHeader status )" "spawn-succeeded"

## The other kinds of a start. Each run that begins is let go at once, and is waited for before the next.
rigKind(){ ## the arguments beside the action, as JSON
	rigBefore="$( ls "$rigWs/.local/agents/spawned" 2> /dev/null )"
	rigAct "{\"action\": \"launch\", $1}"
	rigNew="$( ls "$rigWs/.local/agents/spawned" 2> /dev/null | grep -v -x -F -e "$rigBefore" || : )"
	rigDevice="$( printf '%s\n' "$rigAnswer" | python3 -c 'import json, sys; print(json.load(sys.stdin)["arguments"]["device"])' 2> /dev/null )"
}
rigKindEnds(){
	for rigId in $rigNew ; do
		rigLeft=60 ; while [ "$( rigHeader status )" = spawn-started ] && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
	done
}
rigKindSaid(){ ## of each run that began: its member, its routine and whether it is in the session that was answered
	for rigId in $rigNew ; do
		printf '%s %s %s\n' "$( rigHeader owner )" "$( rigHeader routine )" "$( [ -n "$rigDevice" ] && [ "$( rigHeader session-id )" = "$rigDevice" ] && echo same )"
	done | LC_ALL=C sort | tr '\n' ';'
}
rigKind '"kind": "together", "member": "keeper-x", "goal": "Light the hall"'
rigAssert "a kind nobody knows starts nothing" "$rigStatus $( tail -n 1 "$rigTmp/err" ) [$rigNew]" "1 no such kind of start []"
rigKind '"kind": "coworking", "member": "keeper-x", "also": "../keeper-y", "goal": "Light the hall"'
rigAssert "a second member that is no name is refused, and nobody starts" "$rigStatus $( tail -n 1 "$rigTmp/err" ) [$rigNew]" "1 no such member []"
rigKind '"kind": "coworking", "member": "keeper-x", "also": "keeper-ref", "goal": "Light the hall"'
rigAssert "a second member that is a record only stops the whole start" "$rigStatus [$rigNew]" "1 []"
rigKind '"kind": "coworking", "member": "keeper-x", "also": "keeper-y", "name": "The \"hall\" $(id)", "goal": "Light the hall"'
rigAssert "two members begin together in one session" "$rigStatus $( rigKindSaid )" "0 keeper-x magic-team.coworking.routine.md same;keeper-y magic-team.coworking.routine.md same;"
rigId="$rigDevice" ; rigAssert "the session has the name it was given, as it was typed" "$( rigHeader session-comment | sed "s/ (${rigId%%-*})$//" )" 'The "hall" $(id)'
rigKindEnds
rigKind '"kind": "standalone", "member": "keeper-x", "goal": "Light the hall"'
rigAssert "a member alone runs the routine of one that is alone" "$rigStatus $( rigKindSaid )" "0 keeper-x magic-team.standalone.routine.md same;"
rigKindEnds
rigKind '"kind": "standalone", "member": "keeper-x", "also": "keeper-y", "goal": "Light the hall"'
rigAssert "a start of one member takes no second" "$rigStatus [$rigNew]" "1 []"
rigKind '"kind": "free", "member": "keeper-x", "goal": "Light the hall"'
rigAssert "a free prompt to a member runs no routine" "$rigStatus $( rigKindSaid )" "0 keeper-x  same;"
rigKindEnds
rigKind '"kind": "work-duty", "member": "keeper-x", "goal": ""'
rigAssert "a duty needs no goal, and runs the duty routine of the member" "$rigStatus $( rigKindSaid )" "0 keeper-x magic-team.work-duty.routine.md same;"
rigKindEnds
rigKind '"kind": "standalone", "member": "keeper-x", "goal": " "'
rigAssert "any other start with nothing to do is refused" "$rigStatus $( tail -n 1 "$rigTmp/err" ) [$rigNew]" "1 the goal is empty []"
rigKind '"kind": "standalone", "member": "", "goal": "Light the hall"'
rigAssert "only a free prompt may go to nobody" "$rigStatus $( tail -n 1 "$rigTmp/err" ) [$rigNew]" "1 no such member []"
rigKind '"kind": "free", "member": "", "goal": "Light the hall"'
rigAssert "a prompt to nobody starts a plain agent: no session, and no record of a run" "$rigStatus $rigAnswer [$rigNew] $( grep -c 'bare-spawn started configured .* prompt 14 bytes' "$rigWs/.local/agents/bare-spawn.log" 2> /dev/null )" '0 {"command":"action-done","arguments":{"action":"launch","device":""}} [] 1'
rigLeft=60 ; while ! grep -q "bare-spawn ended" "$rigWs/.local/agents/bare-spawn.log" 2> /dev/null && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the plain agent ends by itself, and its log says so" "$( grep -c "bare-spawn ended" "$rigWs/.local/agents/bare-spawn.log" )" 1

echo "AgentsRigPortalLaunchCheck: $rigPasses passed, $rigFails failed"
[ "$rigFails" = 0 ]
