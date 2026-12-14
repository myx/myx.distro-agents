#!/usr/bin/env bash
## Behavioural check on the scans as pure reads: the acting parts of a scan are
## lifted out of it -- closing dead spawns, moving a dispatch item from running to review, rewriting the review-by of
## an item whose reviewer session has ended, starting control threads. They run
## in the bundled routine they belong to, right after that routine takes its lock, by the tooling itself, and their
## output goes to the tooling log (the daemon line, file descriptor 4), never into the agent's input.
## Held, against a rig board and workspace with a dead spawn, its running dispatch item, a review item whose reviewer
## session has ended, and a live session with no control thread:
##   1. the board sections of the coordinator's scan act on none of them: the dead spawn's record, the item's state, the review-by, the
##      sessions' control folders are as they were; nothing is posted and no housekeeping line is printed
##   2. it still reports them: the running item as a running/ row, the review item as a review/ row
##   3. --intern-op-routine-lock-take advance, the advance routine taking its lock, does the housekeeping: the dead spawn is
##      closed, its item moves to review, the review-by becomes magic-coordinator, the control thread is started
##   4. its housekeeping lines go to the tooling log, and none to its standard output
##   5. the main loop does the housekeeping at every iteration, by script and with no agent, and makes the other end of a `blocks`/`blocked-by`
##      edge whole (AgentsTools.BoardDependencies.decl.include)
## Offline: a ps first on PATH lists the rig's own runs only; a Slack-shaped fake curl logs any post; every tree is
## this rig's own.
set -u
## The runner gives every test a team rig as the default workspace mode (AgentsRunTests.sh); a run by hand takes the same default, so the result is the same either way.
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
## A scan starts the control thread of a session of its rig that is not finished: what was started is ended before the tree is removed.
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsInputScanPureReadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
rigRealTool ps "$rigTmp/bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
printf '#!/bin/sh\ncase " $* " in\n\t*" -A "*)\n\t\tcase "$*" in\n\t\t\t*pid=*) cat "${0%%/*}/../ps.list" 2> /dev/null ;;\n\t\t\t*) sed '"'"'s/^[^ ]* //'"'"' "${0%%/*}/../ps.list" 2> /dev/null ;;\n\t\tesac\n\t\texit 0\n\t;;\nesac\nexec "${0%%/*}/ps.real" "$@"\n' > "$rigTmp/bin/ps"
cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/ps" "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v ps )" = "$rigTmp/bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH, so this check would read the host's process list"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## ---------------------------------------------------------------- the rig
rigHost="$( hostname -s 2> /dev/null || echo unknown )"
rigW="$rigTmp/ws" rigD="$rigTmp/data" rigH="$rigTmp/home"
mkdir -p "$rigW/.local/.agents" "$rigW/.local/agents/spawned" "$rigW/.local/agents/members/magic-coordinator" "$rigH"
printf '# magic-coordinator\n' > "$rigW/.local/agents/members/magic-coordinator/SKILL.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_EVENT_TRACK=CRIG00002\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigW/.local/.agents/magic-team.agent.env"
rigRigHostSet "$rigW"
rigStamp(){ ## hours ago -- a touch -t stamp, BSD or GNU date
	local stampEpoch=$(( $( date +%s ) - $1 * 3600 ))
	date -r "$stampEpoch" +%Y%m%d%H%M 2> /dev/null || date -d "@$stampEpoch" +%Y%m%d%H%M
}
rigSandbox(){ ## session id, status, extra header lines -- a sandbox with its session record, on this host
	mkdir -p "$rigW/.local/agents/spawned/$1/input" "$rigW/.local/agents/spawned/$1/output"
	printf -- '---\nsession-id: %s\nspawn-id: %s\ntracking-name: %s\nhost: %s\nowner: rig-member\nstatus: %s\nspawns: dispatch-%s\n%s---\n' "$1" "$1" "$1" "$rigHost" "$2" "$1" "${3:-}" > "$rigW/.local/agents/spawned/$1/$1.spawn.md"
}
rigItem(){ ## board state, item filename, type, status, review-by or none, session and spawn id or none
	local itemReview="" itemSession=""
	[ "$5" = none ] || itemReview="review-by: $5"$'\n'
	[ "$6" = none ] || itemSession="session-id: $6"$'\n'"spawn-id: $6"$'\n'
	rigOwnerData="$rigD" rigOwnerBoardWrite "$1" "$2" -- '---\ntype: %s\nowner: rig-member\nstatus: %s\n%s%s---\n\nrig item\n' "$3" "$4" "$itemReview" "$itemSession"
}
## A dead spawn and its running item; a review item whose reviewer session has ended; a live session with no thread.
rigSandbox rig-ldead spawn-started ; rigItem running dispatch-rig-ldead.md dispatch dispatch-started none rig-ldead
find "$rigW/.local/agents/spawned/rig-ldead" -exec touch -t "$( rigStamp 48 )" {} +
rigSandbox rig-ended spawn-succeeded "exit-code: 0
armed: yes
"
rigItem review task-rig-rv-ended.md task dispatch-succeeded rig-ended none
rigSandbox rig-live spawn-started
printf '900001 rig-run --session-id rig-live\n' > "$rigTmp/ps.list"

