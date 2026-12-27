#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on a sub-spawn's tier (S16 stage 4 item 2, the urgent tier): the dispatch item the spawn proxy writes takes the
## `mark:` of the board item the spawn `tracks:`, and carries no `mark:` where that item carries none. The create is
## sh-lib/spawn/AgentsTools.SpawnProxyDispatchCreate.exec.include, reached from sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.exec.include. The
## real proxy runs over a rig of its own: a fake console that runs no model, a fake curl that opens no socket, and every run an `env -i`
## child of this rig's own trees.
## HELD, each row beside the control that must come out the other way:
##   1. A TRACKED ITEM MARKED `urgent` GIVES ITS DISPATCH `mark: urgent`. Controls: both spawns in this check started, and each dispatch
##      tracks the item its spawn named, so the row above is about the mark and not a spawn that failed.
##   2. A TRACKED ITEM CARRYING NO `mark:` GIVES ITS DISPATCH NO `mark:` HEADER AT ALL, and not an empty one.
## WHAT IT DOES NOT ASSERT: what the dispatch carries for every other mark word, and any other header of the dispatch. The `mark:` is the
## row this tier is about, and the proxy's other headers are held by AgentsSpawnTrackedItemCheck.
## RED RECIPE, one edit of the include per row, on the base tree:
##   - Row 3 red until the create writes `mark:` from the tracked item: on the base tree no dispatch item carries a `mark:` header at all.
##   - Row 5 red if the create writes `mark:` empty for an item that carries none, which is what a build that always writes the header reads.
##   - Rows 1, 2 and 4 stay green, which is the control that both spawns ran and both dispatches track their own item.
## Offline: a fake console runs no model, a fake curl opens no socket, and nothing outside this rig's tree is written.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
trackRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || trackRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigHere/spawn/AgentsTools.SpawnProxyDispatchCreate.exec.include" ] || trackRefuse "the dispatch create is not at the origin this workspace resolves: $rigHere"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || trackRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigTest/check-fixtures/rig-temp.include.sh" || trackRefuse "the rig's temp fixture is missing from the package"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || trackRefuse "the rig's owner-write fixture is missing from the package"
trackTmp="$( rigTempDir AgentsSpawnTrackedMarkTierCheck )" || exit 1
trackTmp="$( cd "$trackTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$trackTmp" 2> /dev/null ; rigControlThreadsEnd "$trackTmp" ; trackLeftEnd ; rm -rf -- "$trackTmp"' EXIT
trackWs="$trackTmp/ws"
trackData="$trackTmp/data"
trackSkills="$trackTmp/skills"
[ "$trackWs" != "${MMDAPP%/}" ] || trackRefuse "the rig workspace is the real one"
mkdir -p "$trackWs/.local/.agents" "$trackTmp/bin" "$trackSkills/keeper-rig" "$trackWs/WORK"
cp "$rigTest/check-fixtures/spawn-tracking-place.curl.stub.sh" "$trackTmp/bin/curl" \
	|| trackRefuse "the fake curl fixture is missing from the package: sh-test/check-fixtures/spawn-tracking-place.curl.stub.sh"
chmod +x "$trackTmp/bin/curl"
PATH="$trackTmp/bin:$PATH"
[ "$( command -v curl )" = "$trackTmp/bin/curl" ] || trackRefuse "the fake curl is not first on PATH, so this check would issue real requests"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIGTEAM1\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK1\nSLACK_CHANNEL_EVENT_ALERT=CRIGALERT\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' \
	> "$trackWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$trackWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$trackWs/.local/.agents/preset-rig-cli.agent.env"
printf -- '---\nname: keeper-rig\ndescription: rig member\n---\n' > "$trackSkills/keeper-rig/SKILL.md"
printf '# rig armed\n' > "$trackSkills/keeper-rig/keeper-rig.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$trackSkills/keeper-rig/keeper-rig.basic.md"
## Every board item below is written by the board's own writer, in this rig's own workspace and store.
rigOwnerWs="$trackWs" rigOwnerData="$trackData" rigOwnerHome="$trackTmp/home" rigOwnerSkills="$trackSkills" rigOwnerOrigin="$MDLT_ORIGIN"
## The console the proxy launches: it records the brief, hands back at once, and runs no model. Its handback keeps the proxy's
## missing-handback retry, and that retry's own timer, out of a rig that has no run to retry.
cat > "$trackWs/DistroAgentsConsole.sh" <<'TRACKCONSOLE'
#!/usr/bin/env bash
## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the brief. The proxy greps for both words before it
## launches anything, so a console without them is refused as stale.
cat > "$RIG_SCENARIO/brief"
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
printf '%s\n' "$MDAT_SPAWN_SESSION_ID" > "$RIG_SCENARIO/last-spawn"
printf '   📦 PostHandback rig-outcome\n'
TRACKCONSOLE
chmod +x "$trackWs/DistroAgentsConsole.sh"

