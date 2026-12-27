#!/usr/bin/env bash
## Part 2 of the spawn-session check: dispatch items, participants, the spawn limit and the handover.
## --spawn-session: roster, routine selector, partitioned runs, their agent-less parent and the limit. Offline (MAGIC.md).
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTest="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
ls "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/spawn-brief.document.format.md > /dev/null || rigRefuse "the brief template is not in the package"

## An unwaited spawn leaves a detached control thread: it is ended before the tree is removed.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMagicSpawnSessionCheckPart2 )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## A filled sandbox input/ loses its write bits, so they are restored before any removal.
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSkills="$rigTmp/skills"
rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigSkills/magic-team" \
	"$rigSkills/rig-member-a" "$rigSkills/rig-member-b" "$rigData/board"

cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

## Each member's console records its context under that member's name, so two spawns of one call keep both.
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER, takes MDAT_SPAWN_PARTICIPANTS and records the context.' \
	'## It hands back, so the proxy never retries it and overwrites the brief it recorded.' \
	'cat > "$RIG_SCENARIO/brief.$MDAT_SPAWN_AGENT"' \
	'printf "📦 PostHandback\n"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"

## basic.md is what a send validates a member by, armed.md what the brief preparer requires.
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member-a/rig-member-a.basic.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member-b/rig-member-b.basic.md"
printf '# rig armed\n' > "$rigSkills/rig-member-a/rig-member-a.armed.md"
printf '# rig armed\n' > "$rigSkills/rig-member-b/rig-member-b.armed.md"
## The default routine has real executors, so every scenario that resolves it passes its contract check.
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator, magic-librarian\ninvitees: magic-team\nrequires-session-kind: coworking\n---\n# rig coworking routine fixture\n' \
	> "$rigSkills/magic-team/magic-team.coworking.routine.md"
## A routine whose own executors is a single real member -- the no-positional-members roster case.
printf -- '---\nexecutors: rig-member-a\nmaintainers: rig-member-a\nrequires-session-kind: standalone\n---\n# rig solo routine fixture\n' \
	> "$rigSkills/rig-member-a/rig-member-a.solo.routine.md"
## A routine whose own executors is the "any member" shorthand -- refused, not spawned.
printf -- '---\nexecutors: magic-team\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig wildcard routine fixture\n' \
	> "$rigSkills/rig-member-a/rig-member-a.wildcard.routine.md"
## A routine whose own executors is prose -- refused the same way.
printf -- '---\nexecutors: the coordinator and friends\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig prose routine fixture\n' \
	> "$rigSkills/rig-member-a/rig-member-a.prose.routine.md"

rigRun(){ ## stdin content, then --spawn-session args... -- a last word RIG_CALLER_ENV runs it as magic-coordinator in session rig-caller-session
	local rigStdin="$1" rigCaller=() ; shift
	if [ "${!#}" = RIG_CALLER_ENV ] ; then
		rigCaller=( MDAT_SPAWN_AGENT=magic-coordinator MDAT_SESSION_ID=rig-caller-session )
		set -- "${@:1:$(( $# - 1 ))}"
	fi
	env -i ${rigCaller[@]+"${rigCaller[@]}"} MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TMP="$rigTmp" RIG_FN="$rigTool" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" --spawn-session "$@"
		' rig-run-wrapper "$@" <<< "$rigStdin" 2>&1
}

## Only the spawned console's write is asynchronous: waited for up to 10 seconds.
rigWaitFor(){ ## file
	local rigLeft=10
	while [ ! -s "$1" ] && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
	[ -s "$1" ]
}

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigThreadOf(){ ## session -- the thread the store's own reader answers for it, never a path this check predicts
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionStore.decl.include || exit 1
AgentsToolsSessionStore "$1"' rig "$1"
}

## Posting succeeds, so a spawn is never also blocked on Slack config.
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"

rigLeftBehind(){ printf '%s %s %s %s' "$( ls "$rigTmp" | grep -c '^brief\.' )" "$( ls "$rigWs/.local/agents/spawned" 2> /dev/null | grep -c . )" "$( find "$rigData/board" -type f 2> /dev/null | grep -c . )" "$( grep -c '^chat.postMessage ' "$rigTmp/calls" 2> /dev/null )" ; }

