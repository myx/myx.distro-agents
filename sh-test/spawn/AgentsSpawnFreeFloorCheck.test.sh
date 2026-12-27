#!/usr/bin/env bash
## Behavioural check on the free-space floor of a spawn: under the floor the spawn is refused, says why, and
## makes no sandbox; at the floor or above it, the same call runs and the sandbox is there. The claim is the
## design's: `AgentsToolsSpawnDiskFreeRefused` sits beside `AgentsToolsSpawnLimitReached`, and refuses in the
## spawn proxy before the sandbox's own `mkdir`. Its floor is `MDAT_MONITORING_DISK_FREE_GIB` when digits,
## else the larger of 2 GiB and the smaller of 5 percent of the disk and 8 GiB.
## One assertion, both ends of the same call: refused under the floor, which is a non-zero status, a line
## naming the floor or its setting, and no sandbox made; and the sandbox made at or above it.
## The floor's own answer for a disk of 37, 80, 200, 500 and 10 GiB: 2, 4, 8, 8 and 2. A digits override
## wins, and one that is not digits falls to the formula.
## Offline: a `df` stub first on PATH reports the size and the free space, a fake console stands in for the
## CLI, and the workspace, the sandbox store and the skillset are this check's own rig tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigFn="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "the team tooling is not at the origin this workspace resolves: $rigFn"
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnFreeFloorCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

rigWs="$rigTmp/ws"
rigHome="$rigTmp/home"
rigData="$rigTmp/data"
rigSkills="$rigTmp/skills"
rigBin="$rigTmp/bin"
mkdir -p "$rigBin" "$rigHome" "$rigData" "$rigSkills/rig-member" \
	"$rigWs/.local/.agents" "$rigWs/source/rigrepo/rigpkg" || exit 1
printf '# rigpkg\n' > "$rigWs/source/rigrepo/rigpkg/MAGIC.md"
: > "$rigWs/source/rigrepo/rigpkg/file.sh"
printf '# workspace\n' > "$rigWs/MAGIC.md"
printf '# rig routine\n' > "$rigSkills/rig-member/magic-team.rig.routine.md"
printf '# rig armed\n' > "$rigSkills/rig-member/rig-member.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member/rig-member.basic.md"
printf 'SLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_NORMAL=rig-cli\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"

## THE READING: df -Pk as the tooling reads it, its second field the disk blocks and its fourth the free
## blocks. The stub answers with the figures the scenario wrote, so the same call is made under the floor
## and above it and nothing else moves.
cat > "$rigBin/df" <<'RIG-DF'
#!/bin/sh
printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n'
printf '/dev/rig %s 1000 %s 1%% /\n' "$( cat "${0%/*}/../total-kib" 2> /dev/null || echo 0 )" "$( cat "${0%/*}/../free-kib" 2> /dev/null || echo 0 )"
RIG-DF
chmod +x "$rigBin/df"
## 1 GiB free is under every floor this check names; 95 GiB is well above them, on a disk of 100 GiB.
rigUnderKib=1048576
rigAboveKib=$(( 95 * 1024 * 1024 ))
rigDiskKib=$(( 100 * 1048576 ))

## THE CONSOLE: a stand-in for the CLI, which leaves a deliverable so a spawn that ran is told from one
## refused. Its first line is the marker a configured console carries, without which the proxy refuses to
## start anything at all.
printf '#!/bin/sh\n## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)\ncat > /dev/null\necho rig-cli > "$MDAT_SPAWN_LAUNCH_MARKER"\necho deliverable > "$MDAT_SPAWN_SANDBOX_ROOT/output/result.txt"\n' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"

rigSpawn(){ ## free KiB, total KiB -- the spawn's output on the rig's own streams, its status in $rigTmp/spawn.rc
	printf '%s\n' "$1" > "$rigTmp/free-kib"
	printf '%s\n' "$2" > "$rigTmp/total-kib"
	printf 'Work on rigrepo/rigpkg/file.sh following magic-team.rig.routine.md and rig-member.armed.md.\n' \
		| env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigBin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
			MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
			MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
			bash -c '
				case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
				case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MDAT_DATA_ROOT outside the rig tree" >&2 ; exit 99 ;; esac
				cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy rig-member --dispatch-doc:create --wait --context rig-free-floor
			' > "$rigTmp/spawn.out" 2> "$rigTmp/spawn.err"
	printf '%s' "$?" > "$rigTmp/spawn.rc"
	rigSettle
}
## A spawn's close outlives its call, so it is waited for, bounded: a rig removed under a running close leaves the machine holding its work.
rigSpawnRunning(){ ## -- the pids of this check's own spawn proxies still running, one a line
	ps -A -ww -o pid= -o args= 2> /dev/null | awk -v selfPid="$$" '$1 != selfPid && $2 !~ /awk$/ && /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy/ && /--context rig-free-floor/ { print $1 ; }'
}
rigSettle(){
	local settleLeft=300
	while [ "$settleLeft" -gt 0 ] ; do
		[ -n "$( rigSpawnRunning )" ] || return 0
		sleep 0.2 ; settleLeft=$(( settleLeft - 1 ))
	done
	return 0
}
## Ends what a spawn of this check left behind: its own proxies and no other process.
rigSpawnLeftEnd(){
	local leftPids
	leftPids="$( rigSpawnRunning )"
	[ -z "$leftPids" ] || rigProcSignalWithChildren KILL $leftPids
	return 0
}
## A second trap here, because a spawn's own processes exist only after this line: the first covers the exits before it.
trap 'rigSpawnLeftEnd ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
## The starting record alone makes its folder; the sandbox exists once its output folder does.
rigSandboxCount(){ find "$rigWs/.local/agents/spawned" -mindepth 2 -maxdepth 2 -type d -name output 2> /dev/null | grep -c . || : ; }
rigSaidFloor(){ ## -- the lines of the spawn that name the floor or the setting, on one line
	LC_ALL=C grep -h -e 'under the floor' -e 'MDAT_MONITORING_DISK_FREE_GIB' "$rigTmp/spawn.out" "$rigTmp/spawn.err" 2> /dev/null | wc -l | LC_ALL=C tr -d ' '
}
## THE FORMULA: the gate's own answer in the rig workspace, `<status>:<floor it named>`. One df reading
## gives the size and the free space; 1 GiB free is under every floor the cases name.
rigFloor(){ ## total GiB, override (may be empty) -- `<status>:<floor>`
	local floorOut="" floorRc=0 floorWord=""
	printf '%s\n' "$(( $1 * 1048576 ))" > "$rigTmp/total-kib"
	printf '%s\n' "$rigUnderKib" > "$rigTmp/free-kib"
	floorOut="$( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigBin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" \
		MDAT_MONITORING_DISK_FREE_GIB="$2" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnDiskFreeRefused.decl.include" > /dev/null 2>&1
			AgentsToolsSpawnDiskFreeRefused
		' 2>&1 )"
	floorRc=$?
	floorWord="$( printf '%s\n' "$floorOut" | sed -n 's/.* is under the \([0-9][0-9]*\) GiB floor .*/\1/p' )"
	printf '%s:%s' "$floorRc" "${floorWord:-none}"
}