trackPasses=0
trackFails=0
trackAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; trackPasses=$(( trackPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; trackFails=$(( trackFails + 1 ))
	fi
}
## A board item of this rig, in running: its owner, and its `mark:` where the row gives one.
trackTask(){ ## item name, mark (empty for none)
	{
		printf -- '---\ntype: task\nowner: keeper-rig\n'
		[ -z "$2" ] || printf 'mark: %s\n' "$2"
		printf -- '---\n\n# Rig task\n'
	} | rigOwnerBoardPut running "$1.md"
}
trackBrief="TRACK-TASK-TEXT"
trackSpawn(){ ## the proxy arguments, the tracked item included
	local spawnOut
	rm -f "$trackTmp/brief" "$trackTmp/last-spawn" "$trackTmp/spawn.out"
	( cd "$trackWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$trackTmp" PATH="$PATH" MMDAPP="$trackWs" MDAT_DATA_ROOT="$trackData" \
		MDAT_SKILLSET_ROOT="$trackSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$trackTmp" \
		bash -c '
			case "$MMDAPP" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$0" --intern-op-agent-spawn-proxy keeper-rig "$@" --dispatch-doc:create --wait --context rig-tracked-mark
		' "$rigTool" "$@" <<< "$trackBrief" > "$trackTmp/spawn.out" 2>&1 ) || :
	trackSettle
	trackOut="$( cat "$trackTmp/spawn.out" )"
	trackItem="$( printf '%s\n' "$trackOut" | sed -n 's/^DISPATCH_ITEM=//p' | head -1 )"
}
## A spawn's close runs in a subshell of its own, behind a retry timer, and outlives the call that started it. Waited for here, bounded,
## so the check leaves nothing of its own context behind.
trackRunning(){ ## -- the pids of this check's own spawn proxies still running, one a line
	ps -A -ww -o pid=,args= 2> /dev/null | awk -v selfPid="$$" '$1 != selfPid && $2 !~ /awk$/ && /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy/ && /--context rig-tracked-mark/ { print $1 ; }'
}
trackSettle(){
	local settleLeft=450
	while [ "$settleLeft" -gt 0 ] ; do
		if [ -z "$( trackRunning )" ] ; then return 0 ; fi
		sleep 0.2 ; settleLeft=$(( settleLeft - 1 ))
	done
	return 0
}
trackLeftEnd(){
	local leftPids
	leftPids="$( trackRunning )" || leftPids=""
	[ -z "$leftPids" ] || rigProcSignalWithChildren KILL $leftPids
	return 0
}
## The file of a board item of this rig, in whichever state holds it: a dispatch item's close moves it from running to review.
trackItemPath(){ ## item name
	local itemFound="" itemStateDir
	for itemStateDir in "$trackData"/board/* ; do
		[ -f "$itemStateDir/${1%.md}.md" ] || continue
		itemFound="$itemStateDir/${1%.md}.md"
		break
	done
	printf '%s' "$itemFound"
}
trackHeader(){ ## item path, header -- its value, or `-`
	LC_ALL=C awk -v wantField="$2" '
		NR == 1 && $0 != "---" { exit ; }
		$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { exit ; } ; next ; }
		index( $0, wantField ": " ) == 1 { print substr( $0, length( wantField ) + 3 ) ; foundFlag = 1 ; exit ; }
		END { if ( ! foundFlag ) { print "-" ; } ; }
	' "$1"
}
echo "-- 0. the rig itself: a marked tracked item and an unmarked one, each spawned once --"
trackTask task-20261203T0320Z-rig-marked urgent
trackTask task-20261203T0321Z-rig-plain ''
trackSpawn --tracked-item task-20261203T0320Z-rig-marked
rigMarked="$trackItem"
rigMarkedPath="$( trackItemPath "$rigMarked" )"
trackSpawn --tracked-item task-20261203T0321Z-rig-plain
rigPlain="$trackItem"
rigPlainPath="$( trackItemPath "$rigPlain" )"

echo "-- 1. a tracked item marked urgent gives its dispatch that mark --"
trackAssert "CONTROL: both spawns wrote a dispatch item, so the rows below read an item and not a silence" "$( [ -n "$rigMarked" ] && echo yes || echo no ):$( [ -n "$rigPlain" ] && echo yes || echo no )" "yes:yes"
trackAssert "CONTROL: each dispatch item was found on the board, so its headers can be read" "$( [ -n "$rigMarkedPath" ] && echo found || echo missing ):$( [ -n "$rigPlainPath" ] && echo found || echo missing )" "found:found"
trackAssert "each dispatch tracks the item its spawn named, so the rows below are about the mark and not the wiring" \
	"$( trackHeader "$rigMarkedPath" tracks ):$( trackHeader "$rigPlainPath" tracks )" "task-20261203T0320Z-rig-marked:task-20261203T0321Z-rig-plain"
trackAssert "a tracked item marked urgent: its dispatch carries mark: urgent" "$( trackHeader "$rigMarkedPath" mark )" "urgent"

echo "-- 2. a tracked item carrying no mark gives its dispatch no mark header --"
trackAssert "a tracked item carrying no mark: its dispatch carries no mark: header at all, not an empty one" "$( trackHeader "$rigPlainPath" mark )" "-"
trackAssert "CONTROL: the two dispatches are different items, so the row above is not reading the marked one twice" "$( [ "$rigMarkedPath" != "$rigPlainPath" ] && echo distinct || echo same )" "distinct"
trackAssert "CONTROL: the marked dispatch still carries its own mark, so the row above is about the unmarked item" "$( trackHeader "$rigMarkedPath" mark )" "urgent"

if [ "$trackFails" -ne 0 ] ; then
	echo "⛔ SPAWN TRACKED MARK TIER CHECK FAILED: $trackFails of $(( trackPasses + trackFails )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_TRACKED_MARK_TIER: OK (%d assertions, offline, rig tree only)\n' "$trackPasses"
