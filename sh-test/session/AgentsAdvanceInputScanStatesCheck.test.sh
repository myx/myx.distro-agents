#!/usr/bin/env bash
## Behavioural check on the board sections of the coordinator's scan and on the advance pass's bookkeeping, run against a
## scenario board and fake roots built here. A ps first on PATH lists the rig's own runs only, and a fake curl
## stands for Slack. Offline by construction.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
## The runner gives every test a team rig as the default workspace mode (AgentsRunTests.sh); a run by hand takes the same default, so the result is the same either way.
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigTool="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigBoardScan="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/board-round-scan.rig.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-reply.include.sh" || { echo "⛔ ERROR: the rig's reply fixture is missing from the package: sh-test/check-fixtures/rig-reply.include.sh -- refusing to report a result" >&2 ; exit 1 ; }

## A rig that could not reach its subject must never reach its PASS lines.
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}

[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"

## A take of the advance lock or an iteration of the main loop starts the control thread of a session of its rig that is not finished: what was started is ended before the tree is removed.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
## Sourced before the rig puts its own ps first on PATH.
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsAdvanceInputScanStatesCheck )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" || : ; rm -rf -- "$rigTmp"' EXIT
## The rig's own process list, `<pid> <command line>`: the host listing is answered from it, other calls by the real ps.
mkdir -p "$rigTmp/ps-bin"
rigRealTool ps "$rigTmp/ps-bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
: > "$rigTmp/ps.started"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/advance-input-scan.ps.stub.sh" "$rigTmp/ps-bin/ps" && chmod +x "$rigTmp/ps-bin/ps" || rigRefuse "could not install the fake ps"
PATH="$rigTmp/ps-bin:$PATH"
export PATH
[ "$( command -v ps )" = "$rigTmp/ps-bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH, so this check would read the host's process list"
mkdir -p "$rigTmp/ws" "$rigTmp/ws/.local/agents/members/magic-coordinator"
rigInboxReady "$rigTmp/data" magic-coordinator
printf '# magic-coordinator\n' > "$rigTmp/ws/.local/agents/members/magic-coordinator/SKILL.md"
for rigState in backlog pending running blocked parked ; do
	rigBoardStates "$rigTmp/data" $rigState
	printf -- '---\ntype: task\nowner: magic-coordinator\n---\n\n# Rig item in %s\n' "$rigState" | rigStoreItem "$rigTmp/data" board $rigState task-rig-$rigState.md
done

rigOut="$( cd "$rigTmp/ws" && env -u MDAT_SKILLSET_ROOT HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" \
	bash "$rigBoardScan" "$rigTool" magic-coordinator 2> /dev/null )" || rigRefuse "the board sections of magic-coordinator's scan failed"

## The subject has to be reachable before anything is asserted about it.
grep -q '^## running/task-rig-running\.md$' <<< "$rigOut" || rigRefuse "the running item, which every revision scans, came back missing, so no state below would be measured"

rigFails=0 rigPasses=0
if grep -q '^## backlog/task-rig-backlog\.md$' <<< "$rigOut" ; then
	printf '  FAIL  the backlog item is in the scan, and backlog is grooming'"'"'s\n'
	rigFails=$(( rigFails + 1 ))
else
	printf '  PASS  the backlog item is not in the scan\n'
	rigPasses=$(( rigPasses + 1 ))
fi
for rigState in pending running blocked parked ; do
	if grep -q "^## $rigState/task-rig-$rigState\\.md\$" <<< "$rigOut" ; then
		printf '  PASS  the %s item comes back as a %s/ row\n' "$rigState" "$rigState"
		rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  the %s item is missing from the scan\n' "$rigState"
		rigFails=$(( rigFails + 1 ))
	fi
done

rigHost="$( hostname -s 2> /dev/null || echo unknown )"
rigCheck(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigNew(){ ## rig name -- a fresh fake workspace, data root and home of this rig's own; sets rigWs rigData rigHome
	rigWs="$rigTmp/$1/ws" rigData="$rigTmp/$1/data" rigHome="$rigTmp/$1/home"
	mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/members/magic-coordinator"
	rigBoardStates "$rigData" running review processed
	rigInboxReady "$rigData" magic-coordinator
	printf '# magic-coordinator\n' > "$rigWs/.local/agents/members/magic-coordinator/SKILL.md"
}
rigExtraEnv=()
rigRun(){ ## result file, DistroAgentsTools.fn.sh arguments... -- one op against the current rig, its rc into <result>.rc
	local runOut="$1" runRc=0 ; shift
	case "$rigWs" in "$rigTmp"/*) ;; *) rigRefuse "the fake workspace is outside this rig's own tree: $rigWs" ;; esac
	case "$rigData" in "$rigTmp"/*) ;; *) rigRefuse "the fake data root is outside this rig's own tree: $rigData" ;; esac
	## File descriptor 4 is the daemon line: a file of this rig's own when rigFd4 is set, closed otherwise.
	if [ -n "${rigFd4:-}" ] ; then
		rigRunBody "$@" > "$runOut" 2> "$runOut.err" 4>> "$rigFd4" || runRc=$?
	else
		rigRunBody "$@" > "$runOut" 2> "$runOut.err" 4>&- || runRc=$?
	fi
	printf '%s' "$runRc" > "$runOut.rc"
}
rigRunBody(){ ## DistroAgentsTools.fn.sh arguments...; `--board-scan <member>`: the board sections of the coordinator's scan (check-fixtures/board-round-scan.rig.sh)
	( cd "$rigWs" && env -u MDAT_SKILLSET_ROOT HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TOOL="$rigTool" RIG_BOARD_SCAN="$rigBoardScan" \
		${rigExtraEnv[@]+"${rigExtraEnv[@]}"} bash -c 'if [ "$1" = --board-scan ] ; then shift ; exec bash "$RIG_BOARD_SCAN" "$RIG_TOOL" "$@" ; fi ; exec bash "$RIG_TOOL" "$@"' _ "$@" )
}
rigFd4=""
rigPass(){ ## result file -- one advance pass: the routine takes its lock, free, and its housekeeping runs there (<result>.lock), then its scan reads (<result>)
	rm -f "$rigData/inboxes/magic-coordinator/incoming/note-20260809T154715Z-advance-state-and-lock.md"
	rigRun "$1.lock" --intern-op-routine-lock-take advance magic-coordinator rig-advance-pass
	[ "$( < "$1.lock.rc" )" = 0 ] || rigRefuse "--intern-op-routine-lock-take advance failed in the rig: $( tail -2 "$1.lock.err" )"
	rigRun "$1" --board-scan magic-coordinator
	[ "$( < "$1.rc" )" = 0 ] || rigRefuse "the board sections failed in the rig: $( tail -2 "$1.err" )"
}
rigSnap(){ ## rig name -- its files with checksums; left out: control/ folders, the registry's control-thread columns, the list of live control threads, the advance lock note, the 10 s cache of the process list
	( cd "$rigTmp/$1" && {
		find ws data -type f ! -path '*/control/*' ! -name 'note-20260809T154715Z-advance-state-and-lock.md' ! -name spawned-sessions.registry ! -name live-sessions ! -path 'ws/.local/temp/ps-args.txt' -exec cksum {} +
		find ws data -type f -name spawned-sessions.registry -print -exec env awk 'NF >= 16 { $15 = "" ; $16 = "" ; } { print FILENAME, FNR, $0 ; }' {} +
	} | LC_ALL=C sort )
}
rigSame(){ ## file, file -- same or different
	cmp -s "$1" "$2" && printf same || printf different
}
rigHk(){ ## file -- its housekeeping: lines, sorted
	LC_ALL=C grep '^housekeeping: ' "$1" 2> /dev/null | LC_ALL=C sort
}
## A post into an event-track thread is queued in the comms cache outbox of its thread, one line a post, its payload after the line's head; the call never sends it.
rigPostBodies(){ ## scenario dir -- the payload of each post the rig queued, a line each
	cat "${1%/scenario}"/ws/.local/cache/comms/slack/*/outbox.messages.txt 2> /dev/null | sed -n 's/^[^{]*//p'
}
## The posted box's lines, read back from the JSON by the package's reader, escapes decoded.
rigBoxLines(){ ## scenario dir -- the lines of the box the rig queued for Slack
	LC_ALL=C awk -v jsonPath=blocks.0.child_blocks.0.text.text -f "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsHarnessJsonField.awk <( rigPostBodies "$1" ) 2> /dev/null \
		| sed -e 's/&gt;/>/g' -e 's/&lt;/</g' -e 's/&amp;/\&/g'
}
rigLines(){ ## scenario dir -- the housekeeping: lines of the box posted to the fake Slack, sorted
	rigBoxLines "$1" | sed -n 's/^• \(housekeeping: \)/\1/p' | LC_ALL=C sort
}
rigNoHk(){ ## file -- everything but its housekeeping: lines, the trace of an item's move and the warning of an end mark kept for the next pass
	LC_ALL=C grep -v -e '^housekeeping: ' -e '^# DistroAgentsTools: board-upsert-move-edit: ' -e 'the end marks of session ' "$1" 2> /dev/null || :
}
rigSameNoHk(){ ## file, file -- same or different, housekeeping: lines ignored in both
	rigNoHk "$1" | cmp -s - <( rigNoHk "$2" ) && printf same || printf different
}
rigLoc(){ ## item filename -- which board/<state>/ of the current rig holds it, or not-found
	local locDir
	for locDir in "$rigData"/board/*/ ; do
		[ ! -f "$locDir$1" ] || { locDir="${locDir%/}" ; printf '%s' "${locDir##*/}" ; return 0 ; }
	done
	printf 'not-found'
}
rigHeader(){ ## file, header name -- that header's value, or absent
	LC_ALL=C awk -v wantName="$2" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsAdvanceScanHeader.awk" "$1" 2> /dev/null || printf 'absent'
}
rigHasLine(){ ## file, whole line -- yes or no
	grep -q -x -F -- "$2" "$1" 2> /dev/null && printf yes || printf no
}
rigPresent(){ ## path -- present or gone
	[ -e "$1" ] || [ -L "$1" ] && printf present || printf gone
}
rigStamp(){ ## hours ago -- a touch -t stamp, BSD or GNU date
	local stampEpoch=$(( $( date +%s ) - $1 * 3600 ))
	date -r "$stampEpoch" +%Y%m%d%H%M 2> /dev/null || date -d "@$stampEpoch" +%Y%m%d%H%M
}
rigAge(){ ## path, hours ago -- ages that path and everything under it
	find "$1" -exec touch -t "$( rigStamp "$2" )" {} +
}
rigAgeMin(){ ## path, minutes ago -- ages that path and everything under it
	local stampEpoch=$(( $( date +%s ) - $2 * 60 ))
	find "$1" -exec touch -t "$( date -r "$stampEpoch" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$stampEpoch" +%Y%m%d%H%M.%S )" {} +
}
rigItem(){ ## board state, item filename, type, status or none, review-by or none, session and spawn id or none
	{
		printf -- '---\ntype: %s\nowner: rig-member\n' "$3"
		[ "$4" = none ] || printf 'status: %s\n' "$4"
		[ "$5" = none ] || printf 'review-by: %s\n' "$5"
		[ "$6" = none ] || printf 'session-id: %s\nspawn-id: %s\n' "$6" "$6"
		printf -- '---\n\nrig item\n'
	} | rigStoreItem "$rigData" board $1 $2
}
rigDispatch(){ ## session id, status -- a running dispatch item for that session
	rigItem running "dispatch-$1.md" dispatch "$2" none "$1"
}
rigSandbox(){ ## session id, host, status, extra header lines -- a sandbox with its session record, in the current rig
	mkdir -p "$rigWs/.local/agents/spawned/$1/input" "$rigWs/.local/agents/spawned/$1/output"
	{
		printf -- '---\nsession-id: %s\nspawn-id: %s\ntracking-name: %s\nhost: %s\nowner: rig-member\nstatus: %s\nspawns: dispatch-%s\nstarted-at: %s\n' "$1" "$1" "$1" "$2" "$3" "$1" "$( date '+%Y-%m-%d %H:%M %z' )"
		[ -z "${4:-}" ] || printf '%s\n' "$4"
		printf -- '---\n'
	} | rigOwnerWs="$rigWs" rigOwnerSpawnPut "$1" || rigRefuse "the session store did not write the record of $1"
}
rigDone(){ ## session id, exit code, armed, extra header lines -- a closed record on this host
	rigSandbox "$1" "$rigHost" spawn-succeeded "exit-code: $2"$'\n'"armed: $3${4:+$'\n'$4}"
}
rigRegRow(){ ## scan output file, tracking name -- "status state" of that row of the spawned sessions section
	awk -v wantName="$2" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsAdvanceScanRegistryRow.awk" "$1"
}