echo "-- two members of one call, both spawns inside one second: each has a dispatch item and a receipt of its own --"
## The clock is held: both spawns of the call read one second, and one shell makes both, so one pid.
rigRealDate="$( command -v date )" || rigRefuse "no date on PATH"
mkdir -p "$rigTmp/held"
printf '%s\n' '#!/usr/bin/env bash' \
	'case "$*" in "-u +%Y%m%dT%H%M%SZ") echo 20300101T000000Z ; exit 0 ;; esac' \
	"exec '$rigRealDate' "'"$@"' > "$rigTmp/held/date"
chmod +x "$rigTmp/held/date"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned" "$rigData/board"
mkdir -p "$rigData/board"
rm -f "$rigTmp/brief.rig-member-a" "$rigTmp/brief.rig-member-b"
rigOut="$( PATH="$rigTmp/held:$PATH" rigRun "RIG-TASK-TEXT" --routine-default rig-member-a rig-member-b )"
rigAssert "the session is started with both members"    "$( printf '%s\n' "$rigOut" | grep -c -x -F 'MEMBERS=rig-member-a rig-member-b' )" 1
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context"
rigWaitFor "$rigTmp/brief.rig-member-b" || rigRefuse "rig-member-b's own console never received a context"
rigItemsOf(){ grep -l -x -F "owner: $1" "$rigData"/board/*/dispatch-*.md 2> /dev/null | wc -l | tr -d ' ' ; } ## member -> its dispatch items, in any state
rigRecordValues(){ LC_ALL=C sed -n "s/^$1: //p" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | LC_ALL=C sort -u ; } ## header -> its values over the spawn records, each once
rigAssert "each member has a dispatch item of its own"   "$( rigItemsOf rig-member-a ):$( rigItemsOf rig-member-b )" 1:1
rigAssert "each spawn record names an item of its own"   "$( rigRecordValues spawns | wc -l | tr -d ' ' )" 2
rigAssert "and a receipt of its own"                     "$( rigRecordValues execution-receipt | wc -l | tr -d ' ' )" 2
## A name is date, word, the shell's pid and the spawn id's first part; the item's name gives its receipt.
rigNamesKept=0
for rigRecord in "$rigWs/.local/agents/spawned"/*/*.spawn.md ; do
	[ -f "$rigRecord" ] || continue
	rigSpawnId="${rigRecord##*/}" ; rigSpawnId="${rigSpawnId%.spawn.md}"
	rigReceipt="$( sed -n 's/^execution-receipt: //p' "$rigRecord" | sed -n 1p )"
	printf '%s\n' "$rigReceipt" | LC_ALL=C grep -q -E "^spawn-proxy-20300101T000000Z-[0-9]+-${rigSpawnId:0:8}\$" || continue
	[ "$( sed -n 's/^spawns: //p' "$rigRecord" | sed -n 1p )" = "dispatch-20300101T000000Z-spawn-proxy-${rigReceipt#spawn-proxy-20300101T000000Z-}" ] || continue
	rigNamesKept=$(( rigNamesKept + 1 ))
done
rigAssert "both names keep their form, and end with the first part of the spawn's own id" "$rigNamesKept" 2
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

echo "-- participants and likely needs: checked before anything starts, recorded, never started here --"
## A coworking session seats a magic-coordinator first, so the rig has one as a real skillset does.
mkdir -p "$rigSkills/magic-coordinator"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
printf '# rig armed\n' > "$rigSkills/magic-coordinator/magic-coordinator.armed.md"
rm -f "$rigTmp"/brief.*
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --participants 'rig-member-b, rig-*' --likely-permission 'Edit:/rig/proj/**' --likely-permission 'WebFetch:https://rig.example/*' --likely-tool Edit rig-member-a )"
rigPartSession="$( printf '%s\n' "$rigOut" | sed -n 's/^SESSION_ID=//p' | sed -n 1p )"
rigAssert "the session starts with the coordinator seated first and the executor; the participants are printed, each once, in the order given" \
	"$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' ):$( printf '%s\n' "$rigOut" | grep -c -x -F 'MEMBERS=magic-coordinator rig-member-a' ):$( printf '%s\n' "$rigOut" | grep -c -x -F 'PARTICIPANTS=rig-member-b rig-member-a' )" "1:1:1"