echo "-- 1. under the floor --"
rigSpawn "$rigUnderKib" "$rigDiskKib"
rigUnderStatus="$( cat "$rigTmp/spawn.rc" )"
rigUnderSandboxes="$( rigSandboxCount )"
rigUnderSaid="$( rigSaidFloor )"
if [ "$rigUnderSaid" != 0 ] && [ "$rigUnderSandboxes" = 0 ] ; then
	rigUnderWord="refused"
else
	rigUnderWord="started"
fi

echo "-- 2. above the floor --"
rm -rf "$rigWs/.local/agents/spawned"
rigSpawn "$rigAboveKib" "$rigDiskKib"
rigAboveSandboxes="$( rigSandboxCount )"
if [ "$rigAboveSandboxes" = 1 ] ; then
	rigAboveWord="made"
else
	rigAboveWord="made-none"
fi

rigAssert "under the floor the spawn is refused and makes no sandbox; above it the same call makes the sandbox" "$rigUnderWord $rigAboveWord" "refused made"
printf '  # under the floor: status %s, sandboxes %s, %s line(s) naming the floor\n' "$rigUnderStatus" "$rigUnderSandboxes" "$rigUnderSaid"
printf '  # above the floor: status %s, sandboxes %s\n' "$( cat "$rigTmp/spawn.rc" )" "$rigAboveSandboxes"

echo "-- 3. the floor sized to the disk --"
rigAssert "a 37 GiB disk gives a floor of 2 GiB" "$( rigFloor 37 "" )" "1:2"
rigAssert "an 80 GiB disk gives a floor of 4 GiB" "$( rigFloor 80 "" )" "1:4"
rigAssert "a 200 GiB disk gives a floor of 8 GiB" "$( rigFloor 200 "" )" "1:8"
rigAssert "a 500 GiB disk gives a floor of 8 GiB" "$( rigFloor 500 "" )" "1:8"
rigAssert "a 10 GiB disk gives a floor of 2 GiB" "$( rigFloor 10 "" )" "1:2"
rigAssert "an override of 5 GiB wins over the formula" "$( rigFloor 200 "5" )" "1:5"
rigAssert "an override that is not digits falls to the formula" "$( rigFloor 80 "abc" )" "1:4"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN FREE FLOOR CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_FREE_FLOOR: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