## One live session by its id word, the live control of the review, dispatch and registry rows.
printf '900001 rig-run --session-id rig-live\n' > "$rigTmp/ps.list"
## Runs with no session word: one lives, begun when its record says; one pid is another process now.
printf '9000001 grok --rules /rig/rules the brief of a run with no session word on its line\n9000003 sleep 600\n' >> "$rigTmp/ps.list"
printf '9000001 Mon Oct 12 07:00:00 2026\n9000003 Mon Oct 12 09:30:00 2026\n' > "$rigTmp/ps.started"

echo "-- board-review: the scan moves no review item, and rewrites review-by only for an ended reviewer session --"
rigNew b1
rigHeadings(){ ## scan output file -- how many stdout lines open a housekeeping or review queue section
	grep -c -E '^## (review queue|spawn housekeeping)' "$1" || :
}
rigSandbox rig-live "$rigHost" spawn-started
rigSandbox rig-ended "$rigHost" spawn-succeeded "exit-code: 0"$'\n'"armed: yes"
rigSandbox rig-asked "$rigHost" spawn-started ; rigAge "$rigWs/.local/agents/spawned/rig-asked" 48
printf 'rig question\n' | rigRun "$rigTmp/b1.ask" --intern-op-pending-reply-open rig-member --to - --blocked-on - --session-id rig-asked
[ "$( < "$rigTmp/b1.ask.rc" )" = 0 ] || rigRefuse "the open ask of rig-asked was not recorded: $( tail -2 "$rigTmp/b1.ask.err" )"
rigItem review task-rig-rv-none.md task none none none
rigItem review task-rig-rv-human.md task none human-owner none
rigItem review task-rig-rv-barec.md task none magic-coordinator none
rigItem review task-rig-rv-bared.md task none magic-developer none
rigItem review task-rig-rv-ended.md task none rig-ended none
rigItem review task-rig-rv-endedm.md task none rig-ended:magic-developer none
rigItem review task-rig-rv-live.md task none rig-live none
rigItem review task-rig-rv-livem.md task none rig-live:magic-developer none
rigItem review task-rig-rv-asked.md task none rig-asked none
rigItem review task-rig-rv-young.md task none rig-nobody none
rigItem review task-rig-rv-aged.md task none rig-nobody2 none ; touch -t "$( rigStamp 48 )" "$rigData/board/review/task-rig-rv-aged.md"
rigItem review dispatch-rig-rv-triv.md dispatch dispatch-succeeded magic-coordinator rig-triv ; rigDone rig-triv 0 yes
rigItem review task-rig-rv-advr.md task none advance.routine none ; touch -t "$( rigStamp 48 )" "$rigData/board/review/task-rig-rv-advr.md"
( cd "$rigData/board/review" && cksum -- *.md ) > "$rigTmp/b1.rev0"
LC_ALL=C grep -v '^review-by: ' "$rigData/board/review/task-rig-rv-ended.md" > "$rigTmp/b1.ended.before"
rigPass "$rigTmp/b1.s1" ; rigSnap b1 > "$rigTmp/b1.snap1"
rigPass "$rigTmp/b1.s2" ; rigSnap b1 > "$rigTmp/b1.snap2"
rigRb(){ ## item filename, expected review-by -- the review-by that item holds after the scan
	rigCheck "$1: review-by" "$( rigHeader "$rigData/board/review/$1" review-by )" "$2"
}
echo "   nothing leaves board/review"
rigCheck "control: all 13 review items are still in board/review"      "$( find "$rigData/board/review" -name '*.md' | grep -c . || : )" 13
rigCheck "control: the item with no review-by stays without one"        "$( rigHeader "$rigData/board/review/task-rig-rv-none.md" review-by )" absent
echo "   the reviewer rewrite"
rigRb task-rig-rv-ended.md  magic-coordinator
rigRb task-rig-rv-endedm.md magic-coordinator
rigRb task-rig-rv-aged.md   magic-coordinator
rigRb task-rig-rv-advr.md   advance.routine
rigCheck "a rewritten item keeps exactly one review-by line"            "$( grep -c '^review-by: ' "$rigData/board/review/task-rig-rv-ended.md" || : )" 1
rigCheck "a rewritten item keeps its body"                              "$( rigHasLine "$rigData/board/review/task-rig-rv-ended.md" 'rig item' )" yes
rigCheck "a rewritten item is identical to before except its review-by line" "$( LC_ALL=C grep -v '^review-by: ' "$rigData/board/review/task-rig-rv-ended.md" | cmp -s - "$rigTmp/b1.ended.before" && printf same || printf different )" same
rigRb task-rig-rv-human.md  human-owner
rigRb task-rig-rv-bared.md  magic-developer
rigRb task-rig-rv-live.md   rig-live
rigRb task-rig-rv-livem.md  rig-live:magic-developer
rigRb task-rig-rv-asked.md  rig-asked
rigRb task-rig-rv-young.md  rig-nobody
for rigKeptItem in task-rig-rv-advr.md task-rig-rv-none.md task-rig-rv-human.md task-rig-rv-barec.md task-rig-rv-bared.md task-rig-rv-live.md task-rig-rv-livem.md task-rig-rv-asked.md task-rig-rv-young.md dispatch-rig-rv-triv.md ; do
	rigCheck "control: $rigKeptItem is byte-identical after the scan"          "$( grep -q -F -x -- "$( cd "$rigData/board/review" && cksum -- "$rigKeptItem" )" "$rigTmp/b1.rev0" && printf same || printf different )" same
done
echo "   the scan's result carries nothing about it"
rigCheck "control: a line that opens either section is counted"        "$( rigHeadings <( printf '## review queue\n## spawn housekeeping\n' ) )" 2
rigCheck "no stdout line opens a review queue or spawn housekeeping section" "$( rigHeadings "$rigTmp/b1.s1" )" 0
rigCheck "control: the review digest row of a review item is there"     "$( rigHasLine "$rigTmp/b1.s1" '## review/task-rig-rv-none.md' )" yes
rigCheck "control: the spawned sessions heading is there"               "$( rigHasLine "$rigTmp/b1.s1" '## spawned sessions' )" yes
echo "   second pass and the coordinator's own move"
rigCheck "a second pass changes nothing"                                "$( rigSame "$rigTmp/b1.snap1" "$rigTmp/b1.snap2" )" same
## The snapshot is not blind to the registry: a rig of two files, its registry one row of sixteen columns.
mkdir -p "$rigTmp/snapctl/ws/.local/agents" "$rigTmp/snapctl/data"
rigSnapRow(){ ## status, session-state, session-state-at -- the one row of that registry
	printf 'rig-box rig-sess none rig-host keeper-rig %s 0 rig-run - - rigws 2026-10-13_09:00_+0300 - - %s %s\n' "$1" "$2" "$3" > "$rigTmp/snapctl/ws/.local/agents/spawned-sessions.registry"
}
rigSnapRow spawn-started - - ; rigSnap snapctl > "$rigTmp/snapctl.a"
rigSnapRow spawn-started running 2026-10-13_09:01_+0300 ; rigSnap snapctl > "$rigTmp/snapctl.b"
rigSnapRow spawn-ended-without-close running 2026-10-13_09:01_+0300 ; rigSnap snapctl > "$rigTmp/snapctl.c"
: > "$rigTmp/snapctl/data/added-by-a-pass" ; rigSnap snapctl > "$rigTmp/snapctl.d"
rigCheck "control: the state a control thread wrote, stored in the last two columns of a row, is all the snapshot leaves out of the registry" "$( rigSame "$rigTmp/snapctl.a" "$rigTmp/snapctl.b" )" same
rigCheck "control: a row whose status a pass changed reads different, and so does a file a pass added" "$( rigSame "$rigTmp/snapctl.b" "$rigTmp/snapctl.c" ):$( rigSame "$rigTmp/snapctl.c" "$rigTmp/snapctl.d" )" different:different
rigCheck "and prints no section either"                                 "$( rigHeadings "$rigTmp/b1.s2" )" 0
rigCheck "an aged advance.routine item is still advance.routine after the second scan" "$( rigHeader "$rigData/board/review/task-rig-rv-advr.md" review-by )" advance.routine
rigCheck "control: an aged item with an unregistered session id was rewritten, in the same two scans" "$( rigHeader "$rigData/board/review/task-rig-rv-aged.md" review-by )" magic-coordinator
rigRun "$rigTmp/b1.mv" --move-to-processed --team-member magic-coordinator dispatch-rig-rv-triv.md --from-state:review
rigCheck "the coordinator's own move review -> processed succeeds"      "$( < "$rigTmp/b1.mv.rc" )" 0
rigCheck "the item is now in board/processed"                           "$( rigLoc dispatch-rig-rv-triv.md )" processed
rigNew b1e
rigPass "$rigTmp/b1e.s1"
rigCheck "an empty board prints no such section either"                 "$( rigHeadings "$rigTmp/b1e.s1" )" 0