rigAssert "the session's record names the session it is, and carries every record note after both legs" \
	"$( [ -s "$rigWs/.local/agents/spawned/$rigPartSession/$rigPartSession.spawn.md" ] && printf record || printf absent ):$( grep -c -e '^participants:' -e '^likely-permissions:' -e '^likely-tools:' "$rigWs/.local/agents/spawned/$rigPartSession/$rigPartSession.spawn.md" 2> /dev/null )" "record:3"
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context"
rigWaitFor "$rigTmp/brief.magic-coordinator" || rigRefuse "magic-coordinator's own console never received a context"
sleep 2
rigAssert "a participant is not started by the spawner: only the coordinator's and the executor's consoles ran" "$( ls "$rigTmp" | grep '^brief\.' | tr '\n' ' ' )" "brief.magic-coordinator brief.rig-member-a "
## The executor's invitation: the session's own read gives who is left, and the Agent call's spawn starts the one invited.
rigInSession(){ ## stdin content, member, session id, script, its arguments... -- a call made from inside that member's run of the session
	local inStdin="$1" inMember="$2" inSession="$3" ; shift 3
	env -i MDAT_SPAWN_AGENT="$inMember" MDAT_SESSION_ID="$inSession" MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; cd "$MMDAPP" && exec bash "$@"' rig-in-session "$@" <<< "$inStdin" 2>&1
}
## The session's read lists the participant the record names and never started; the invitation itself still lands.
rigUninvited="$( rigInSession "" rig-member-a "$rigPartSession" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentExecutorTools.fn.sh" --get-uninvited-participants )"
rigAssert "the executor's read finds the participant the session names and never started: rig-member-b alone" \
	"$( printf '%s\n' "$rigUninvited" | grep -c -F 'the record of this session names no participants' ):$( printf '%s\n' "$rigUninvited" | grep -c -x -F 'rig-member-b' ):$( printf '%s\n' "$rigUninvited" | grep -c -x -F 'rig-member-a' )" "0:1:0"
rigAssert "the invitation joins the session the executor is in" \
	"$( rigInSession "RIG-INVITE-TEXT" rig-member-a "$rigPartSession" "$rigTool" --intern-op-agent-spawn-proxy rig-member-b --from-stdin --dispatch-doc:create --context Agent --calling-member rig-member-a | grep -c -x -F "SESSION_ID=$rigPartSession" )" "1"
rigWaitFor "$rigTmp/brief.rig-member-b" || :
rigAssert "the participant is started on the invitation, with the executor's text" "$( grep -c -F 'RIG-INVITE-TEXT' "$rigTmp/brief.rig-member-b" 2> /dev/null )" 1
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --participants none rig-member-a )"
rigAssert "--participants none: the session starts and prints an empty participant set" \
	"$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' ):$( printf '%s\n' "$rigOut" | grep -c -x -F 'PARTICIPANTS=' )" "1:1"
rigWaitFor "$rigTmp/brief.rig-member-a" || :
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
mkdir -p "$rigSkills/magic-rig-present" && printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-rig-present/magic-rig-present.basic.md"
printf -- '---\nmaintainers: rig\nattendance: present\n---\nrig identity\n' > "$rigSkills/rig-member-b/rig-member-b.basic.md"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --participants all-present-members rig-member-a )"
rigPresent=" $( printf '%s\n' "$rigOut" | sed -n 's/^PARTICIPANTS=//p' ) "
rigInPresent(){ ## member -- in or out of the participants printed
	case "$rigPresent" in *" $1 "*) printf in ;; *) printf out ;; esac
}
rigAssert "all-present-members: a magic-* member by default, another by its attendance: present, and not one with neither" \
	"$( rigInPresent magic-rig-present ) $( rigInPresent rig-member-b ) $( rigInPresent rig-member-a )" "in in out"
rigWaitFor "$rigTmp/brief.rig-member-a" || :
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member-b/rig-member-b.basic.md"
rm -rf "$rigSkills/magic-rig-present"
sleep 3
rigLeftBefore="$( rigLeftBehind )"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --participants 'rig-?' rig-member-a )"
sleep 3
rigAssert "a participant rig-? is a choice: refused, its candidates one a line, nobody started, nothing left" \
	"$( printf '%s\n' "$rigOut" | grep -c -F 'participant rig-? is a choice: name the one member to invite' ):$( printf '%s\n' "$rigOut" | grep -c -x -e '  rig-member-a' -e '  rig-member-b' ):$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' ):[$( rigLeftBehind )]" "1:2:0:[$rigLeftBefore]"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --participants 'rig-member-b, rig-member-no-such' rig-member-a )"