rigRun(){ ## result file, DistroAgentsTools.fn.sh arguments (`--board-scan <member>`: the board sections of the coordinator's scan, check-fixtures/board-round-scan.rig.sh)... -- one op, fd 4 the tooling log of this rig: out, err, rc
	local runOut="$1" ; shift
	( cd "$rigW" && env -u MDAT_SKILLSET_ROOT HOME="$rigH" MMDAPP="$rigW" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigD" RIG_SCENARIO="$rigTmp" RIG_TOOL="$rigTool" RIG_BOARD_SCAN="$rigTest/check-fixtures/board-round-scan.rig.sh" \
		bash -c 'if [ "$1" = --board-scan ] ; then shift ; exec bash "$RIG_BOARD_SCAN" "$RIG_TOOL" "$@" ; fi ; exec bash "$RIG_TOOL" "$@"' _ "$@" ) > "$runOut" 2> "$runOut.err" 4>> "$rigTmp/tooling.log"
	printf '%s' "$?" > "$runOut.rc"
}
rigSum(){ ## file -- its checksum, or gone
	[ -f "$1" ] && cksum < "$1" || printf gone
}
rigLoc(){ ## item filename -- which board/<state>/ holds it
	local locDir
	for locDir in "$rigD"/board/*/ ; do
		[ -f "$locDir$1" ] && { basename "$locDir" ; return 0 ; }
	done
	printf 'not-found'
}
rigHeader(){ ## file, header
	LC_ALL=C sed -n "s/^$2: //p" "$1" 2> /dev/null | head -1
}
rigControl(){ ## session id -- whether its control folder holds anything: started, or none
	[ -n "$( find "$rigW/.local/agents/sessions/$1/control" -mindepth 1 -maxdepth 1 2> /dev/null )" ] && printf started || printf none
}
rigPosts(){ grep -c '^chat.postMessage ' "$rigTmp/calls" 2> /dev/null || : ; }
: > "$rigTmp/calls" ; : > "$rigTmp/bodies" ; : > "$rigTmp/tooling.log"

rigDeadBefore="$( rigSum "$rigW/.local/agents/spawned/rig-ldead/rig-ldead.spawn.md" )"
rigRun "$rigTmp/scan" --board-scan magic-coordinator
[ "$( cat "$rigTmp/scan.rc" )" = 0 ] || rigRefuse "the board sections of the scan failed in the rig: $( tail -2 "$rigTmp/scan.err" | LC_ALL=C tr '\n' ' ' )"

echo "-- 1. the board sections of the scan act on nothing --"
rigAssert "the dead spawn's record is as it was"              "$( rigSum "$rigW/.local/agents/spawned/rig-ldead/rig-ldead.spawn.md" )" "$rigDeadBefore"
rigAssert "its item is still in running"                      "$( rigLoc dispatch-rig-ldead.md )" running
rigAssert "the ended reviewer's item keeps its review-by"     "$( rigHeader "$rigD/board/review/task-rig-rv-ended.md" review-by )" rig-ended
rigAssert "no control thread was started"                     "$( rigControl rig-live )" none
rigAssert "nothing was posted, and no housekeeping line printed or logged" "$( rigPosts ):$( cat "$rigTmp/scan" "$rigTmp/scan.err" "$rigTmp/tooling.log" | grep -c '^housekeeping: ' || : )" "0:0"

echo "-- 2. it still reports what it reads --"
rigAssert "the running dispatch item is no row: the round scan skips dispatch records" "$( grep -c -x -F '## running/dispatch-rig-ldead.md' "$rigTmp/scan" )" 0
rigAssert "the review item is a review/ row"                  "$( grep -c -x -F '## review/task-rig-rv-ended.md' "$rigTmp/scan" )" 1

echo "-- 3. the advance routine's lock does the housekeeping --"
## Fresh cases, made after the scan, so whatever the scan did to the first ones does not stand in for the lock.
rigSandbox rig-ldead2 spawn-started ; rigItem running dispatch-rig-ldead2.md dispatch dispatch-started none rig-ldead2
find "$rigW/.local/agents/spawned/rig-ldead2" -exec touch -t "$( rigStamp 48 )" {} +
rigItem review task-rig-rv-ended2.md task dispatch-succeeded rig-ended none
rigSandbox rig-live2 spawn-started
printf '900002 rig-run --session-id rig-live2\n' >> "$rigTmp/ps.list"
: > "$rigTmp/tooling.log"
rigRun "$rigTmp/lock" --intern-op-routine-lock-take advance magic-coordinator rig-advance-pass
rigAssert "the lock is taken"                                 "$( cat "$rigTmp/lock.rc" )" 0
rigAssert "the dead spawn's record is closed"                 "$( [ "$( rigHeader "$rigW/.local/agents/spawned/rig-ldead2/rig-ldead2.spawn.md" status )" = spawn-started ] && printf open || printf closed )" closed
rigAssert "its item moved to review"                          "$( rigLoc dispatch-rig-ldead2.md )" review
rigAssert "the review-by of the ended reviewer's item is magic-coordinator" "$( rigHeader "$rigD/board/review/task-rig-rv-ended2.md" review-by )" magic-coordinator
rigAssert "the live session's control thread is started"     "$( rigControl rig-live2 )" started

echo "-- 4. its housekeeping goes to the tooling log, none to its output --"
rigAssert "housekeeping lines in the tooling log"            "$( grep -c '^housekeeping: ' "$rigTmp/tooling.log" | awk '{ print ( $1 >= 1 ) ? "logged" : "none" ; }' )" logged
rigAssert "and none on the lock's standard output"           "$( grep -c 'housekeeping' "$rigTmp/lock" || : )" 0

echo "-- 5. the main loop does it at every iteration --"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_CHANNEL_EVENT_TRACK=CRIG00002\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_NORMAL=rig-cli\n' > "$rigW/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigW/.local/.agents/preset-rig-cli.agent.env"
rigRigHostSet "$rigW"
rigSandbox rig-ldead3 spawn-started ; rigItem running dispatch-rig-ldead3.md dispatch dispatch-started none rig-ldead3
find "$rigW/.local/agents/spawned/rig-ldead3" -exec touch -t "$( rigStamp 48 )" {} +
rigItem review task-rig-rv-ended3.md task dispatch-succeeded rig-ended none
rigSandbox rig-live3 spawn-started
printf '900003 rig-run --session-id rig-live3\n' >> "$rigTmp/ps.list"
## The records are registered as the store's owner registers them: its registry rebuilt by its own writer.
( cd "$rigW" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigH" PATH="$PATH" MMDAPP="$rigW" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" || exit 1 ; AgentsToolsRegistrySpawnedSessionsRebuild' ) > /dev/null 2>&1 || rigRefuse "the registry could not be rebuilt from the rig's records"
rigItem running task-rig-dep-a.md task running none none
rigOwnerData="$rigD" rigOwnerBoardWrite running "task-rig-dep-a.md" -- '---\ntype: task\nowner: rig-member\nstatus: running\nblocks: task-rig-dep-b\n---\n\nrig item\n'
rigItem pending task-rig-dep-b.md task pending none none
: > "$rigTmp/tooling.log"
rigRun "$rigTmp/loop" --intern-main-loop --one
rigAssert "the iteration passes" "$( cat "$rigTmp/loop.rc" )" 0
rigAssert "the dead spawn's record is closed" "$( [ "$( rigHeader "$rigW/.local/agents/spawned/rig-ldead3/rig-ldead3.spawn.md" status )" = spawn-started ] && printf open || printf closed )" closed
rigAssert "its item moved to review" "$( rigLoc dispatch-rig-ldead3.md )" review
rigAssert "the review-by of the ended reviewer's item is magic-coordinator" "$( rigHeader "$rigD/board/review/task-rig-rv-ended3.md" review-by )" magic-coordinator
rigAssert "the live session's control thread is started" "$( rigControl rig-live3 )" started
rigAssert "the other end of a gate is made: blocked-by on the item that waits" "$( rigHeader "$rigD/board/pending/task-rig-dep-b.md" blocked-by )" task-rig-dep-a
rigAssert "the loop said so, in lines of its own, and posted nothing" "$( grep -c -e 'intern-main-loop: dependencies: task-rig-dep-b' "$rigTmp/loop.err" ):$( rigPosts )" "1:0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ INPUT SCAN PURE READ CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'INPUT_SCAN_PURE_READ: OK (%d assertions, offline)\n' "$rigPassCount"