echo "-- dead dispatches: a dead session is closed, a live or recent one is not, twice --"
rigNew b2
rigSandbox rig-ldead "$rigHost" spawn-started ; rigDispatch rig-ldead dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-ldead" 48
rigSandbox rig-lfresh "$rigHost" spawn-started ; rigDispatch rig-lfresh dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-lfresh" 48 ; : > "$rigWs/.local/agents/spawned/rig-lfresh/input/still-writing.md"
rigSandbox rig-live "$rigHost" spawn-started ; rigDispatch rig-live dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-live" 48
rigSandbox rig-fdead rig-elsewhere spawn-started ; rigDispatch rig-fdead dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-fdead" 48
rigSandbox rig-falive rig-elsewhere spawn-started ; rigDispatch rig-falive dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-falive" 1
mkdir -p "$rigWs/.local/agents/spawned/rig-nospawn/input"
printf -- '---\nsession-id: rig-nospawn\ntracking-name: rig-nospawn\nhost: %s\nowner: rig-member\nstatus: spawn-started\nspawns: dispatch-rig-nospawn\n---\n' "$rigHost" | rigOwnerWs="$rigWs" rigOwnerSpawnPut rig-nospawn || rigRefuse "the session store did not write the record of rig-nospawn"
rigItem running dispatch-rig-nospawn.md dispatch dispatch-started none none ; rigAgeMin "$rigWs/.local/agents/spawned/rig-nospawn" 5
mkdir -p "$rigWs/.local/agents/spawned/rig-nospawnold/input"
printf -- '---\nsession-id: rig-nospawnold\ntracking-name: rig-nospawnold\nhost: %s\nowner: rig-member\nstatus: spawn-started\n---\n' "$rigHost" | rigOwnerWs="$rigWs" rigOwnerSpawnPut rig-nospawnold || rigRefuse "the session store did not write the record of rig-nospawnold"
rigAge "$rigWs/.local/agents/spawned/rig-nospawnold" 48
rigSandbox rig-lask "$rigHost" spawn-started ; rigDispatch rig-lask dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-lask" 48
printf 'rig question\n' | rigRun "$rigTmp/b2.ask" --intern-op-pending-reply-open rig-member --to - --blocked-on - --session-id rig-lask
[ "$( < "$rigTmp/b2.ask.rc" )" = 0 ] || rigRefuse "the open ask of rig-lask was not recorded: $( tail -2 "$rigTmp/b2.ask.err" )"
rigSandbox rig-crec "$rigHost" spawn-succeeded "exit-code: 0" ; rigDispatch rig-crec dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-crec" 48
rigItem running dispatch-rig-norec-old.md dispatch dispatch-started none rig-norec-old ; touch -t "$( rigStamp 48 )" "$rigData/board/running/dispatch-rig-norec-old.md"
rigItem running dispatch-rig-norec-new.md dispatch dispatch-started none rig-norec-new
mkdir -p "$rigWs/.local/agents/spawned/rig-sb/input"
printf -- '---\nsession-id: rig-sb\nspawn-id: rig-sb\ntracking-name: rig-sb\nhost: %s\nowner: rig-member\nstatus: spawn-started\nspawned-by: task-rig-sb\nstarted-at: %s\n---\n' "$rigHost" "$( date '+%Y-%m-%d %H:%M %z' )" | rigOwnerWs="$rigWs" rigOwnerSpawnPut rig-sb || rigRefuse "the session store did not write the record of rig-sb"
rigItem running task-rig-sb.md task dispatch-started none none ; rigAge "$rigWs/.local/agents/spawned/rig-sb" 48
rigSandbox rig-l30 "$rigHost" spawn-started ; rigDispatch rig-l30 dispatch-started ; rigAgeMin "$rigWs/.local/agents/spawned/rig-l30" 30
rigSandbox rig-l5 "$rigHost" spawn-started ; rigDispatch rig-l5 dispatch-started ; rigAgeMin "$rigWs/.local/agents/spawned/rig-l5" 5
rigSandbox rig-sessold "$rigHost" spawn-started ; rigDispatch rig-sessold dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-sessold" 48
( rigOwnerWs="$rigWs" ; rigOwnerSessionFolder rig-sessold && rigOwnerLogAppend rig-sessold rig-line ) || rigRefuse "the session store did not write rig-sessold" ; rigAge "$rigWs/.local/agents/sessions/rig-sessold" 48
rigSandbox rig-sessnew "$rigHost" spawn-started ; rigDispatch rig-sessnew dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-sessnew" 48
( rigOwnerWs="$rigWs" ; rigOwnerSessionFolder rig-sessnew && rigOwnerLogAppend rig-sessnew rig-line ) || rigRefuse "the session store did not write rig-sessnew" ; rigAgeMin "$rigWs/.local/agents/sessions/rig-sessnew" 5
rigSandbox rig-ldeadrb "$rigHost" spawn-started ; rigItem running dispatch-rig-ldeadrb.md dispatch dispatch-started rig-ldeadrb rig-ldeadrb ; rigAge "$rigWs/.local/agents/spawned/rig-ldeadrb" 48
( cd "$rigWs/.local/agents/spawned" && cksum rig-{lfresh,live,falive,nospawn,lask,crec}/*.spawn.md ) > "$rigTmp/b2.sums0"
rigPass "$rigTmp/b2.s1" ; rigSnap b2 > "$rigTmp/b2.snap1"
( cd "$rigWs/.local/agents/spawned" && cksum rig-{lfresh,live,falive,nospawn,lask,crec}/*.spawn.md ) > "$rigTmp/b2.sums1"
rigPass "$rigTmp/b2.s2" ; rigSnap b2 > "$rigTmp/b2.snap2"
rigItemFile(){ ## item filename -- that item's file in whichever state holds it
	printf '%s\n' "$rigData/board/$( rigLoc "$1" )/$1"
}
echo "   local dead session"
rigCheck "record status is spawn-ended-without-close" "$( rigHeader "$rigWs/.local/agents/spawned/rig-ldead/rig-ldead.spawn.md" status )" spawn-ended-without-close
rigCheck "record exit-code is unknown"                "$( rigHeader "$rigWs/.local/agents/spawned/rig-ldead/rig-ldead.spawn.md" exit-code )" unknown
rigCheck "record has a resolved-at"                   "$( [ "$( rigHeader "$rigWs/.local/agents/spawned/rig-ldead/rig-ldead.spawn.md" resolved-at )" != absent ] && printf yes || printf no )" yes
rigCheck "record has an armed"                        "$( [ "$( rigHeader "$rigWs/.local/agents/spawned/rig-ldead/rig-ldead.spawn.md" armed )" != absent ] && printf yes || printf no )" yes
rigCheck "the dispatch item moved to board/review"    "$( rigLoc dispatch-rig-ldead.md )" review
rigCheck "its status is dispatch-ended-without-close" "$( rigHeader "$( rigItemFile dispatch-rig-ldead.md )" status )" dispatch-ended-without-close
rigCheck "it has a resolved-at"                       "$( [ "$( rigHeader "$( rigItemFile dispatch-rig-ldead.md )" resolved-at )" != absent ] && printf yes || printf no )" yes
rigCheck "its body carries the Result block"          "$( rigHasLine "$( rigItemFile dispatch-rig-ldead.md )" '## Result' )" yes
rigCheck "the Result block says ended-without-close"  "$( rigHasLine "$( rigItemFile dispatch-rig-ldead.md )" 'status: ended-without-close' )" yes
rigCheck "the Result block says exit-code unknown"    "$( rigHasLine "$( rigItemFile dispatch-rig-ldead.md )" 'exit-code: unknown' )" yes
echo "   remote session, by the age of its newest file"
rigCheck "foreign dead: record status"                "$( rigHeader "$rigWs/.local/agents/spawned/rig-fdead/rig-fdead.spawn.md" status )" spawn-ended-without-close
rigCheck "foreign dead: item moved to board/review"   "$( rigLoc dispatch-rig-fdead.md )" review
rigCheck "foreign dead: item status"                  "$( rigHeader "$( rigItemFile dispatch-rig-fdead.md )" status )" dispatch-ended-without-close
rigCheck "control: foreign alive keeps its item in running"   "$( rigLoc dispatch-rig-falive.md )" running
echo "   sessions that must stay open"
rigCheck "control: live process keeps its item in running, though its files are 48 h old" "$( rigLoc dispatch-rig-live.md )" running
rigCheck "control: live process, record still spawn-started"  "$( rigHeader "$rigWs/.local/agents/spawned/rig-live/rig-live.spawn.md" status )" spawn-started
rigCheck "control: dead but a file written just now (still closing): item stays"   "$( rigLoc dispatch-rig-lfresh.md )" running
rigCheck "control: dead but a file written just now: record stays"                 "$( rigHeader "$rigWs/.local/agents/spawned/rig-lfresh/rig-lfresh.spawn.md" status )" spawn-started
rigCheck "dead but an open ask against its session: item stays"                    "$( rigLoc dispatch-rig-lask.md )" running
rigCheck "dead but an open ask against its session: record stays"                  "$( rigHeader "$rigWs/.local/agents/spawned/rig-lask/rig-lask.spawn.md" status )" spawn-started
rigCheck "a record with no spawn-id, changed within the stale hours, is not closed" "$( rigHeader "$rigWs/.local/agents/spawned/rig-nospawn/rig-nospawn.spawn.md" status )" spawn-started
rigCheck "control: one with no spawn-id and nothing changed for 48 h is closed, there being no run to measure" "$( rigHeader "$rigWs/.local/agents/spawned/rig-nospawnold/rig-nospawnold.spawn.md" status )" spawn-ended-without-close
rigCheck "and its item stays in running"                                           "$( rigLoc dispatch-rig-nospawn.md )" running
rigCheck "no stdout line opens a review queue or spawn housekeeping section"        "$( rigHeadings "$rigTmp/b2.s1" )" 0
rigCheck "the open records are byte-identical after the scan"                      "$( rigSame "$rigTmp/b2.sums0" "$rigTmp/b2.sums1" )" same
echo "   items whose record is already closed or missing"
rigCheck "that item moved to board/review"                                "$( rigLoc dispatch-rig-crec.md )" review
rigCheck "with the record's outcome as its status"                        "$( rigHeader "$( rigItemFile dispatch-rig-crec.md )" status )" dispatch-succeeded
rigCheck "no record, item older than 24 h: moved to board/review"         "$( rigLoc dispatch-rig-norec-old.md )" review
rigCheck "and closed as ended-without-close"                              "$( rigHeader "$( rigItemFile dispatch-rig-norec-old.md )" status )" dispatch-ended-without-close
rigCheck "control: no record, item young: stays in running"               "$( rigLoc dispatch-rig-norec-new.md )" running
rigCheck "control: and stays dispatch-started"                            "$( rigHeader "$( rigItemFile dispatch-rig-norec-new.md )" status )" dispatch-started
echo "   the 15 minute local window and the session folder signal"
rigCheck "dead, newest file 30 minutes old: closed"                       "$( rigHeader "$rigWs/.local/agents/spawned/rig-l30/rig-l30.spawn.md" status )" spawn-ended-without-close
rigCheck "control: dead, newest file 5 minutes old: still open"           "$( rigHeader "$rigWs/.local/agents/spawned/rig-l5/rig-l5.spawn.md" status )" spawn-started
rigCheck "control: and its item stays in running"                         "$( rigLoc dispatch-rig-l5.md )" running
rigCheck "dead, sessions/<id>/ stale (48 h): closed"                      "$( rigHeader "$rigWs/.local/agents/spawned/rig-sessold/rig-sessold.spawn.md" status )" spawn-ended-without-close
rigCheck "control: dead, sessions/<id>/ written 5 minutes ago: open"      "$( rigHeader "$rigWs/.local/agents/spawned/rig-sessnew/rig-sessnew.spawn.md" status )" spawn-started
rigCheck "control: and its item stays in running"                         "$( rigLoc dispatch-rig-sessnew.md )" running
echo "   nothing on stdout or stderr"
rigCheck "an acting pass prints no housekeeping text on stdout, its lock's nor its scan's" "$( cat "$rigTmp/b2.s1.lock" "$rigTmp/b2.s1" | LC_ALL=C grep -c -i -E 'housekeeping|^closed |closed the record' || : )" 0
rigCheck "with fd 4 closed, the acting pass's housekeeping lines are on its lock's stderr (the daemon line)" "$( [ "$( rigHk "$rigTmp/b2.s1.lock.err" | awk 'END { print NR ; }' )" -ge 5 ] && printf yes || printf no )" yes
rigCheck "control: apart from those lines, its stderr is byte-identical to a pass with nothing to do" "$( rigSameNoHk "$rigTmp/b2.s1.lock.err" "$rigTmp/b1e.s1.lock.err" )" same
rigCheck "and the second pass puts no housekeeping line on stderr"        "$( cat "$rigTmp/b2.s2.lock.err" "$rigTmp/b2.s2.err" | grep '^housekeeping: ' | grep -c -v 'dead line(s) from the live list' || : )" 0
echo "   a close and the reviewer rewrite in the same scan"
rigCheck "the dead dispatch is moved to board/review"                     "$( rigLoc dispatch-rig-ldeadrb.md )" review
rigCheck "its review-by, naming the session just closed, is rewritten in that same scan" "$( rigHeader "$( rigItemFile dispatch-rig-ldeadrb.md )" review-by )" magic-coordinator
echo "   record linked by spawned-by"
rigCheck "the record is closed"                                           "$( rigHeader "$rigWs/.local/agents/spawned/rig-sb/rig-sb.spawn.md" status )" spawn-ended-without-close
rigCheck "its item stays in its own state"                                "$( rigLoc task-rig-sb.md )" running
rigCheck "its item carries the Result block"                              "$( rigHasLine "$( rigItemFile task-rig-sb.md )" '## Result' )" yes
rigCheck "its item status names ended-without-close"                      "$( rigHeader "$( rigItemFile task-rig-sb.md )" status | grep -c 'ended-without-close$' || : )" 1
echo "   registry rows, rebuilt in the same pass"
rigCheck "the unclosed local row is now closed and finished"              "$( rigRegRow "$rigTmp/b2.s1" rig-ldead )" "spawn-ended-without-close finished"
rigCheck "the unclosed foreign row is now closed and finished"            "$( rigRegRow "$rigTmp/b2.s1" rig-fdead )" "spawn-ended-without-close finished"
## A live run's state is its activity word, and a run of another host reads `unclosed`.
rigCheck "control: the live row is untouched and live, its state the activity word" "$( rigRegRow "$rigTmp/b2.s1" rig-live )" "spawn-started thinking"
rigCheck "control: the recent dead row stays unclosed"                    "$( rigRegRow "$rigTmp/b2.s1" rig-lfresh )" "spawn-started unclosed"
rigCheck "control: the foreign alive row stays open, read as unclosed from this host" "$( rigRegRow "$rigTmp/b2.s1" rig-falive )" "spawn-started unclosed"
rigCheck "control: the row with no spawn-id stays unclosed"               "$( rigRegRow "$rigTmp/b2.s1" rig-nospawn )" "spawn-started unclosed"
rigCheck "control: the row with an open ask stays open, unclosed (a run with no process never reads waiting)" "$( rigRegRow "$rigTmp/b2.s1" rig-lask )" "spawn-started unclosed"
echo "   second pass"
rigCheck "a second pass changes nothing"                                  "$( rigSame "$rigTmp/b2.snap1" "$rigTmp/b2.snap2" )" same
rigCheck "and prints no such section either"                                      "$( rigHeadings "$rigTmp/b2.s2" )" 0

echo "-- a CLI that is given no session word: alive it is never closed, dead or its pid taken again it is --"
rigNew b2n
rigSandbox rig-nwlive "$rigHost" spawn-started "run-process: 9000001 Mon_Oct_12_07:00:00_2026" ; rigDispatch rig-nwlive dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-nwlive" 48
rigSandbox rig-nwdead "$rigHost" spawn-started "run-process: 9000002 Mon_Oct_12_07:00:00_2026" ; rigDispatch rig-nwdead dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-nwdead" 48
rigSandbox rig-nwreused "$rigHost" spawn-started "run-process: 9000003 Mon_Oct_12_07:00:00_2026" ; rigDispatch rig-nwreused dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-nwreused" 48
rigSandbox rig-nwword "$rigHost" spawn-started ; rigDispatch rig-nwword dispatch-started ; rigAge "$rigWs/.local/agents/spawned/rig-nwword" 48
rigPass "$rigTmp/b2n.s1"
rigCheck "a live run with no session word reads live by the process its record names, its state the activity word" "$( rigRegRow "$rigTmp/b2n.s1" rig-nwlive )" "spawn-started thinking"
rigCheck "and is not closed, though its files are 48 h old: record and item as they were" "$( rigHeader "$rigWs/.local/agents/spawned/rig-nwlive/rig-nwlive.spawn.md" status ):$( rigLoc dispatch-rig-nwlive.md )" "spawn-started:running"
rigCheck "a dead one is closed: its record, and its item to review" "$( rigHeader "$rigWs/.local/agents/spawned/rig-nwdead/rig-nwdead.spawn.md" status ):$( rigLoc dispatch-rig-nwdead.md )" "spawn-ended-without-close:review"
rigCheck "a pid taken again by another process is not taken for the run: closed too" "$( rigHeader "$rigWs/.local/agents/spawned/rig-nwreused/rig-nwreused.spawn.md" status ):$( rigLoc dispatch-rig-nwreused.md )" "spawn-ended-without-close:review"
rigCheck "control: a record that names no process is judged by the session word, as before: none, so closed" "$( rigHeader "$rigWs/.local/agents/spawned/rig-nwword/rig-nwword.spawn.md" status ):$( rigLoc dispatch-rig-nwword.md )" "spawn-ended-without-close:review"
rigPass "$rigTmp/b2n.s2"
rigCheck "a second pass leaves the live one as it is" "$( rigHeader "$rigWs/.local/agents/spawned/rig-nwlive/rig-nwlive.spawn.md" status ):$( rigLoc dispatch-rig-nwlive.md )" "spawn-started:running"

echo "-- the report: one post to the advance spawn's event-track thread per acting pass, none otherwise --"
rigFake="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/credential-exposure-check.curl.stub.sh"
[ -f "$rigFake" ] || rigRefuse "the fake curl fixture is missing: $rigFake"
mkdir -p "$rigTmp/bin" && cp "$rigFake" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl"
rigPosts(){ ## scenario dir -- how many posts the rig queued for Slack
	rigPostBodies "$1" | grep -c . || :
}
rigPostsAwait(){ ## scenario dir -- a post into a thread is queued and drained apart, so this waits, bounded, for the first one the stub gets
	local awaitLoop=0
	while [ "$awaitLoop" -lt 60 ] && [ "$( rigPosts "$1" )" = 0 ] ; do sleep 0.5 ; awaitLoop=$(( awaitLoop + 1 )) ; done
}
## The pass runs as the spawn rig-advance, whose event-track thread is found by its session's record.
rigPostSetup(){ ## rig name, thread record yes|no -- one rig with a dead local dispatch, a fake curl first on PATH and a spawn sandbox root
	rigNew "$1"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/$1/scenario" "$rigTmp/$1/sandbox"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-token-%s\n' "$$" > "$rigWs/.local/.agents/magic-team.agent.env"
	[ "$2" != yes ] || ( . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.EventTrackThread.decl.include ; AgentsToolsEventTrackThreadRecord rigRecorded rig-advance "$rigWs" CRIG00001:1.000001 ; [ "$rigRecorded" = CRIG00001:1.000001 ] ) || rigRefuse "the thread of rig-advance was not recorded"
	## A thread file in the sandbox, as spawns shared it before, is read by nothing: never 9.000009.
	printf 'CRIG00001:9.000009\n' > "$rigTmp/$1/sandbox/event-track.thread"
	rigExtraEnv=( PATH="$rigTmp/bin:$PATH" RIG_SCENARIO="$rigTmp/$1/scenario" RIG_WS="$rigWs" RIG_MODE=ok RIG_SENTINEL="rig-token-$$" RIG_SENTINEL_B64=none MDAT_SPAWN_SANDBOX_ROOT="$rigTmp/$1/sandbox" MDAT_SPAWN_SESSION_ID=rig-advance )
	rigSandbox rig-d1 "$rigHost" spawn-started ; rigDispatch rig-d1 dispatch-started ; rigAgeMin "$rigWs/.local/agents/spawned/rig-d1" 120
	rigSandbox rig-r1 "$rigHost" spawn-succeeded "exit-code: 0" ; rigItem review task-rig-r1.md task none rig-r1 none
}
rigPostSetup b5 yes
rigCheck "control: the fake curl is first on PATH"                        "$( PATH="$rigTmp/bin:$PATH" command -v curl )" "$rigTmp/bin/curl"
rigPass "$rigTmp/b5.s1"
rigPostsAwait "$rigTmp/b5/scenario"
rigCheck "the acting pass closed the dead dispatch"                       "$( rigLoc dispatch-rig-d1.md )" review
rigCheck "exactly one post reached the thread"                            "$( rigPosts "$rigTmp/b5/scenario" )" 1
rigCheck "the post's text names the closed item"                          "$( rigBoxLines "$rigTmp/b5/scenario" | awk '{ hitCount += gsub( /dispatch-rig-d1\.md/, "&" ) ; } END { printf "%d", hitCount ; }' )" 1
rigCheck "one line per action, each opening with 'housekeeping: ' (the record, the item, the review-by)" "$( rigBoxLines "$rigTmp/b5/scenario" | awk '{ hitCount += gsub( /housekeeping: /, "&" ) ; } END { printf "%d", hitCount ; }' )" 3
rigCheck "the review-by action is one of those lines"                     "$( rigBoxLines "$rigTmp/b5/scenario" | grep -c 'housekeeping: task-rig-r1.md review-by -> magic-coordinator' || : )" 1
rigCheck "the post went to the thread its session's record names"        "$( rigPostBodies "$rigTmp/b5/scenario" | grep -c '1.000001' || : )" 1
rigCheck "and never to one a file of the sandbox names"                   "$( rigPostBodies "$rigTmp/b5/scenario" | grep -c '9.000009' || : )" 0
rigCheck "stdout carries none of the post's text"                         "$( cat "$rigTmp/b5.s1.lock" "$rigTmp/b5.s1" | LC_ALL=C grep -c -i -E 'housekeeping|closed the record' || : )" 0
rigCheck "with fd 4 closed, stderr carries the post's lines (the daemon line), the same set" "$( rigHk "$rigTmp/b5.s1.lock.err" | cmp -s - <( rigLines "$rigTmp/b5/scenario" ) && printf same || printf different )" same
rigPass "$rigTmp/b5.s2"
rigCheck "the second pass posts nothing more"                             "$( rigPosts "$rigTmp/b5/scenario" )" 1
rigPostSetup b6 no
rigPass "$rigTmp/b6.s1"
rigCheck "no thread record: the pass still succeeds and closes the dispatch" "$( rigLoc dispatch-rig-d1.md )" review
rigCheck "no thread record: nothing is posted, the sandbox file notwithstanding"                              "$( rigPosts "$rigTmp/b6/scenario" )" 0
rigCheck "no thread file: apart from the daemon lines stderr is that of a pass with nothing to do, so no error" "$( rigSameNoHk "$rigTmp/b6.s1.lock.err" "$rigTmp/b1e.s1.lock.err" )" same
rigCheck "no thread file: the daemon lines are still on stderr"          "$( rigHk "$rigTmp/b6.s1.lock.err" | awk 'END { print NR ; }' )" 3
rigExtraEnv=()

echo "-- the daemon line: file descriptor 4 carries each report line, and never the agent's output --"
rigPostSetup b7 yes
rigFd4="$rigTmp/b7.fd4" ; : > "$rigFd4"
rigPass "$rigTmp/b7.s1"
rigPostsAwait "$rigTmp/b7/scenario"
rigCheck "the acting pass wrote 3 lines on fd 4"                          "$( awk 'END { print NR ; }' "$rigFd4" )" 3
rigCheck "they are the same lines the event-track stub got"               "$( LC_ALL=C sort "$rigFd4" | cmp -s - <( rigLines "$rigTmp/b7/scenario" ) && printf same || printf different )" same
rigCheck "control: the stub did get a post"                               "$( rigPosts "$rigTmp/b7/scenario" )" 1
rigCheck "stdout carries none of them"                                    "$( cat "$rigTmp/b7.s1.lock" "$rigTmp/b7.s1" | grep -c 'housekeeping: ' || : )" 0
rigCheck "stderr carries none of them"                                    "$( cat "$rigTmp/b7.s1.lock.err" "$rigTmp/b7.s1.err" | grep -c 'housekeeping: ' || : )" 0
rigFd4Sum="$( cksum < "$rigFd4" )"
rigPass "$rigTmp/b7.s2"
rigCheck "second pass: nothing more on fd 4"                              "$( cksum < "$rigFd4" )" "$rigFd4Sum"
rigCheck "second pass: no second post"                                    "$( rigPosts "$rigTmp/b7/scenario" )" 1
rigFd4=""
rigPostSetup b8 yes
rigPass "$rigTmp/b8.s1"
rigPostsAwait "$rigTmp/b8/scenario"
rigCheck "control, fd 4 closed: the call still succeeds and posts once"   "$( rigPosts "$rigTmp/b8/scenario" )" 1
rigCheck "control, fd 4 closed: nothing on stdout"                        "$( cat "$rigTmp/b8.s1.lock" "$rigTmp/b8.s1" | grep -c 'housekeeping: ' || : )" 0
rigCheck "control, fd 4 closed: the lines go to stderr instead, the same set the stub got" "$( rigHk "$rigTmp/b8.s1.lock.err" | cmp -s - <( rigLines "$rigTmp/b8/scenario" ) && printf same || printf different )" same
rigCheck "control, fd 4 closed: apart from those lines stderr is that of a pass with nothing to do" "$( rigSameNoHk "$rigTmp/b8.s1.lock.err" "$rigTmp/b1e.s1.lock.err" )" same
rigExtraEnv=()
echo "   the final GC reports to fd 4 too"
rigNew b9
rigSp="$rigWs/.local/agents/spawned"
rigItem processed dispatch-rig-fd.md dispatch dispatch-succeeded none rig-fd ; touch -t 202001010000 "$rigData/board/processed/dispatch-rig-fd.md"
rigDone rig-fd 0 yes
rigFd4="$rigTmp/b9.fd4" ; : > "$rigFd4"
rigRun "$rigTmp/b9.g1" --intern-team-data-final-gc-deletion magic-coordinator
rigCheck "the GC removed the item and its folder"                         "$( rigLoc dispatch-rig-fd.md ) $( rigPresent "$rigSp/rig-fd" )" "not-found gone"
rigCheck "fd 4 holds its report line, naming the folder"                  "$( grep -c '^housekeeping: .*rig-fd' "$rigFd4" || : )" 1
rigCheck "stdout and stderr carry no housekeeping: line"                  "$( cat "$rigTmp/b9.g1" "$rigTmp/b9.g1.err" | grep -c 'housekeeping: ' || : )" 0
rigFd4=""
rigNew b9c
rigSp="$rigWs/.local/agents/spawned"
rigItem processed dispatch-rig-fd.md dispatch dispatch-succeeded none rig-fd ; touch -t 202001010000 "$rigData/board/processed/dispatch-rig-fd.md"
rigDone rig-fd 0 yes
rigRun "$rigTmp/b9c.g1" --intern-team-data-final-gc-deletion magic-coordinator
rigCheck "control, fd 4 closed: the same GC removes the same folder"     "$( rigLoc dispatch-rig-fd.md ) $( rigPresent "$rigSp/rig-fd" )" "not-found gone"
rigCheck "control, fd 4 closed: stdout is the same as with fd 4 open"     "$( rigSame "$rigTmp/b9.g1" "$rigTmp/b9c.g1" )" same
rigCheck "control, fd 4 closed: apart from the daemon lines stderr is the same" "$( rigSameNoHk "$rigTmp/b9.g1.err" "$rigTmp/b9c.g1.err" )" same
rigCheck "control, fd 4 closed: the daemon lines are on stderr, the set fd 4 got" "$( rigHk "$rigTmp/b9c.g1.err" | cmp -s - <( rigHk "$rigTmp/b9.fd4" ) && printf same || printf different )" same

echo "   AgentsToolsSpawnSandboxToolsDaemonLine itself"
rigDl="$( grep -l '^AgentsToolsSpawnSandboxToolsDaemonLine()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.*.include 2> /dev/null | sed -n 1p )" || :
rigCheck "the function is defined in an include of this package"          "$( [ -n "$rigDl" ] && printf yes || printf no )" yes
if [ -n "$rigDl" ] ; then
	bash -c 'MDSC_CMD=rig ; . "$1" ; AgentsToolsSpawnSandboxToolsDaemonLine "housekeeping: probe"' rig "$rigDl" 4>&- 2> "$rigTmp/dl.err.closed" > "$rigTmp/dl.out.closed"
	bash -c 'MDSC_CMD=rig ; . "$1" ; AgentsToolsSpawnSandboxToolsDaemonLine "housekeeping: probe"' rig "$rigDl" 4> "$rigTmp/dl.fd4" 2> "$rigTmp/dl.err.open" > "$rigTmp/dl.out.open"
	rigCheck "control: with fd 4 open, the line is on fd 4"               "$( grep -c -x 'housekeeping: probe' "$rigTmp/dl.fd4" || : )" 1
	rigCheck "with fd 4 closed, the line is on stderr"                    "$( grep -c -x 'housekeeping: probe' "$rigTmp/dl.err.closed" || : )" 1
	rigCheck "with fd 4 closed, stderr holds that line and nothing else"  "$( awk 'END { print NR ; }' "$rigTmp/dl.err.closed" )" 1
	rigCheck "with fd 4 closed, stdout stays empty"                       "$( awk 'END { print NR ; }' "$rigTmp/dl.out.closed" )" 0
	rigCheck "with fd 4 open, stderr and stdout stay empty"               "$( awk 'END { print NR ; }' "$rigTmp/dl.err.open" "$rigTmp/dl.out.open" )" 0
fi

echo "   the wrapper keeps fd 4 on the caller's stderr"
## 4>&2 must come before a launch line's first stderr redirection, 2>&<fd> or 2>>
rigCheck "the 6 execute and background launch sites (each with and without --workspace) each have 4>&2 before their stderr redirection" "$( awk -v siteMark='--intern-mcp-execute' -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsAdvanceScanKeptFdOrder.awk" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.InternMcpRequest*.decl.include )" "6 6"
rigDir4="$rigTmp/fd4wrap" ; mkdir -p "$rigDir4"
bash -c '( sh -c "echo out ; echo err >&2 ; echo diag >&4" ) 4>&2 > "$1" 2>&1' rig "$rigDir4/f1" 2> "$rigDir4/outer1"
rigCheck "mini-rig, 4>&2 first: the result file holds out and err only"   "$( LC_ALL=C tr '\n' ' ' < "$rigDir4/f1" )" "out err "
rigCheck "mini-rig, 4>&2 first: the outer stderr holds diag"              "$( LC_ALL=C tr '\n' ' ' < "$rigDir4/outer1" )" "diag "
bash -c '( sh -c "echo out ; echo err >&2 ; echo diag >&4" ) > "$1" 2>&1 4>&2' rig "$rigDir4/f2" 2> "$rigDir4/outer2"
rigCheck "control, order reversed: diag lands in the result file, so the rig can fail" "$( LC_ALL=C grep -c -x diag "$rigDir4/f2" || : )" 1
rigCheck "control, order reversed: the outer stderr is empty"             "$( awk 'END { print NR ; }' "$rigDir4/outer2" )" 0

echo "   a spawned child never inherits fd 4"
set -- "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.InternOpAgentSpawnProxyRun.exec.include ; rigSpawnInc="$1"
rigCheck "the 4 console launch sites that redirect their own output each close fd 4 with 4>&-" "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsAdvanceScanLaunchCloses.awk" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.*SpawnProxy*.include )" "4 4"
rigCheck "the fifth, the detached subshell's console, sits in a subshell whose closing line closes fd 4" "$( grep -c -F ') >> "$outputFile" 2>&1 4>&- &' "$rigSpawnInc" || : )" 1
## Close steps and the handback retry share the session log, so every writer appends.
rigCheck "every writer of the session log appends: three appending, none truncating" "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsAdvanceScanLogWriters.awk" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.*SpawnProxy*.include )" "3 0"
rigNew b10 ; rigSp="$rigWs/.local/agents/spawned"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/b10/skills/rig-member" "$rigTmp/b10/home" "$rigWs/source/rigrepo/rigpkg"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' > "$rigWs/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
printf '# rigpkg\n' > "$rigWs/source/rigrepo/rigpkg/MAGIC.md" ; : > "$rigWs/source/rigrepo/rigpkg/file.sh" ; printf '# workspace\n' > "$rigWs/MAGIC.md"
printf '# rig armed\n' > "$rigTmp/b10/skills/rig-member/rig-member.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/b10/skills/rig-member/rig-member.basic.md"
## A stand-in console stays, five seconds at most, until the launcher has kept it on the record.
rigKept=". '$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/advance-input-scan.console-kept.sh'"
printf '#!/bin/sh\n## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)\ncat > /dev/null\nprintf "rig\\n" > "$MDAT_SPAWN_LAUNCH_MARKER"\n%s\nif [ -e /dev/fd/4 ] ; then echo open > "%s/b10/fd4.seen" ; else echo closed > "%s/b10/fd4.seen" ; fi\necho deliverable > "$MDAT_SPAWN_SANDBOX_ROOT/output/result.txt"\n' "$rigKept" "$rigTmp" "$rigTmp" > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"
printf 'Work on rigrepo/rigpkg/file.sh following rig-member.armed.md.\n' \
	| env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/b10/home" PATH="$rigTmp/ps-bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/b10/skills" RIG_TMP="$rigTmp" RIG_FN="$rigTool" RIG_FD4="$rigTmp/b10/fd4.parent" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			exec 4> "$RIG_FD4"
			cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy rig-member --dispatch-doc:create --wait
		' > "$rigTmp/b10/spawn.out" 2> "$rigTmp/b10/spawn.err"
[ -f "$rigTmp/b10/fd4.seen" ] || rigRefuse "the fake console never ran, so fd 4 was never observed: $( tail -3 "$rigTmp/b10/spawn.err" )"
printf '#!/bin/sh\nif [ -e /dev/fd/4 ] ; then echo open ; else echo closed ; fi\n' > "$rigTmp/b10/probe.sh" ; chmod +x "$rigTmp/b10/probe.sh"
rigCheck "control: a child started with fd 4 open does list it"          "$( bash -c 'exec 4> "$1" ; "$2"' rig "$rigTmp/b10/fd4.ctl" "$rigTmp/b10/probe.sh" )" open
rigCheck "a console launched by the spawn proxy, with fd 4 open in its caller, does not"  "$( < "$rigTmp/b10/fd4.seen" )" closed
rigCheck "the launcher kept the process it started on the spawn's record, its pid and when it began" "$( LC_ALL=C grep -l -E '^run-process: [0-9]+ [^ ]+$' "$rigSp"/*/*.spawn.md 2> /dev/null | awk 'END { print NR ; }' )" 1
rm -f "$rigTmp/b10/fd4.seen"
printf 'Work on rigrepo/rigpkg/file.sh following rig-member.armed.md.\n' \
	| env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/b10/home" PATH="$rigTmp/ps-bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/b10/skills" RIG_TMP="$rigTmp" RIG_FN="$rigTool" RIG_FD4="$rigTmp/b10/fd4.parent" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			exec 4> "$RIG_FD4"
			cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy rig-member --dispatch-doc:create
		' > "$rigTmp/b10/spawn2.out" 2> "$rigTmp/b10/spawn2.err"
