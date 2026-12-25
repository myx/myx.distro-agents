#!/usr/bin/env bash
## Behavioural check that every tooling writer outside the board, inbox and item ops
## commits what it writes into the team-data store: after each one the store is clean
## and holds one more commit. Also checks the dirty-store warning speaks when it should
## and stays silent when it should.
## Offline: a temp git store in its own temp workspace; MDAT_DATA_ROOT and MMDAPP are
## both pointed there before anything runs, so the real store is never reached.
## The spawn proxy's close commit is covered at the helper it calls, with a log path
## of the same shape; the proxy's own exit paths need a fake console and are not run here.
set -u
## The runner gives every test a team rig as the default workspace mode (AgentsRunTests.sh); a run by hand takes the same default, so the result is the same either way.
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
command -v git > /dev/null || rigRefuse "git is not installed"

. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTeamDataWritersCommitCheck )" || exit 1
## The store's commit thread, and every other thread a scene started, ends before the rig goes (rigControlThreadsEnd, T1905Z).
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigStore="$rigTmp/store"
mkdir -p "$rigWs/.local" "$rigStore/audit"
git -C "$rigStore" init -q || rigRefuse "could not init the temp store"
git -C "$rigStore" config user.email rig@example.invalid
git -C "$rigStore" config user.name rig
printf 'seed\n' > "$rigStore/README.md"
git -C "$rigStore" add -- README.md && git -C "$rigStore" commit -q -m seed || rigRefuse "could not seed the temp store"

export MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigStore" MDLT_ORIGIN
[ "$MDAT_DATA_ROOT" = "$rigStore" ] || rigRefuse "MDAT_DATA_ROOT is not the temp store"
## A rig run from a spawned session must not act as that session's member: the writers here name their own.
unset MDAT_SPAWN_AGENT MDAT_SPAWN_SESSION_ID

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 )) ; printf '  PASS  %s\n' "$1"
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
## A writer leaves an entry and the store's one commit thread commits it (AgentsTools.TeamDataCommit.decl.include), so the count is read once no
## entry waits in the thread's folder, within 30 seconds; a commit that never lands still counts short.
rigWaitThread(){
	local rigWait=0 rigEntry
	while [ "$rigWait" -lt 60 ] ; do
		for rigEntry in "$rigStore"/.git/team-data-commit/*.entry ; do [ -e "$rigEntry" ] && break ; rigEntry="" ; done
		[ -n "$rigEntry" ] || break
		sleep 0.5 ; rigWait=$(( rigWait + 1 ))
	done
}
rigCommits(){ rigWaitThread ; git -C "$rigStore" rev-list --count HEAD ; }
## Every read of the store's history waits for the thread first.
rigHistory(){ rigWaitThread ; git -C "$rigStore" "$@" ; }
rigClean(){ rigWaitThread ; [ -z "$( git -C "$rigStore" status --porcelain --untracked-files=all )" ] && printf clean || printf dirty ; }
rigBefore=0
rigStep(){ rigBefore="$( rigCommits )" ; }
rigAfter(){ ## writer name
	local rigNow
	rigNow="$( rigCommits )"
	rigAssert "$1: the store is clean afterwards"     "$( rigClean )" clean
	rigAssert "$1: exactly one new commit"             "$(( rigNow - rigBefore ))" 1
}
## What a writer printed, and what the store's commit thread logged for it: the commit, and its warnings, are the thread's.
rigSaid(){ cat "$rigTmp/out" "$rigStore"/.git/team-data-commit/thread.log 2> /dev/null ; }
## A fixture item is built by its store's own write (rig-owner-writes.include.sh), never by hand: a hand-written item stays
## green when that write's own file contract changes, which is what this check is here to catch.
rigBodyCount=0
rigPut(){ ## selector ((`board backlog rig-old.md`), body text
	rigBodyCount=$(( rigBodyCount + 1 ))
	printf '%s\n' "$2" > "$rigTmp/body$rigBodyCount"
	rigStoreItem "$rigTmp" "$rigStore" "$rigWs" magic-coordinator "$1" "$rigTmp/body$rigBodyCount" \
		|| rigRefuse "could not write $1 through its store's own write"
}
## The item git never knew is written before the store becomes a repository, and the seed commit takes only the README, so
## it stands untracked: an item written through the store's own write into a repository is committed by that write.
rigPut "board backlog rig-untracked.md" "$( printf -- '---\nowner: rig\n---\nuntracked\n' )"

echo "-- writer: --sweep-state-upsert --"
rigStep
printf 'last_swept_ts: 1700000000.000100\n' > "$rigTmp/sweep.in"
"$rigFn" --sweep-state-upsert --team-member magic-tester --from-file "$rigTmp/sweep.in" > "$rigTmp/out" 2>&1
rigAfter "sweep-state"

echo "-- writer: --roster-upsert --"
rigStep
printf '# Roster\n\nmember one\n' > "$rigTmp/roster.in"
"$rigFn" --roster-upsert --team-member magic-coordinator --from-file "$rigTmp/roster.in" > "$rigTmp/out" 2>&1
rigAfter "team-roster"

echo "-- writer: --append-transcript --"
rigStep
"$rigFn" --append-transcript --team-member magic-tester --speaker rig --timestamp 2026-09-29T00:00:00Z \
	--message "one line" --transcript-name transcript-2026-09-29-rig.md --create > "$rigTmp/out" 2>&1
rigAfter "session-transcript"

echo "-- writer: output-style refusal log --"
rigStep
( MDSC_CMD=rig ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.OutputStyle.decl.include" ; printf 'One clause; another clause.\n' | AgentsToolsOutputStyleRefusal magic-tester "" rig-destination "" semicolon ) > "$rigTmp/out" 2>&1
rigAssert "output-style: a refusal row was written" "$( ls "$rigStore"/audit/refusal-*-output-style.md > /dev/null 2>&1 && printf yes || printf no )" yes
rigAfter "output-style refusal"

echo "-- writer: spawn-proxy output log, at the helper its close calls --"
rigStep
mkdir -p "$rigStore/audit/2026-09"
printf 'console output\n' > "$rigStore/audit/2026-09/spawn-proxy-rig.output.log"
( MDSC_CMD=rig ; . "$rigHere/team-data/AgentsTools.TeamDataCommit.decl.include" ; AgentsToolsTeamDataCommitPaths "agent-spawn-proxy output, rig" "$rigStore/audit/2026-09/spawn-proxy-rig.output.log" ) > "$rigTmp/out" 2>&1
rigAfter "spawn-proxy output log"

echo "-- the helper refuses a path outside the store --"
rigStep
printf 'outside\n' > "$rigTmp/outside.txt"
( MDSC_CMD=rig ; . "$rigHere/team-data/AgentsTools.TeamDataCommit.decl.include" ; AgentsToolsTeamDataCommitPaths "rig" "$rigTmp/outside.txt" ) > "$rigTmp/out" 2>&1
rigAssert "outside path: no commit"                  "$(( $( rigCommits ) - rigBefore ))" 0
rigAssert "outside path: a warning names it"          "$( rigSaid | grep -q 'not under the team-data store' && printf yes || printf no )" yes

echo "-- the dirty-store warning --"
( MDSC_CMD=rig ; . "$rigHere/team-data/AgentsTools.TeamDataCommit.decl.include" ; AgentsToolsTeamDataDirtyWarning "rig clean" ) > "$rigTmp/out" 2>&1
rigAssert "clean store: the warning stays silent"     "$( [ -s "$rigTmp/out" ] && printf spoke || printf silent )" silent
printf 'stray\n' > "$rigStore/audit/stray.md"
( MDSC_CMD=rig ; . "$rigHere/team-data/AgentsTools.TeamDataCommit.decl.include" ; AgentsToolsTeamDataDirtyWarning "rig dirty" ) > "$rigTmp/out" 2>&1
rigAssert "dirty store: the warning names the count"  "$( grep -q 'holds 1 uncommitted path' "$rigTmp/out" && printf yes || printf no )" yes
rigAssert "dirty store: the warning names the path"   "$( grep -q 'audit/stray.md' "$rigTmp/out" && printf yes || printf no )" yes

rm -f "$rigStore/audit/stray.md"

echo "-- board-rename: the old name's removal is committed too --"
rigPut "board backlog rig-old.md" "$( printf -- '---\nowner: rig\n---\nbody\n' )"
"$rigFn" --intern-op-board-rename rig-old.md rig-new.md --do-not-track > "$rigTmp/out" 2>&1
rigAssert "board-rename: the item moved"              "$( [ -f "$rigStore/board/backlog/rig-new.md" ] && [ ! -e "$rigStore/board/backlog/rig-old.md" ] && printf yes || printf no )" yes
rigAssert "board-rename: the store is clean afterwards" "$( rigClean )" clean
rigAssert "board-rename: git no longer holds the old name" "$( [ -z "$( rigHistory ls-files -- board/backlog/rig-old.md )" ] && printf yes || printf no )" yes

echo "-- board-trash: an item git never knew is deleted without an error --"
## rig-untracked.md was written before the store became a repository, and no commit of the store's ever added it.
"$rigFn" --intern-op-board-trash magic-coordinator backlog rig-untracked.md > "$rigTmp/out" 2>&1
rigTrashRc=$?
rigAssert "board-trash untracked: exit 0"             "$rigTrashRc" 0
rigAssert "board-trash untracked: the item is gone"   "$( [ -e "$rigStore/board/backlog/rig-untracked.md" ] && printf present || printf gone )" gone
rigAssert "board-trash untracked: the store is clean" "$( rigClean )" clean
rigAssert "board-trash untracked: history keeps the item" "$( rigHistory log --all --format=%H -- board/backlog/rig-untracked.md | awk 'END { print NR ; }' )" 2
## The keep-commit fails after its add succeeds: the item must stay, with no deletion. The item is the store's own write,
## and it is put back to untracked here, because this case is about a delete whose commit fails, not about a tracked item.
rigPut "board backlog rig-keep.md" "$( printf -- '---\nowner: rig\n---\nkeep me\n' )"
git -C "$rigStore" rm --cached -q -- board/backlog/rig-keep.md && git -C "$rigStore" commit -q -m "rig: keep-commit case, the item untracked"
printf '#!/bin/sh\nexit 1\n' > "$rigStore/.git/hooks/pre-commit" && chmod +x "$rigStore/.git/hooks/pre-commit"
rigKeepBefore="$( rigCommits )"
"$rigFn" --intern-op-board-trash magic-coordinator backlog rig-keep.md > "$rigTmp/out" 2>&1
rigKeepRc=$?
rm -f "$rigStore/.git/hooks/pre-commit"
rigAssert "board-trash, keep-commit fails: rc 1, item kept, no new commit" "$rigKeepRc:$( [ -f "$rigStore/board/backlog/rig-keep.md" ] && printf kept || printf lost ):$(( $( rigCommits ) - rigKeepBefore ))" "1:kept:0"
git -C "$rigStore" add -A && git -C "$rigStore" commit -q -m "rig: settle rig-keep"
rigPut "board backlog rig-tracked.md" "$( printf -- '---\nowner: rig\n---\ntracked\n' )"
"$rigFn" --intern-op-board-trash magic-coordinator backlog rig-tracked.md > "$rigTmp/out" 2>&1
rigAssert "board-trash tracked (control): exit 0, gone, clean" "$?:$( [ -e "$rigStore/board/backlog/rig-tracked.md" ] && printf present || printf gone ):$( rigClean )" "0:gone:clean"
rigAssert "board-trash tracked (control): add plus delete in history" "$( rigHistory log --all --format=%H -- board/backlog/rig-tracked.md | awk 'END { print NR ; }' )" 2

echo "-- a path list longer than one command line takes: a GC's deletions, and the audit logs leaving the index --"
## Sized from this host's own limit by the shorter of the two lists, the logs' paths relative to the store, so both outgrow it on every
## platform. Both calls are the store's own functions, run here directly, so the commit thread's wait is not what is measured.
rigLongName="$( printf '%0200d' 0 | tr 0 x )"
rigManyDir="$rigStore/inboxes/rig-many/processed"
rigManyCount=$(( $( getconf ARG_MAX ) / ( ${#rigLongName} + 30 ) + 100 ))
mkdir -p "$rigManyDir" "$rigStore/audit/2026-01"
awk -v dirPath="$rigManyDir" -v logDir="$rigStore/audit/2026-01" -v stemText="$rigLongName" -v fileCount="$rigManyCount" 'BEGIN {
	for ( fileNo = 1 ; fileNo <= fileCount ; fileNo++ ) {
		itemPath = dirPath "/note-" stemText "-" fileNo ".md" ; printf "old\n" > itemPath ; close( itemPath ) ;
		logPath = logDir "/session-" stemText "-" fileNo ".log" ; printf "line\n" > logPath ; close( logPath ) ;
	}
}'
git -C "$rigStore" add -f -A && git -C "$rigStore" commit -q -m "rig: many items and many tracked logs" || rigRefuse "could not commit the many items"
rigManyPaths=()
for rigManyPath in "$rigManyDir"/*.md ; do rigManyPaths+=( "$rigManyPath" ) ; done
rm -rf -- "$rigManyDir"
rigStep
( MDSC_CMD=rig ; . "$rigHere/team-data/AgentsTools.TeamDataCommit.decl.include" ; AgentsToolsTeamDataCommitPathsNow "- rig many deletions" "${rigManyPaths[@]}" ) > "$rigTmp/out" 2>&1
rigAssert "many deletions: none is still in the index, and nothing says the argument list was too long" \
	"$( git -C "$rigStore" ls-files -- inboxes/rig-many | awk 'END { print NR ; }' ):$( rigSaid | grep -q 'Argument list too long' && printf too-long || printf fits )" "0:fits"
rigAfter "many deletions"
( MDSC_CMD=rig ; . "$rigHere/team-data/AgentsTools.TeamDataCommit.decl.include" ; AgentsToolsTeamDataAuditUntrackLocked "rig untrack" ) > "$rigTmp/out" 2>&1
rigAssert "many tracked logs: every one left the index and stays on disk" \
	"$( git -C "$rigStore" ls-files -- audit/2026-01 | awk 'END { print NR ; }' ):$( ls "$rigStore/audit/2026-01" | awk 'END { print NR ; }' )" "0:$rigManyCount"

echo "-- push at a close point: a temp bare origin named by TEAM_DATA_GIT_REMOTE --"
rigBare="$rigTmp/origin.git"
git init -q --bare "$rigBare" || rigRefuse "could not init the temp bare origin"
mkdir -p "$rigWs/.local/.agents"
printf 'TEAM_DATA_GIT_REMOTE=%s\n' "$rigBare" > "$rigWs/.local/.agents/magic-team.agent.env"
git -C "$rigStore" remote add origin "$rigBare"
rigBranch="$( git -C "$rigStore" rev-parse --abbrev-ref HEAD )"
git -C "$rigStore" push -q -u origin "$rigBranch" 2>/dev/null || rigRefuse "could not seed the temp bare origin"
## The tooling is not written for `set -u` (SystemContext.include reads "$1" of its sourcing), so the close runs without it, as a close does.
rigPush(){ ( set +u ; MDSC_CMD=rig ; . "$rigFn" ; . "$rigHere/team-data/AgentsTools.TeamDataCommit.decl.include" ; AgentsToolsTeamDataPushIfAhead "rig close" ) > "$rigTmp/out" 2>&1 ; }
rigOriginHead(){ git --git-dir="$rigBare" rev-parse "refs/heads/$rigBranch" 2>/dev/null ; }

rigPush
rigAssert "nothing ahead: no push is attempted"       "$( grep -q 'pushed\|push failed\|rejected' "$rigTmp/out" && printf attempted || printf none )" none

## THIS SECTION MEASURES THE CLOSE PUSH (AgentsToolsTeamDataPushIfAhead), which a close still runs. A writer's commit goes through the
## store's commit thread, which pushes on its own (S12.4); so the local commits here are made with git, and the thread has no part in it.
rigLocal(){ printf '%s\n' "$1" >> "$rigStore/roster.md" && git -C "$rigStore" add -A && git -C "$rigStore" commit -q -m "rig: $1" ; }
rigWaitThread
rigLocal more
rigLocal 'more again'
rigAssert "two local commits sit local before the close" "$( git -C "$rigStore" rev-list --count "origin/$rigBranch..HEAD" )" 2
rigPush
rigAssert "close: origin equals local head"           "$( rigOriginHead )" "$( git -C "$rigStore" rev-parse HEAD )"
rigAssert "close: the push and its read-back are stated" "$( grep -q "team-data pushed, origin/$rigBranch = " "$rigTmp/out" && printf yes || printf no )" yes

echo "-- a rejected push: origin moved; integrated, pushed, nothing lost --"
rigOther="$rigTmp/other"
git clone -q "$rigBare" "$rigOther" 2>/dev/null && git -C "$rigOther" config user.email rig@example.invalid && git -C "$rigOther" config user.name rig
printf 'from another host\n' > "$rigOther/other-host.md"
git -C "$rigOther" add -A && git -C "$rigOther" commit -q -m other && git -C "$rigOther" push -q origin HEAD 2>/dev/null
rigLocal 'local after'
rigLocalBefore="$( git -C "$rigStore" rev-parse HEAD )"
rigPush
rigAssert "rejected: origin now holds the local commit" "$( git --git-dir="$rigBare" merge-base --is-ancestor "$rigLocalBefore" "refs/heads/$rigBranch" && printf yes || printf no )" yes
rigAssert "rejected: the other host's file is kept"    "$( [ -f "$rigStore/other-host.md" ] && printf yes || printf no )" yes
rigAssert "rejected: origin equals local head"         "$( rigOriginHead )" "$( git -C "$rigStore" rev-parse HEAD )"
## The main loop's next pull is clonePull, fast-forward only: after the integration it must succeed.
printf 'later on the other host\n' > "$rigOther/other-host-2.md"
git -C "$rigOther" pull -q --no-rebase origin "$rigBranch" 2>/dev/null ; git -C "$rigOther" add -A && git -C "$rigOther" commit -q -m other2 && git -C "$rigOther" push -q origin HEAD 2>/dev/null
rigAssert "rejected: the main loop's next clonePull fast-forwards" "$( "$MYXROOT/bin/git/clonePull.Common" "$rigStore" "$rigBare" "$rigBranch" > /dev/null 2>&1 && [ -f "$rigStore/other-host-2.md" ] && printf ok || printf stale )" ok

echo "-- an unreachable origin: warned, commits kept, a later close succeeds --"
git -C "$rigStore" remote set-url origin "$rigTmp/missing.git"
printf 'TEAM_DATA_GIT_REMOTE=%s\n' "$rigTmp/missing.git" > "$rigWs/.local/.agents/magic-team.agent.env"
rigLocal 'while offline'
rigOffline="$( git -C "$rigStore" rev-parse HEAD )"
rigPush
rigAssert "unreachable: a stated warning"              "$( grep -q 'team-data push failed' "$rigTmp/out" && printf yes || printf no )" yes
rigAssert "unreachable: the local commit is kept"      "$( git -C "$rigStore" rev-parse HEAD )" "$rigOffline"
git -C "$rigStore" remote set-url origin "$rigBare"
printf 'TEAM_DATA_GIT_REMOTE=%s\n' "$rigBare" > "$rigWs/.local/.agents/magic-team.agent.env"
rigPush
rigAssert "unreachable, then back: the next close pushes it" "$( rigOriginHead )" "$rigOffline"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ TEAM-DATA WRITERS COMMIT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
echo "TEAM_DATA_WRITERS_COMMIT: OK ($rigPassCount assertions, offline, temp store)"
