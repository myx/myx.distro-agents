#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check on the spawn store's retention (AgentsSpawnedRetentionPrune, sh-lib/session/AgentsTools.SpawnedRetentionRun.decl.include).
## The rows it reads are the spawned-sessions registry's agents view, one row a spawn: the folder in its first column, the status in its sixth,
## the live word in its twelfth. Held here, on a rig store of its own:
##   1. a folder whose every row is settled and whose last write is past the cut-off goes
##   2. a folder a started row names stays, and so does one where a settled row and a started row both name it
##   3. a folder the registry never names stays
##   4. a folder written inside after its own time was set back stays: the last write is the newest one at or beneath it
##   5. a folder an undo hold protects stays, and one whose run names an open board item stays; the item of a closed one does not save it
##   6. the seven-column sessions view is not the row shape: fed it, the prune deletes nothing
## Offline: a temp store of this check alone, removed at its end; no store of this machine is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigPackage="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigHere/session" ] || rigRefuse "the session includes are not at the origin this workspace resolves: $rigHere"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnedRetentionPruneCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigStore="$rigTmp/ws"
rigBoard="$rigTmp/data"
## The fixture that writes the board resolves the rig from these, and an unset one writes at the filesystem root.
rigWs="$rigStore" rigData="$rigBoard" rigHome="$rigTmp/home"
mkdir -p "$rigStore/.local/agents/spawned" "$rigStore/.local/agents/sessions" "$rigHome" \
	|| rigRefuse "the probe store could not be made"
rigBoardStates "$rigBoard" running processed

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

## One row of the spawned-sessions agents view: the folder, then the session, the parent, the host, the owner, the status, the exit code,
## the spawn id, the log thread, the session thread, the workspace, the live word and the state -- thirteen words, as the render prints them.
rigRow(){ ## folder, status, live, state
	printf '%s %s none macmyx14 magic-developer %s 0 %s - - ws-rig %s %s\n' "$1" "$1" "$2" "$1" "$3" "$4"
}
## A spawn record of a folder, with its status and its optional `spawns:` link.
rigRecord(){ ## folder, status, item (empty for none)
	mkdir -p "$rigStore/.local/agents/spawned/$1" || rigRefuse "a folder of the probe store could not be made"
	{
		printf -- '---\n'
		printf 'type: spawn\n'
		printf 'status: %s\n' "$2"
		printf 'session-id: %s\n' "$1"
		[ -z "${3:-}" ] || printf 'spawns: %s\n' "$3"
		printf -- '---\n\n# a run of the check\n'
	} > "$rigStore/.local/agents/spawned/$1/$1.spawn.md"
}
## A board item of the given state, resolved or not.
rigItem(){ ## state, name, resolved (yes for a closed one)
	rigBoardStates "$rigBoard" "$1" || rigRefuse "a board state of the probe store could not be made"
	{
		printf -- '---\n'
		printf 'type: task\n'
		printf 'from: magic-coordinator\n'
		printf 'owner: magic-coordinator\n'
		printf 'status: %s\n' "$1"
		[ "${3:-}" = yes ] && printf 'resolved-at: 2026-11-20 10:00 +0200\n'
		printf -- '---\n\n# a task of the check\n'
	} | rigOwnerBoardPut "$1" "$2"
}
## A folder old by its own time and by everything in it, its spawn record included: the last write is the newest one beneath it, so a
## record written now makes any folder fresh. The walk is deepest first, so setting a child does not move its folder's own time after it.
rigAged(){ ## folder, when
	mkdir -p "$rigStore/.local/agents/spawned/$1/output" || rigRefuse "a folder of the probe store could not be made"
	printf 'a deliverable of the run\n' > "$rigStore/.local/agents/spawned/$1/output/report.txt"
	find "$rigStore/.local/agents/spawned/$1" -depth -exec touch -t "$2" {} + || rigRefuse "a folder of the probe store could not be aged"
}
## The prune, over the rows given on stdin, against the rig store and the rig board.
rigPrune(){ ## days, rows
	( cd "$rigTmp" && MMDAPP="$rigStore" MDAT_DATA_ROOT="$rigBoard" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash -c '. "$1" ; . "$2" ; AgentsSpawnedRetentionPrune "$3" 20' rig \
			"$rigHere/session/AgentsTools.SpawnedRetentionRun.decl.include" \
			"$rigHere/session/AgentsTools.SessionStore.Paths.decl.include" "$1" <<< "$2" 2> /dev/null )
}
rigFolderThere(){ ## folder
	[ -e "$rigStore/.local/agents/spawned/$1" ] && printf here || printf gone
}
## What a folder's marker reads: `absent`, `held` or `missing`, from the reader the prune itself calls.
rigHoldWord(){ ## folder
	( cd "$rigTmp" && MMDAPP="$rigStore" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash -c '. "$1" ; AgentsToolsUndoHold "$2/undo.hold"' rig \
			"$rigHere/undo/AgentsTools.UndoHold.decl.include" "$rigStore/.local/agents/spawned/$1" 2> /dev/null )
}