## Not waited for by the proxy, so this waits for the detached spawn's own close: the record leaving spawn-started.
rigWaitLoop=0
while [ "$rigWaitLoop" -lt 120 ] && { [ ! -f "$rigTmp/b10/fd4.seen" ] || grep -q -l 'status: spawn-started' "$rigSp"/*/*.spawn.md 2> /dev/null ; } ; do
	sleep 0.5 ; rigWaitLoop=$(( rigWaitLoop + 1 ))
done
[ -f "$rigTmp/b10/fd4.seen" ] || rigRefuse "the detached fake console never ran: $( tail -3 "$rigTmp/b10/spawn2.err" )"
rigCheck "a console launched by the detached branch does not list fd 4 either"  "$( < "$rigTmp/b10/fd4.seen" )" closed

echo "   the detached branch starts its console in the background and waits for it: what a caller relies on is as before"
## One detached spawn on a stand-in console, never a real CLI.
rigAsync(){ ## variable for the record it left, case name, the console's own lines
	local asyncBefore asyncFile asyncRecord=""
	printf '#!/bin/sh\n## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)\ncat > /dev/null\nprintf "rig\\n" > "$MDAT_SPAWN_LAUNCH_MARKER"\n%s\n%s\n' "$rigKept" "$3" > "$rigWs/DistroAgentsConsole.sh"
	chmod +x "$rigWs/DistroAgentsConsole.sh"
	printf -v asyncBefore '%s\n' "$rigSp"/*/*.spawn.md
	printf 'Work on rigrepo/rigpkg/file.sh following rig-member.armed.md.\n' \
		| env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/b10/home" PATH="$rigTmp/ps-bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
			MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/b10/skills" RIG_TMP="$rigTmp" RIG_FN="$rigTool" \
			bash -c '
				case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
				case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
				cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy rig-member --dispatch-doc:create
			' > "$rigTmp/b10/async-$2.out" 2> "$rigTmp/b10/async-$2.err"
	for asyncFile in "$rigSp"/*/*.spawn.md ; do
		case $'\n'"$asyncBefore"$'\n' in *$'\n'"$asyncFile"$'\n'*) ;; *) asyncRecord="$asyncFile" ;; esac
	done
	[ -n "$asyncRecord" ] || rigRefuse "the detached spawn left no record: $( tail -3 "$rigTmp/b10/async-$2.err" )"
	printf -v "$1" '%s' "$asyncRecord"
}
rigAsyncEnded(){ ## -- waits, up to a minute, for that record to leave spawn-started
	local endedLeft=120
	while [ "$endedLeft" -gt 0 ] && [ "$( rigHeader "$rigAsyncRecord" status )" = spawn-started ] ; do sleep 0.5 ; endedLeft=$(( endedLeft - 1 )) ; done
}
## Whether the one rule takes that spawn for running: asked as the review flow and the accept dismissal ask it.
rigAsyncRuns(){
	( PATH="$rigTmp/ps-bin:$PATH" ; MMDAPP="$rigWs" ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.Registries.decl.include ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.RunProcesses.decl.include ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.RunState.decl.include ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.RunLeft.decl.include ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.RunRecords.decl.include ; rigAsyncId="${rigAsyncRecord##*/}" ; AgentsToolsSpawnRuns "${rigAsyncId%.spawn.md}" "$rigAsyncRecord" && printf running || printf not-running )
}
rigAsync rigAsyncRecord exit7 'echo first-on-stdout ; echo second-on-stderr >&2 ; echo third-on-stdout ; exit 7'
rigAsyncEnded
rigCheck "its exit status is the run's own, kept on the record"          "$( rigHeader "$rigAsyncRecord" exit-code )" 7
rigCheck "its output is in the order the run wrote it, both streams"     "$( LC_ALL=C grep -h -o -e first-on-stdout -e second-on-stderr -e third-on-stdout "$( sed -n '/^OUTPUT_FILE=/ { s///p ; q ; }' "$rigTmp/b10/async-exit7.out" )" 2> /dev/null | LC_ALL=C tr '\n' ' ' )" "first-on-stdout second-on-stderr third-on-stdout "
rigCheck "the record keeps the process the launch started"               "$( LC_ALL=C grep -c -E '^run-process: [0-9]+ [^ ]+$' "$rigAsyncRecord" )" 1
rigCheck "a run that has ended is not running"                           "$( rigAsyncRuns )" not-running
## A stand-in that carries no session word on its command line, and stays: the process the record names is the console itself.
rm -f "$rigTmp/b10/console.pid"
rigAsync rigAsyncRecord term "echo \"\$\$\" > '$rigTmp/b10/console.pid' ; exec sleep 120"
rigWaitLoop=0
while [ "$rigWaitLoop" -lt 60 ] && [ ! -s "$rigTmp/b10/console.pid" ] ; do sleep 0.5 ; rigWaitLoop=$(( rigWaitLoop + 1 )) ; done
[ -s "$rigTmp/b10/console.pid" ] || rigRefuse "the stand-in console never ran: $( tail -3 "$rigTmp/b10/async-term.err" )"
rigProcNote "$( < "$rigTmp/b10/console.pid" )"
rigCheck "the process the record names is the console the launcher started" "$( rigHeader "$rigAsyncRecord" run-process | awk '{ print $1 ; }' )" "$( < "$rigTmp/b10/console.pid" )"
rigCheck "a live run with no session word on its command line, and in no process list of the rig, is running by that process" \
	"$( grep -c -F -- "$( < "$rigTmp/b10/console.pid" ) " "$rigTmp/ps.list" ):$( rigAsyncRuns )" "0:running"