rigAssert "an unknown participant: refused, naming it, nobody started" \
	"$( printf '%s\n' "$rigOut" | grep -c -F 'participants: no such team member: rig-member-no-such' ):$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" "1:0"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --likely-permission 'no-target' rig-member-a )"
rigAssert "a likely permission that is no <tool>:<target>: refused, nobody started" \
	"$( printf '%s\n' "$rigOut" | grep -c -F "is not <tool>:<target>" ):$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" "1:0"
sleep 3
rigAssert "and none of the refusals left anything behind" "$( rigLeftBehind )" "$rigLeftBefore"
rigAssert "the syntax line names the participants and the likely needs" "$( rigRun "" --no-such-option 2>&1 | grep -c -F -- '[--participants <entry>[,<entry>...]|none] [--likely-permission <tool>:<target>]... [--likely-tool <tool>]...' )" 1

echo "-- the operation word given twice, as a served tool passes it: read once --"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
rigOut="$( rigRun "RIG-TASK-TEXT" --spawn-session --routine-default rig-member-a )"
rigAssert "is read once, and the session lands"          "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 1
sleep 3
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

echo "-- a start at the limit of runs is queued, never made, and a limit not reached starts as ever --"
## The limit is counted from the store, so the spawn-limit rig seeds a running record and its process list.
. "$rigTest/check-fixtures/spawn-limit.rig.include.sh" || rigRefuse "the rig's spawn-limit fixture is missing from the package"
## The fixture's own control-thread call reads its process list from $rigTmp/bin and its HOME from $rigTmp/home.
mkdir -p "$rigTmp/home"
rigSpawnLimitPsRig "$rigTmp/bin" || rigRefuse "the rig's own process list could not be made"
sleep 900 > /dev/null 2>&1 < /dev/null &
rigSpawnLimitStandIn=$!
trap 'kill -9 $rigSpawnLimitStandIn 2> /dev/null ; chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigSpawnLimitRecord rig-run-one "$( hostname -s 2> /dev/null || echo unknown )" spawn-started running || rigRefuse "the running run's record could not be written"
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's own records"
rm -f "$rigTmp/brief.rig-member-a"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_LIMIT=1\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigOut="$( PATH="$rigTmp/bin:$PATH" rigRun "RIG-QUEUED-TASK" --routine-default rig-member-a )"
sleep 2
rigAssert "at the limit: the start is answered as queued, with its inquiry named, and no session id" \
	"$( printf '%s\n' "$rigOut" | grep -c -x 'SPAWN_QUEUED=true' ):$( printf '%s\n' "$rigOut" | grep -c '^SPAWN_QUEUE_ITEM=inquiry-' ):$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" "1:1:0"
rigAssert "and nobody was started: the member's console never received a brief" "$( [ -e "$rigTmp/brief.rig-member-a" ] && printf started || printf none )" "none"
rigAssert "the request waits in the coordinator's inbox, with its task in it" "$( grep -l -F 'RIG-QUEUED-TASK' "$rigData/inboxes/magic-coordinator/incoming"/inquiry-*-queued-spawn-*.md 2> /dev/null | grep -c . )" "1"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_LIMIT=2\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigOut="$( PATH="$rigTmp/bin:$PATH" rigRun "RIG-TASK-TEXT" --routine-default rig-member-a )"
rigAssert "a limit not reached: the session starts, nothing is queued" "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' ):$( printf '%s\n' "$rigOut" | grep -c '^SPAWN_QUEUED=' )" "1:0"
sleep 3
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"

echo "-- the run whose handback started a session is named on the session's record --"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --handed-over-by rig-run-one rig-member-a )"
sleep 2
rigAssert "the session starts" "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" "1"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --handed-over-by 'rig run' rig-member-a )"
rigAssert "a name that is no bare name is refused, and no session starts" "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" "0"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MAGIC SPAWN SESSION PART2 CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MAGIC_SPAWN_SESSION_PART2: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