## The store: seven folders, each a record of its own.
rigRecord settled-old spawn-succeeded ; rigAged settled-old 202001010000
rigRecord tooling-closed spawn-ended-without-close ; rigAged tooling-closed 202001010000
rigRecord running-old spawn-started ; rigAged running-old 202001010000
rigRecord mixed-rows spawn-succeeded ; rigAged mixed-rows 202001010000
rigRecord unnamed-old spawn-succeeded ; rigAged unnamed-old 202001010000
rigRecord written-inside spawn-succeeded ; rigAged written-inside 202001010000
rigRecord undo-held spawn-succeeded ; rigAged undo-held 202001010000
rigRecord undo-settled spawn-succeeded ; rigAged undo-settled 202001010000
rigRecord open-item spawn-succeeded ; rigAged open-item 202001010000
rigRecord closed-item spawn-succeeded ; rigAged closed-item 202001010000
## The last write of one is now, though everything in it says 2020.
printf 'work still being written\n' > "$rigStore/.local/agents/spawned/written-inside/output/late.txt"
## A record is written as AgentsTools.OpUndoRecord.exec.include writes it: `<key>: <value>` lines and no fence.
## The reader stops at the first line equal to `---`, so a fenced record reads as no state at all.
rigUndoRecord(){ ## record id, state
	mkdir -p "$rigStore/.local/agents/sessions/undo-session/undo/$1" || rigRefuse "a record of the probe store could not be made"
	{
		printf 'record-id: %s\n' "$1"
		printf 'session-id: undo-session\n'
		printf 'actor: none\n'
		printf 'kind: prune\n'
		printf 'state: %s\n' "$2"
		printf 'at: 2026-11-27T04:00:00Z\n'
		printf 'target: a run folder\n'
	} > "$rigStore/.local/agents/sessions/undo-session/undo/$1/record"
}
## A promise of undo holds one, naming a record whose state is open, and names none where its record settled.
rigUndoRecord undo-record open
printf 'undo-session/undo-record\n' > "$rigStore/.local/agents/spawned/undo-held/undo.hold"
rigUndoRecord settled-record settled
printf 'undo-session/settled-record\n' > "$rigStore/.local/agents/spawned/undo-settled/undo.hold"
## Written to hold their markers after they were aged, so they are aged once more: a marker written now makes
## any folder fresh, and a folder kept for being fresh says nothing about the record its marker names.
rigAged undo-held 202001010000
rigAged undo-settled 202001010000
## Two runs name a board item: one that stands open, and one that closed.
rigRecord open-item spawn-succeeded "task-20260101T0000Z-open.md"
rigItem running task-20260101T0000Z-open.md
rigRecord closed-item spawn-succeeded "task-20260101T0000Z-closed.md"
rigItem processed task-20260101T0000Z-closed.md yes
## Written to name their items after they were aged, so they are aged once more.
rigAged open-item 202001010000
rigAged closed-item 202001010000

rigRows="$( printf '%s\n' \
	"$( rigRow settled-old spawn-succeeded gone finished )" \
	"$( rigRow tooling-closed spawn-ended-without-close gone finished )" \
	"$( rigRow running-old spawn-started running busy )" \
	"$( rigRow mixed-rows spawn-succeeded gone finished )" \
	"$( rigRow mixed-rows spawn-started running busy )" \
	"$( rigRow written-inside spawn-succeeded gone finished )" \
	"$( rigRow undo-held spawn-succeeded gone finished )" \
	"$( rigRow open-item spawn-succeeded gone finished )" \
	"$( rigRow closed-item spawn-succeeded gone finished )" )"

echo "-- 1. a settled folder past the cut-off goes --"
rigSaid="$( rigPrune 14 "$rigRows" )" || :
rigAssert "the settled old folder is gone" "$( rigFolderThere settled-old )" "gone"
rigAssert "the folder the tooling closed itself is gone" "$( rigFolderThere tooling-closed )" "gone"
rigAssert "it printed a count" "$( printf '%s' "$rigSaid" | LC_ALL=C awk '/^[0-9]+$/ { print "yes" ; exit ; }' )" "yes"

echo "-- 2. a row still started keeps its folder --"
rigAssert "a folder a started row names stays" "$( rigFolderThere running-old )" "here"
rigAssert "a folder one settled row and one started row name stays" "$( rigFolderThere mixed-rows )" "here"

echo "-- 3. a folder the registry never names stays --"
rigAssert "a folder of records with no row stays" "$( rigFolderThere unnamed-old )" "here"