rigProcSignal TERM "$( < "$rigTmp/b10/console.pid" )" || :
rigAsyncEnded
rigCheck "a TERM sent to that process ends the run, and its exit status is the signal's" "$( rigHeader "$rigAsyncRecord" exit-code )" 143
rigCheck "and it is no longer running"                                    "$( rigAsyncRuns )" not-running

echo "   a Slack that is not set up never fails the scan"
rigPostSetup b11 yes
rigExtraEnv+=( RIG_MODE=fail )
rigPass "$rigTmp/b11.s1"
rigCheck "the post is refused by the fake Slack and the pass still succeeds, closing the dispatch" "$( rigLoc dispatch-rig-d1.md )" review
rigCheck "the daemon lines are still on stderr"                           "$( rigHk "$rigTmp/b11.s1.lock.err" | awk 'END { print NR ; }' )" 3
rigCheck "and no error line besides the known context noise"              "$( rigNoHk "$rigTmp/b11.s1.lock.err" | cmp -s - <( rigNoHk "$rigTmp/b1e.s1.lock.err" ) && printf same || printf different )" same
rigExtraEnv=()

echo "-- execute: merge_stderr puts a script's stderr in the result, or leaves it on the daemon side --"
rigMcpOpen(){ ## name -- a real stdio server of its own, its stdin a fifo kept open on fd 7
	rigMd="$rigTmp/mcp.$1" ; mkdir -p "$rigMd/ws/.local/temp" ; mkfifo "$rigMd/in"
	( cd "$rigMd/ws" && env -u MDAT_SPAWN_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT MMDAPP="$rigMd/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash "$rigTool" --intern-mcp-server --run 2> "$rigMd/server.err" ) < "$rigMd/in" > "$rigMd/replies" &
	rigMcpPid=$!
	exec 7> "$rigMd/in"
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"rig","version":"1"}}}' '{"jsonrpc":"2.0","method":"notifications/initialized"}' >&7
	rigMcpAwait 1
}
rigMcpAwait(){ ## id -- waits, bounded, for that reply
	local awaitLoop=0
	while [ "$awaitLoop" -lt 200 ] && ! LC_ALL=C grep -q "\"id\":$1," "$rigMd/replies" 2> /dev/null ; do sleep 0.2 ; awaitLoop=$(( awaitLoop + 1 )) ; done
	LC_ALL=C grep -q "\"id\":$1," "$rigMd/replies" || rigRefuse "the server gave no reply to request $1: $( tail -2 "$rigMd/server.err" )"
}
rigMcpCall(){ ## id, tool, arguments object -- sends one tools/call and waits for its reply
	printf '{"jsonrpc":"2.0","id":%s,"method":"tools/call","params":{"name":"%s","arguments":%s}}\n' "$1" "$2" "$3" >&7
	rigMcpAwait "$1"
}
rigMcpText(){ ## id -- the text of that reply, newlines still written as \n, its date item left out
	LC_ALL=C grep "\"id\":$1," "$rigMd/replies" | rigReplyBare | sed -n '/.*"text":"\(.*\)"}\],"isError".*/ { s//\1/p ; q ; }'
}
rigMcpClose(){
	local closeLoop=0
	exec 7>&-
	while [ "$closeLoop" -lt 50 ] && kill -0 "$rigMcpPid" 2> /dev/null ; do sleep 0.2 ; closeLoop=$(( closeLoop + 1 )) ; done
	kill "$rigMcpPid" 2> /dev/null || : ; wait "$rigMcpPid" 2> /dev/null || :
}
rigMcpOpen m1
printf '{"jsonrpc":"2.0","id":2,"method":"tools/list"}\n' >&7 ; rigMcpAwait 2
rigCheck "the execute tool's schema declares merge_stderr as a boolean"   "$( awk '/"id":2,/ && /"merge_stderr":\{"type":"boolean"/ { hitCount++ ; } END { printf "%d", hitCount ; }' "$rigMd/replies" )" 1
rigMcpCall 3 execute '{"command":"echo rigout ; echo errdefault >&2"}'
rigCheck "default (no argument): stderr is in the result"                 "$( rigMcpText 3 )" 'rigout\nerrdefault'
rigMcpCall 4 execute '{"command":"echo rigout ; echo errtrue >&2","merge_stderr":true}'
rigCheck "merge_stderr true: stderr is in the result"                     "$( rigMcpText 4 )" 'rigout\nerrtrue'
rigMcpCall 5 execute '{"command":"echo rigout ; echo errfalse >&2","merge_stderr":false}'
rigCheck "merge_stderr false: only stdout is in the result"               "$( rigMcpText 5 )" 'rigout'
rigCheck "control: with false the stderr is not lost, it is on the server's own stderr" "$( grep -c -x 'errfalse' "$rigMd/server.err" || : )" 1
rigCheck "control: with true it was not on the server's own stderr"       "$( grep -c -x 'errtrue' "$rigMd/server.err" || : )" 0
rigMcpCall 6 execute '{"command":"echo rigout ; echo errstr >&2","merge_stderr":"no"}'
rigCheck "only the literal false changes anything: any other value merges" "$( rigMcpText 6 )" 'rigout\nerrstr'
rigMcpCall 7 execute '{"command":"{ echo rigout ; echo errown >&2 ; } 2>&1","merge_stderr":true}'
rigMcpCall 8 execute '{"command":"{ echo rigout ; echo errown >&2 ; } 2>&1","merge_stderr":false}'
rigCheck "a script with its own 2>&1: the result with true"                "$( rigMcpText 7 )" 'rigout\nerrown'
rigCheck "a script with its own 2>&1: the result with false is the same"   "$( rigMcpText 8 )" "$( rigMcpText 7 )"
rigCheck "and nothing of it reached the server's own stderr"              "$( grep -c -x 'errown' "$rigMd/server.err" || : )" 0
echo "   background execute"
## A background execute is a task: process-N.out, .err and .status in the session's processes/ folder.
rigMcpBg(){ ## first id, merge value, marker -- starts a background task, waits for its end, prints its out, err and status
	local bgId="$1" bgTask bgLoop=0 bgOut bgRun=""
	## The script sleeps so the one-second grace sees it still running, and the background start returns its task handle.
	rigMcpCall "$bgId" execute "{\"command\":\"sleep 2 ; echo rigout ; echo $3 >&2\",\"background\":true,\"merge_stderr\":$2}"
	bgTask="$( rigMcpText "$bgId" | LC_ALL=C sed -n 's/^TASK-ID=\(process-[0-9]*\).*/\1/p' )"
	[ -n "$bgTask" ] || rigRefuse "no task handle in the background start reply: $( rigMcpText "$bgId" )"
	for bgOut in "$rigMd"/ws/.local/agents/sessions/*/processes/"$bgTask".out ; do
		[ -f "$bgOut" ] || continue
		bgRun="${bgOut%.out}" ; break
	done
	[ -n "$bgRun" ] || rigRefuse "no task files for $bgTask under $rigMd/ws/.local/agents/sessions/*/processes"
	while [ "$bgLoop" -lt 40 ] && [ ! -f "$bgRun.status" ] ; do sleep 0.3 ; bgLoop=$(( bgLoop + 1 )) ; done
	printf 'OUT:%s\nERR:%s\nSTATUS:%s\n' "$( < "$bgRun.out" )" "$( < "$bgRun.err" )" "$( cat "$bgRun.status" 2> /dev/null )"
}
rigBgFalse="$( rigMcpBg 20 false errbgfalse )"
rigCheck "background with false: the task's out has the stdout"            "$( printf '%s\n' "$rigBgFalse" | grep -c -x 'OUT:rigout' || : )" 1
rigCheck "background with false: the task's out has no stderr"             "$( printf '%s\n' "$rigBgFalse" | grep -c -F 'OUT:errbgfalse' || : )" 0
rigCheck "background with false: the task ended, with its exit status"     "$( printf '%s\n' "$rigBgFalse" | grep -c -x 'STATUS:0' || : )" 1
rigCheck "background with false: the stderr is in the task's err file"     "$( printf '%s\n' "$rigBgFalse" | grep -c -x 'ERR:errbgfalse' || : )" 1
rigBgTrue="$( rigMcpBg 21 true errbgtrue )"
rigCheck "control, background with true: the task's out has the stderr"    "$( printf '%s\n' "$rigBgTrue" | grep -c -x 'errbgtrue' || : )" 1
rigCheck "control, background with true: the task's err file is empty"     "$( printf '%s\n' "$rigBgTrue" | grep -c -x 'ERR:' || : )" 1
rigMcpClose

