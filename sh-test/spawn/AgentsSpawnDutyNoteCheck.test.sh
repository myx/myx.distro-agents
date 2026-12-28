#!/usr/bin/env bash
## Behavioural check on a session start with project selector words: each selected project gets the duty note chapter, and where
## the new member does not hold Read there, a start by magic-coordinator asks once and any other start warns.
## Held:
##   1. a coordinator's start: the chapter stands first in both files of each project, a project's own lines are kept, and one set is asked
##   2. another member's start: the chapter, no ask, one WARNING line naming the ids
##   3. a second start changes no project file
##   4. a start with no selector words: no chapter, no ask
## Offline: a fake console runs no model, a fake curl opens no socket, and every run is an `env -i` child of this rig's own trees.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTest="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the control threads fixture is missing"
. "$rigTest/check-fixtures/rig-temp.include.sh" || rigRefuse "the temp fixture is missing"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnDutyNoteCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigSpawnLeftEnd ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigSkills="$rigTmp/skills"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigData/board/running"
cp "$rigTest/check-fixtures/spawn-tracking-place.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIGTEAM1\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK1\nSLACK_CHANNEL_EVENT_ALERT=CRIGALERT\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_NORMAL=rig-cli\n' \
	> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
for rigMemberName in keeper-myx magic-developer magic-coordinator human-owner ; do
	mkdir -p "$rigSkills/$rigMemberName"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMemberName" > "$rigSkills/$rigMemberName/SKILL.md"
	printf '# rig armed\n' > "$rigSkills/$rigMemberName/$rigMemberName.armed.md"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigMemberName/$rigMemberName.basic.md"
done
cat > "$rigWs/DistroAgentsConsole.sh" <<'RIGCONSOLE'
#!/usr/bin/env bash
## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the brief.
cat > "$RIG_SCENARIO/brief"
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
printf '%s\n' "$MDAT_SPAWN_SESSION_ID" > "$RIG_SCENARIO/last-spawn"
printf '   📦 PostHandback rig-outcome\n'
RIGCONSOLE
chmod +x "$rigWs/DistroAgentsConsole.sh"
. "$rigTest/check-fixtures/rig-distro-workspace.include.sh" || rigRefuse "the distro workspace fixture is missing"
rigDistroWorkspace "$rigWs" rig || rigRefuse "the rig's distro workspace could not be built"
rigDistroProject "$rigWs" rig rig.alpha "Declares: a rig project
"
rigDistroProject "$rigWs" rig rig.beta "Declares: another rig project
"
printf 'ALPHA OWN LINE\n' > "$rigWs/source/rig/rig.alpha/CLAUDE.md"

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigOut=""
rigSpawn(){ ## starting member, extra proxy arguments...
	local spawnBy="$1" ; shift
	rm -f "$rigTmp/spawn.out"
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" MDAT_SPAWN_AGENT="$spawnBy" MDAT_TEAM_MEMBER="$spawnBy" \
		bash -c '
			case "$MMDAPP" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$0" --intern-op-agent-spawn-proxy "$@" --dispatch-doc:create --wait --context rig-duty-note
		' "$rigTool" keeper-myx "$@" <<< "RIG-DUTY-TASK-TEXT" > "$rigTmp/spawn.out" 2>&1 ) || :
	local spawnLeft=450
	while [ "$spawnLeft" -gt 0 ] ; do
		[ -n "$( rigSpawnRunning )" ] || break
		sleep 0.2 ; spawnLeft=$(( spawnLeft - 1 ))
	done
	rigOut="$( cat "$rigTmp/spawn.out" )"
}
rigSpawnRunning(){ ## -- the pids of this check's own spawn proxies still running
	ps -A -ww -o pid=,args= 2> /dev/null | awk -v selfPid="$$" '$1 != selfPid && $2 !~ /awk$/ && /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy/ && /--context rig-duty-note/ { print $1 ; }'
}
rigSpawnLeftEnd(){
	local leftPids
	leftPids="$( rigSpawnRunning )"
	[ -z "$leftPids" ] || rigProcSignalWithChildren KILL $leftPids
	return 0
}
rigChapter(){ ## project -> the first chapter line's position in CLAUDE.md and AGENTS.md, `-` where none
	local chapterFile chapterAt chapterOut=""
	for chapterFile in CLAUDE.md AGENTS.md ; do
		chapterAt="$( LC_ALL=C awk '/^# Magic-Team duty note/ { print NR ; exit }' "$rigWs/source/rig/$1/$chapterFile" 2> /dev/null )"
		chapterOut="$chapterOut${chapterAt:--}"
	done
	printf '%s' "$chapterOut"
}
rigAsked(){ grep -c '^PERMISSION-SET: asked ' "$rigTmp/spawn.out" || : ; }

echo "-- 4. a start with no selector words --"
rigSpawn magic-coordinator
rigAssert "it started" "$( grep -c '^DISPATCH_ITEM=' "$rigTmp/spawn.out" || : )" 1
rigAssert "no chapter, no ask" "$( rigChapter rig.alpha ):$( rigChapter rig.beta ):$( rigAsked )" "--:--:0"

echo "-- 2. another member's start warns --"
rigSpawn magic-developer --select-projects rig/rig.beta
rigAssert "it started" "$( grep -c '^DISPATCH_ITEM=' "$rigTmp/spawn.out" || : )" 1
rigAssert "the chapter, in the selected project only" "$( rigChapter rig.beta ):$( rigChapter rig.alpha )" "11:--"
rigAssert "no ask, one warning naming the id" "$( rigAsked ):$( grep -c 'WARNING.*rig/rig.beta.*registered and not held' "$rigTmp/spawn.out" || : )" "0:1"

echo "-- 1. a coordinator's start asks once --"
rigSpawn magic-coordinator --select-projects rig/rig.alpha
rigAssert "it started" "$( grep -c '^DISPATCH_ITEM=' "$rigTmp/spawn.out" || : )" 1
rigAssert "the chapter stands first, the project's own line is kept" "$( rigChapter rig.alpha ):$( grep -c -x 'ALPHA OWN LINE' "$rigWs/source/rig/rig.alpha/CLAUDE.md" || : )" "11:1"
rigAssert "one set is asked" "$( rigAsked )" 1
[ "$( rigAsked )" = 1 ] || grep -E 'ERROR|WARNING|PERMISSION|THERE' "$rigTmp/spawn.out" | cut -c1-400

echo "-- 3. a second start changes no project file --"
rigBefore="$( cksum "$rigWs/source/rig/rig.alpha/CLAUDE.md" "$rigWs/source/rig/rig.alpha/AGENTS.md" )"
rigSpawn magic-developer --select-projects rig/rig.alpha
rigAssert "the files are as they were" "$( cksum "$rigWs/source/rig/rig.alpha/CLAUDE.md" "$rigWs/source/rig/rig.alpha/AGENTS.md" )" "$rigBefore"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SPAWN DUTY NOTE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	grep -E 'ERROR|WARNING|CORRECTION' "$rigTmp/spawn.out" | head -6 >&2
	echo "  fix:  the start wiring in sh-lib/spawn/ -- never the assertion" >&2
	exit 1
fi
printf 'SPAWN_DUTY_NOTE: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
