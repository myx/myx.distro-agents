#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on the spawn proxy's blocked-by guard (sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.exec.include, its `board)` branch),
## held against the real proxy with a console stand-in that only records that it ran:
##   1. a --from-board spawn whose item names a blocker standing in board-running refuses, names the item and the blocker, and starts nothing
##   2. its control: the same item, its blocker in board-archived (a concluded state), starts, and the console receives its brief
##   3. an item whose blocker stands in board-blocked refuses the same way, as it did before the change
##   4. an item whose blocked-by names a well-formed item in no state folder refuses, and one line names both: a name in no state folder holds the start
##   5. an item whose blocked-by entry is no bare item name refuses, naming the entry: a name nobody can resolve holds the start
## Red on the tree as it stood: only board-blocked refused, so case 1 started and case 5 started.
## Offline: a fake console that runs no model, a fake curl that answers Slack, and every run an `env -i` child of this rig.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigHere/spawn/AgentsTools.InternOpAgentSpawnProxy.exec.include" ] || rigRefuse "the spawn proxy is not at the origin this workspace resolves"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigTest/check-fixtures/rig-temp.include.sh" || rigRefuse "the rig's temp fixture is missing from the package"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnBlockedByGuardCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSkills="$rigTmp/skills"
rigData="$rigTmp/data"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigTmp/home/.agents/magic-team" "$rigSkills/magic-team" "$rigSkills/keeper-myx" "$rigSkills/magic-coordinator"
cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli-configured stand-in: records that it ran, and the brief it was handed. It runs no model.' \
	'printf "ran\n" > "$RIG_SCENARIO/launched"' \
	'rigContext="$( cat )"' \
	'printf "%s\n" "$rigContext" > "$RIG_SCENARIO/brief"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"
printf '# rig armed\n' > "$rigSkills/keeper-myx/keeper-myx.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
printf '# rig armed\n' > "$rigSkills/magic-coordinator/magic-coordinator.armed.md"
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\ninvitees: magic-team\nrequires-session-kind: coworking\n---\n# rig coworking routine fixture\n' \
	> "$rigSkills/magic-team/magic-team.coworking.routine.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigSkills"
rigOwnerBoardReady || exit 1

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigItem(){ ## state, bare name, the blocked-by value (may be empty)
	printf -- '---\ntype: task\nowner: keeper-myx\n%s---\n\n# %s\n' \
		"${3:+blocked-by: $3
}" "$2" | rigOwnerBoardPut "$1" "$2.md" || exit 1
}
rigGuardSpawn(){ ## the board item's name with its .md, as --from-board takes it -- the output in rigOut, the status in rigRc, the console in rigRan
	rm -f "$rigTmp/launched" "$rigTmp/brief"
	: > "$rigTmp/spawn.out"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TMP="$rigTmp" RIG_FN="$rigTool" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy keeper-myx --from-board "$1" --dispatch-doc:none --wait --context rig-blocked-by
		' rig-blocked-by "$1" < /dev/null > "$rigTmp/spawn.out" 2>&1
	rigRc="$?"
	rigSettle
	rigOut="$( cat "$rigTmp/spawn.out" )"
	[ -f "$rigTmp/launched" ] && rigRan=yes || rigRan=no
}
rigSays(){ ## text -- how many of the last spawn's output lines name it
	LC_ALL=C grep -c -- "$1" "$rigTmp/spawn.out" || :
}
## The settle the tracked check waits on: a spawn's close runs in a subshell behind a retry timer and outlives the call that started it.
rigSpawnRunning(){
	ps -A -ww -o pid=,args= 2> /dev/null | awk -v selfPid="$$" '$1 != selfPid && $2 !~ /awk$/ && /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy/ && /--context rig-blocked-by/ { print $1 ; }'
}
rigSettle(){
	local rigSettleLeft=300
	while [ "$rigSettleLeft" -gt 0 ] ; do
		[ -n "$( rigSpawnRunning )" ] || return 0
		sleep 0.2 ; rigSettleLeft=$(( rigSettleLeft - 1 ))
	done
	return 0
}
rigSpawnLeftEnd(){
	local rigLeftPids
	rigLeftPids="$( rigSpawnRunning )" || rigLeftPids=""
	[ -z "$rigLeftPids" ] || rigProcSignalWithChildren KILL $rigLeftPids
	return 0
}
## A second trap here, because a spawn's own processes exist only after this line: the first covers the exits before it.
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigSpawnLeftEnd ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT

echo "-- 0. control: the process scan of no running spawn proxy prints nothing --"
rigAssert "the spawn-proxy scan is empty with no proxy running" "$( rigSpawnRunning )" ""
## ps can list the filtering awk itself, whose argv carries both patterns.
mkdir -p "$rigTmp/scan-ps"
cat > "$rigTmp/scan-ps/ps" <<'RIGPSSHIM'
#!/bin/sh
printf '%s\n' '99999 awk -v selfPid=99998 /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy/ /--context rig-blocked-by/ { print }'
RIGPSSHIM
chmod +x "$rigTmp/scan-ps/ps"
rigAssert "a ps row of the filtering awk itself is no spawn proxy" "$( PATH="$rigTmp/scan-ps:$PATH" rigSpawnRunning )" ""

echo "-- 1. the item's blocker stands in board-running: the start refuses --"
rigItem running task-rig-blocker
rigItem pending task-rig-held-1 task-rig-blocker
rigGuardSpawn task-rig-held-1.md
rigAssert "it refuses, and nothing started" "$rigRan:$rigRc" "no:1"
rigAssert "the refusal names the item and the blocker, once each" "$( rigSays task-rig-held-1 ):$( rigSays task-rig-blocker )" "1:1"

echo "-- 2. its control: the same edge, the blocker concluded, the start goes --"
rigItem archived task-rig-done
rigItem pending task-rig-held-2 task-rig-done
rigGuardSpawn task-rig-held-2.md
rigAssert "it starts, and the console received the brief" "$rigRan:$rigRc:$( [ -s "$rigTmp/brief" ] && echo brief || echo none )" "yes:0:brief"

echo "-- 3. the blocker stands in board-blocked: the refusal it already gave --"
rigItem blocked task-rig-stopped
rigItem pending task-rig-held-3 task-rig-stopped
rigGuardSpawn task-rig-held-3.md
rigAssert "it refuses, names the blocker, and starts nothing" "$rigRan:$rigRc:$( rigSays task-rig-stopped )" "no:1:1"

echo "-- 4. a name in no state folder: the start refuses, and the name is said once --"
rigItem pending task-rig-held-4 task-rig-absent
rigGuardSpawn task-rig-held-4.md
rigAssert "it refuses, and nothing started" "$rigRan:$rigRc" "no:1"
rigAssert "the refusal names the item and the absent name, once each" "$( rigSays task-rig-held-4 ):$( rigSays task-rig-absent )" "1:1"

echo "-- 5. an entry that is no bare item name: the start refuses --"
rigItem pending task-rig-held-5 'sub/task-rig-blocker'
rigGuardSpawn task-rig-held-5.md
rigAssert "it refuses, and nothing started" "$rigRan:$rigRc" "no:1"
rigAssert "the refusal names the item" "$( rigSays task-rig-held-5 )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN BLOCKED-BY GUARD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_BLOCKED_BY_GUARD: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