echo "-- stage 2: the daemon line, exit codes in both merge modes, and the withdrawn filter's names --"
echo "   bash: $( bash --version | sed -n 1p ) (the rig runs every script below under this bash)"
## A copy of this package with one throwaway op, so the daemon line is measured through the real entry point.
rigCopyOrigin="$rigTmp/s2origin"
mkdir -p "$rigCopyOrigin/myx"
for rigEntry in "$MDLT_ORIGIN"/* ; do [ "${rigEntry##*/}" = myx ] || rigCopyTree "$rigEntry" "$rigCopyOrigin/${rigEntry##*/}" ; done
for rigEntry in "$MDLT_ORIGIN"/myx/* ; do [ "${rigEntry##*/}" = myx.distro-agents ] || rigCopyTree "$rigEntry" "$rigCopyOrigin/myx/${rigEntry##*/}" ; done
rigCopyTree "$MDLT_ORIGIN/myx/myx.distro-agents" "$rigCopyOrigin/myx/myx.distro-agents" || rigRefuse "the rig origin could not copy myx.distro-agents"
rigCopyTool="$rigCopyOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigArmLine='		--rig-daemon) . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SpawnSandbox.decl.include ; AgentsToolsSpawnSandboxToolsDaemonLine "housekeeping: rig-daemon" ; echo "daemon-op-stdout" ; return 0 ;;' \
	awk '{ print ; } !armsDone && $0 == "\tcase \"$1\" in" { print ENVIRON["rigArmLine"] ; armsDone = 1 ; }' "$rigCopyTool" > "$rigCopyTool.new" && mv "$rigCopyTool.new" "$rigCopyTool" && chmod +x "$rigCopyTool"
rigCheck "control: the throwaway op is in the rig copy's dispatcher"      "$( grep -c -e '--rig-daemon)' "$rigCopyTool" || : )" 1
rigNew s2
rigS2(){ ## result prefix, fd4 (open|closed), arguments... -- one call; <prefix>.out .err .fd4 .rc
	local s2Prefix="$1" s2Fd4="$2" s2Rc=0 ; shift 2
	: > "$s2Prefix.fd4"
	if [ "$s2Fd4" = open ] ; then
		( cd "$rigWs" && env -u MDAT_SKILLSET_ROOT HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$rigCopyOrigin" MDAT_DATA_ROOT="$rigData" bash "$rigCopyTool" "$@" ) > "$s2Prefix.out" 2> "$s2Prefix.err" 4>> "$s2Prefix.fd4" || s2Rc=$?
	else
		( cd "$rigWs" && env -u MDAT_SKILLSET_ROOT HOME="$rigHome" MMDAPP="$rigWs" MDLT_ORIGIN="$rigCopyOrigin" MDAT_DATA_ROOT="$rigData" bash "$rigCopyTool" "$@" ) > "$s2Prefix.out" 2> "$s2Prefix.err" 4>&- || s2Rc=$?
	fi
	printf '%s' "$s2Rc" > "$s2Prefix.rc"
}
rigCountOf(){ ## file, fixed text -- how many lines of the file contain it
	grep -c -F -- "$2" "$1" 2> /dev/null || :
}
echo "   the daemon line"
rigS2 "$rigTmp/s2j" open --rig-daemon
rigCheck "fd 4 open: the line is on fd 4"                                 "$( grep -c -x 'housekeeping: rig-daemon' "$rigTmp/s2j.fd4" || : )" 1
rigCheck "fd 4 open: it is not on stdout"                                 "$( rigCountOf "$rigTmp/s2j.out" 'housekeeping: rig-daemon' )" 0
rigCheck "fd 4 open: it is not on stderr"                                 "$( rigCountOf "$rigTmp/s2j.err" 'housekeeping: rig-daemon' )" 0
rigCheck "control: the op's own stdout is there"                          "$( grep -c -x 'daemon-op-stdout' "$rigTmp/s2j.out" || : )" 1
rigS2 "$rigTmp/s2l" closed --rig-daemon
rigCheck "fd 4 closed: the line is on stderr"                             "$( grep -c -x 'housekeeping: rig-daemon' "$rigTmp/s2l.err" || : )" 1
rigCheck "fd 4 closed: and never on stdout"                               "$( rigCountOf "$rigTmp/s2l.out" 'housekeeping: rig-daemon' )" 0
rigCheck "fd 4 closed: stdout is the op's own line and nothing else"      "$( LC_ALL=C grep -c . "$rigTmp/s2l.out" || : )" 1
echo "   the daemon line function alone, under /bin/sh, bash 3.2, bash --posix and dash (fd 4 closed, a file, read-only)"
rigDlFn="$rigTmp/daemonline.fn.sh"
awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsAdvanceScanFunctionCut.awk" "$rigDl" > "$rigDlFn"
rigCheck "control: the function text was cut out of the include"          "$( grep -c '^AgentsToolsSpawnSandboxToolsDaemonLine()' "$rigDlFn" || : )" 1
printf 'unchanged\n' > "$rigTmp/dl.ro"
rigDlRun(){ ## label, fd 4 mode (closed|file|ro), shell and its options... -- <label>.out .err .status; the shell's own status line says it lived on
	local dlLabel="$1" dlMode="$2" ; shift 2
	: > "$rigTmp/dl.$dlLabel.rw"
	case "$dlMode" in
		closed) "$@" -c '. "$1" ; AgentsToolsSpawnSandboxToolsDaemonLine "housekeeping: probe" ; echo "status=$? alive" > "$2"' x "$rigDlFn" "$rigTmp/dl.$dlLabel.status" 4>&- > "$rigTmp/dl.$dlLabel.out" 2> "$rigTmp/dl.$dlLabel.err" ;;
		file)   "$@" -c '. "$1" ; AgentsToolsSpawnSandboxToolsDaemonLine "housekeeping: probe" ; echo "status=$? alive" > "$2"' x "$rigDlFn" "$rigTmp/dl.$dlLabel.status" 4>> "$rigTmp/dl.$dlLabel.rw" > "$rigTmp/dl.$dlLabel.out" 2> "$rigTmp/dl.$dlLabel.err" ;;
		ro)     "$@" -c '. "$1" ; AgentsToolsSpawnSandboxToolsDaemonLine "housekeeping: probe" ; echo "status=$? alive" > "$2"' x "$rigDlFn" "$rigTmp/dl.$dlLabel.status" 4< "$rigTmp/dl.ro" > "$rigTmp/dl.$dlLabel.out" 2> "$rigTmp/dl.$dlLabel.err" ;;
	esac
}
## The old bash a system keeps at /bin (macOS: 3.2) where there is one, else the bash this check runs in.
rigDlBash=/bin/bash ; [ -x "$rigDlBash" ] || rigDlBash="$BASH"
for rigDlSpec in "sh:/bin/sh" "bash:$rigDlBash" "bash-posix:$rigDlBash --posix" "dash:/bin/dash" ; do
	rigDlName="${rigDlSpec%%:*}" ; rigDlCmd="${rigDlSpec#*:}"
	[ -x "${rigDlCmd%% *}" ] || { rigCheck "${rigDlCmd%% *} exists on this machine" no yes ; continue ; }
	rigDlRun "$rigDlName.c" closed $rigDlCmd
	rigCheck "[$rigDlName] fd 4 closed: the line is on stderr once"        "$( grep -c -x 'housekeeping: probe' "$rigTmp/dl.$rigDlName.c.err" || : )" 1
	rigCheck "[$rigDlName] fd 4 closed: nothing on stdout"                 "$( awk 'END { print NR ; }' "$rigTmp/dl.$rigDlName.c.out" )" 0
	rigCheck "[$rigDlName] fd 4 closed: status 0 and the shell is alive"   "$( cat "$rigTmp/dl.$rigDlName.c.status" 2> /dev/null )" "status=0 alive"
	rigDlRun "$rigDlName.f" file $rigDlCmd
	rigCheck "[$rigDlName] fd 4 open to a file: the line is in the file once" "$( grep -c -x 'housekeeping: probe' "$rigTmp/dl.$rigDlName.f.rw" || : )" 1
	rigCheck "[$rigDlName] fd 4 open to a file: nothing on stdout or stderr" "$( awk 'END { print NR ; }' "$rigTmp/dl.$rigDlName.f.out" "$rigTmp/dl.$rigDlName.f.err" )" 0
	rigCheck "[$rigDlName] fd 4 open to a file: status 0 and alive"        "$( cat "$rigTmp/dl.$rigDlName.f.status" 2> /dev/null )" "status=0 alive"
	rigDlRun "$rigDlName.r" ro $rigDlCmd
	rigCheck "[$rigDlName] fd 4 read-only: the line is on stderr once"     "$( grep -c -x 'housekeeping: probe' "$rigTmp/dl.$rigDlName.r.err" || : )" 1
	rigCheck "[$rigDlName] fd 4 read-only: nothing on stdout"              "$( awk 'END { print NR ; }' "$rigTmp/dl.$rigDlName.r.out" )" 0
	rigCheck "[$rigDlName] fd 4 read-only: status 0 and alive"             "$( cat "$rigTmp/dl.$rigDlName.r.status" 2> /dev/null )" "status=0 alive"