echo "-- 4. the last write is the newest one at or beneath the folder --"
rigAssert "a folder written inside, its own time set back, stays" "$( rigFolderThere written-inside )" "here"

echo "-- 5. a promise of undo, and an open item the run names, keep the folder --"
rigAssert "the marker of an open record reads held" "$( rigHoldWord undo-held )" "held"
rigAssert "the marker of a settled record reads missing" "$( rigHoldWord undo-settled )" "missing"
rigAssert "the folder an undo hold protects stays" "$( rigFolderThere undo-held )" "here"
rigAssert "the folder of a run naming an open board item stays" "$( rigFolderThere open-item )" "here"
rigAssert "the folder of a run naming a closed board item goes" "$( rigFolderThere closed-item )" "gone"

echo "-- 6. the pass feeds the prune the registry rows, not a filtered view --"
rigCaller="$( for rigFile in "$rigPackage"/sh-lib/*/AgentsTools.BoardHousekeeping.decl.include ; do [ -f "$rigFile" ] || continue ; printf '%s\n' "$rigFile" ; done )"
rigAssert "the housekeeping include is found, and one of it" "$( printf '%s\n' "$rigCaller" | grep -c . )" "1"
rigFed="$( awk '/AgentsToolsRegistryRenderSpawnedSessions agents/ { sub( /^[ \t]*/, "" ) ; print ; exit ; }' ${rigCaller:+"$rigCaller"} 2> /dev/null )"
rigAssert "its render call names the live view in the fourth argument, measured at each pass, leaving the state filter empty" "$rigFed" 'measureText="$( AgentsToolsRegistryRenderSpawnedSessions agents "" "" live )"'
rigAssert "the prune is fed that measured text, and its class's days from the one resolver" "$( grep -c 'AgentsSpawnedRetentionPrune "$( AgentsToolsStoreRetentionDays run )" 20' ${rigCaller:+"$rigCaller"} 2> /dev/null )" "1"

echo "-- 7. the sweeps service thread declares a daily caller, and it invokes both prunes --"
rigSchedule="$rigPackage/sh-lib/schedule/AgentsTools.ServiceThread.decl.include"
rigAssert "the service thread's pass is found" "$( [ -f "$rigSchedule" ] && printf found )" "found"
rigAssert "the sweeps pass calls the daily caller" "$( grep -c '^[[:space:]]*AgentsToolsSpawnedRetentionRunDetached$' "$rigSchedule" 2> /dev/null )" "1"
rigCallerBody="$( awk '/^AgentsToolsSpawnedRetentionRun\(\)[[:space:]]*\{/ { insideFlag = 1 ; } insideFlag { print ; } insideFlag && /^\}/ { exit ; }' "$rigPackage/sh-lib/session/AgentsTools.SpawnedRetentionRun.decl.include" 2> /dev/null )"
rigAssert "the caller runs the session folders' prune" "$( printf '%s\n' "$rigCallerBody" | grep -c 'AgentsToolsSessionStorePrune' )" "1"
rigAssert "the caller runs the spawn folders' prune, over the registry rows" "$( printf '%s\n' "$rigCallerBody" | grep -c 'AgentsSpawnedRetentionPrune' )" "1"
rigAssert "the caller reads the unfiltered agents view" "$( printf '%s\n' "$rigCallerBody" | grep -c 'AgentsToolsRegistryRenderSpawnedSessionsKept agents "" "" "" 2> /dev/null |' )" "1"
## The cut-off is resolved in one place, and the caller keeps none of its own.
rigAssert "the caller reads no retention setting of its own" "$( printf '%s\n' "$rigCallerBody" | LC_ALL=C grep -cE 'MDAT_CLEANUP_[A-Z_]*DAYS' )" "0"
rigAssert "the caller asks the one resolver for each class's days" "$( printf '%s\n' "$rigCallerBody" | grep -c 'AgentsToolsStoreRetentionDays' )" "2"

echo "-- 8. the seven-column sessions view is not the row shape --"
rigRecord sessions-view spawn-succeeded ; rigAged sessions-view 202001010000
rigSeven="$( printf '%s %s %s %s %s %s %s\n' sessions-view ws-rig macmyx14 magic-developer 1 - finished=1 )"
rigSaid="$( rigPrune 14 "$rigSeven" )" || :
rigAssert "fed seven-column rows, it deletes nothing and says nothing" "$rigSaid:$( rigFolderThere sessions-view )" ":here"

echo "-- control: the same rows with no settled folder leave a clean store alone --"
rigSaid="$( rigPrune 14 "$( rigRow running-old spawn-started running busy )" )" || :
rigAssert "a store of one running folder is untouched, and nothing is printed" "$rigSaid:$( rigFolderThere running-old )" ":here"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SPAWNED RETENTION PRUNE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'SPAWNED_RETENTION_PRUNE: OK (%d assertions, offline)\n' "$rigPass"
exit 0