done
rigCheck "and the read-only file was left as it was"                       "$( < "$rigTmp/dl.ro" )" unchanged
echo "   exit status is the same whether stderr is merged or not"
rigNew s2rc
rigMcpOpen m3
rigCall=40
for rigMerge in true false ; do
	rigCall=$(( rigCall + 1 ))
	rigMcpCall "$rigCall" execute "{\"command\":\"DistroAgentsTools --intern-op-work-duty-input-scan magic-coordinator --bad 2> /dev/null ; echo rc=\$?\",\"merge_stderr\":$rigMerge}"
	rigCheck "a failing op, merge_stderr $rigMerge: it exits 1"           "$( rigMcpText "$rigCall" | grep -c 'rc=1$' || : )" 1
	rigCall=$(( rigCall + 1 ))
	rigMcpCall "$rigCall" execute "{\"command\":\"MDAT_DATA_ROOT=$rigData DistroAgentsTools --intern-team-data-final-gc-deletion magic-coordinator 2> /dev/null ; echo rc=\$?\",\"merge_stderr\":$rigMerge}"
	rigCheck "an op with nothing to do, merge_stderr $rigMerge: it exits 2" "$( rigMcpText "$rigCall" | grep -c 'rc=2$' || : )" 1
	rigCall=$(( rigCall + 1 ))
	rigItem processed "dispatch-rig-rc-$rigCall.md" dispatch dispatch-succeeded none none ; touch -t 202001010000 "$rigData/board/processed/dispatch-rig-rc-$rigCall.md"
	rigMcpCall "$rigCall" execute "{\"command\":\"MDAT_DATA_ROOT=$rigData DistroAgentsTools --intern-team-data-final-gc-deletion magic-coordinator 2> /dev/null ; echo rc=\$?\",\"merge_stderr\":$rigMerge}"
	rigCheck "an op that deletes something, merge_stderr $rigMerge: it exits 0"        "$( rigMcpText "$rigCall" | grep -c 'rc=0$' || : )" 1
done
rigMcpClose
echo "   the withdrawn filter's names are gone from the package"
rigNameA="MDAT_TOOLS_""NESTED" ; rigNameB="MDAT_MCP_STDERR_""MERGE"
rigNameScan(){ ## directory -- how many files under it carry either name, this check's own file excluded
	grep -r -l --exclude-dir=.git --exclude='AgentsAdvanceInputScanStatesCheck.test.sh' -e "$rigNameA" -e "$rigNameB" "$1" 2> /dev/null | awk 'END { print NR ; }'
}
mkdir -p "$rigTmp/namectl" ; printf 'x %s y\n' "$rigNameA" > "$rigTmp/namectl/probe.txt"
rigCheck "control: the same scan finds a name in a temp file that carries it" "$( rigNameScan "$rigTmp/namectl" )" 1
rigCheck "neither name appears anywhere in the package's code"            "$( rigNameScan "$MDLT_ORIGIN/myx/myx.distro-agents" )" 0

echo "-- processed-item GC: a deleted board or trash item takes its sandbox folder, nothing else goes, twice --"
rigNew b4
rigGc(){ ## run number
	rigRun "$rigTmp/b4.g$1" --intern-team-data-final-gc-deletion magic-coordinator
}
rigProcessed(){ ## session id, spawn-id or none -- an aged processed dispatch item
	{
		printf -- '---\ntype: dispatch\nowner: rig-member\nstatus: dispatch-succeeded\n'
		[ "$2" = none ] || printf 'spawn-id: %s\n' "$2"
		printf -- '---\n\nrig item\n'
	} | rigStoreItem "$rigData" board processed "dispatch-$1.md"
	touch -t 202001010000 "$rigData/board/processed/dispatch-$1.md"
}
rigSp="$rigWs/.local/agents/spawned"
rigSandbox rig-orphan "$rigHost" spawn-succeeded "exit-code: 0"
rigItem processed dispatch-rig-young.md dispatch dispatch-succeeded none rig-young ; rigDone rig-young 0 yes
rigInboxReady "$rigData" rig-member
printf -- '---\ntype: note\nowner: rig-member\nspawn-id: rig-inbox\nprocessed-at: 2020-01-01 00:00 +0000\n---\n\nrig inbox item\n' | rigStoreItem "$rigData" inbox rig-member note-rig-inbox.md
touch -t 202001010000 "$rigData/inboxes/rig-member/processed/note-rig-inbox.md" ; rigDone rig-inbox 0 yes
rigTrash(){ ## session id -- an aged trashed dispatch item naming that spawn-id
	printf -- '---\ntype: dispatch\nowner: rig-member\nspawn-id: %s\n---\n\nrig trash item\n' "$1" | rigStoreItem "$rigData" board processed "dispatch-$1.md"
	rigRun "$rigTmp/trash.$1" --intern-op-board-trash magic-coordinator processed "dispatch-$1.md"
	[ -f "$rigData/trash/dispatch-$1.md" ] || rigRefuse "the board did not trash dispatch-$1.md: $( tail -2 "$rigTmp/trash.$1.err" )"
	touch -t 202001010000 "$rigData/trash/dispatch-$1.md"
}
rigTrash rig-trash ; rigDone rig-trash 0 yes
echo "   closed folder, nothing else links to it"
rigProcessed rig-g1 rig-g1 ; rigDone rig-g1 0 yes ; printf 'deliverable\n' > "$rigSp/rig-g1/output/result.txt"
rigGc 1
rigCheck "exit 0, a deletion happened"                                    "$( < "$rigTmp/b4.g1.rc" )" 0
rigCheck "the item is deleted"                                            "$( rigLoc dispatch-rig-g1.md )" not-found
rigCheck "its sandbox folder is deleted with it"                          "$( rigPresent "$rigSp/rig-g1" )" gone
rigCheck "the summary names both removed folders, board and trash"       "$( grep -c -F ' 2 sandbox-folders removed.' "$rigTmp/b4.g1" || : )" 1
rigCheck "control: the orphan folder, no item, is left alone"             "$( rigPresent "$rigSp/rig-orphan/rig-orphan.spawn.md" )" present
rigCheck "control: the young item and its folder are both kept"           "$( rigLoc dispatch-rig-young.md ) $( rigPresent "$rigSp/rig-young/rig-young.spawn.md" )" "processed present"
rigCheck "control: a marked inbox item is deleted and touches no sandbox" "$( [ -f "$rigData/inboxes/rig-member/processed/note-rig-inbox.md" ] && printf kept || printf deleted ) $( rigPresent "$rigSp/rig-inbox/rig-inbox.spawn.md" )" "deleted present"
rigCheck "a trash item is deleted and takes its sandbox folder"           "$( [ -f "$rigData/trash/dispatch-rig-trash.md" ] && printf kept || printf deleted ) $( rigPresent "$rigSp/rig-trash" )" "deleted gone"
echo "   another board item still links to the folder"
rigProcessed rig-g2 rig-g2 ; rigDone rig-g2 0 yes
rigItem running dispatch-rig-g2-other.md dispatch dispatch-started none rig-g2
rigGc 2
rigCheck "exit 0, a deletion happened"                                    "$( < "$rigTmp/b4.g2.rc" )" 0
rigCheck "the item is deleted"                                            "$( rigLoc dispatch-rig-g2.md )" not-found
rigCheck "the folder is kept"                                             "$( rigPresent "$rigSp/rig-g2/rig-g2.spawn.md" )" present
rigCheck "no sandbox sentence"                                            "$( grep -c -F 'sandbox-folders' "$rigTmp/b4.g2" || : )" 0
echo "   folder holds a spawn-started record"
rigProcessed rig-g3 rig-g3 ; rigSandbox rig-g3 "$rigHost" spawn-started
rigGc 3
rigCheck "exit 2, nothing was deleted"                                    "$( < "$rigTmp/b4.g3.rc" )" 2
rigCheck "the item is kept this pass, still in processed"                 "$( rigLoc dispatch-rig-g3.md )" processed
rigCheck "the folder is kept"                                             "$( rigPresent "$rigSp/rig-g3/rig-g3.spawn.md" )" present
rigCheck "no sandbox sentence"                                            "$( grep -c -F 'sandbox-folders' "$rigTmp/b4.g3" || : )" 0
echo "   no folder at all"
rigProcessed rig-g4 rig-g4 ; rigProcessed rig-g4b none
rigGc 4
rigCheck "control: the item with a spawn-id and no folder is deleted"     "$( rigLoc dispatch-rig-g4.md )" not-found
rigCheck "control: the item with no spawn-id is deleted"                  "$( rigLoc dispatch-rig-g4b.md )" not-found
rigCheck "control: no sandbox sentence"                                   "$( grep -c -F 'sandbox-folders' "$rigTmp/b4.g4" || : )" 0
rigCheck "control: the held folder of the kept item is still there"       "$( rigPresent "$rigSp/rig-g3/rig-g3.spawn.md" )" present
echo "   trash: an open folder keeps the item, a folder another board item links to is left alone"
rigTrash rig-t-open ; rigSandbox rig-t-open "$rigHost" spawn-started
rigTrash rig-t-shared ; rigDone rig-t-shared 0 yes
rigItem running dispatch-rig-t-shared-other.md dispatch dispatch-started none rig-t-shared
rigGc 4t
rigCheck "the trash item with an open folder is kept"                     "$( [ -f "$rigData/trash/dispatch-rig-t-open.md" ] && printf kept || printf deleted ) $( rigPresent "$rigSp/rig-t-open/rig-t-open.spawn.md" )" "kept present"
rigCheck "the trash item with a shared folder is deleted, the folder kept" "$( [ -f "$rigData/trash/dispatch-rig-t-shared.md" ] && printf kept || printf deleted ) $( rigPresent "$rigSp/rig-t-shared/rig-t-shared.spawn.md" )" "deleted present"
rigCheck "no sandbox sentence"                                            "$( grep -c -F 'sandbox-folders' "$rigTmp/b4.g4t" || : )" 0
echo "   a symlinked folder and a name with a slash are refused"
mkdir -p "$rigTmp/b4/elsewhere" "$rigWs/.local/agents/victim"
printf -- '---\nspawn-id: rig-sym\nstatus: spawn-succeeded\n---\n' > "$rigTmp/b4/elsewhere/rig-sym.md"
ln -s "$rigTmp/b4/elsewhere" "$rigSp/rig-sym"
printf 'keep\n' > "$rigWs/.local/agents/victim/keep.txt"
rigProcessed rig-sym rig-sym ; rigProcessed rig-esc '../victim'
rigGc 5 ; rigSnap b4 > "$rigTmp/b4.snap5"
rigCheck "the symlink target is kept"                                     "$( rigPresent "$rigTmp/b4/elsewhere/rig-sym.md" )" present
rigCheck "the symlink is kept"                                            "$( [ -L "$rigSp/rig-sym" ] && printf present || printf gone )" present
rigCheck "a folder outside the sandbox root, named by a slash, is kept"   "$( rigPresent "$rigWs/.local/agents/victim/keep.txt" )" present
echo "   second pass"
rigGc 6 ; rigSnap b4 > "$rigTmp/b4.snap6"
rigGc 7 ; rigSnap b4 > "$rigTmp/b4.snap7"
rigCheck "exit 2 when nothing is left to delete"                          "$( < "$rigTmp/b4.g7.rc" )" 2
rigCheck "a second pass changes nothing"                                  "$( rigSame "$rigTmp/b4.snap6" "$rigTmp/b4.snap7" )" same
rigCheck "and the first of them changed nothing either"                   "$( rigSame "$rigTmp/b4.snap5" "$rigTmp/b4.snap6" )" same

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ ADVANCE INPUT SCAN STATES CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) row(s)" >&2 ; exit 1
fi
printf 'ADVANCE_INPUT_SCAN_STATES: OK (%d rows, offline)\n' "$rigPasses"
