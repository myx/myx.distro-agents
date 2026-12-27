#!/usr/bin/env bash
## Behavioural check on the team-data push's debt: a push that cannot take the
## store's one lock is OWED, never skipped. The case is shaped like the report of the
## owner -- local commits of the team data sitting unmerged while a lock was supposed to
## make that impossible. One writer holds the lock for the whole of the first close, so
## the close cannot push; the commit stays local, and the close must say it is owed and
## record the debt rather than return as though it had published. The remote then moves
## from elsewhere, as it does over weeks. With the holder gone, the next close must not
## skip: it merges origin in, publishes every local commit, and clears the debt. The
## invariant checked is the one that failed: no local commit survives a sync cycle.
## Offline: bare remotes and stores of this rig's own mktemp tree only, no ssh.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMyx="$MDLT_ORIGIN/myx/myx.common/os-myx.common/host/tarball/share/myx.common"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
[ -f "$rigMyx/bin/git/cloneSync.Common" ] || rigRefuse "myx.common git/cloneSync is missing: $rigMyx"
command -v git > /dev/null || rigRefuse "git is not installed"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTeamDataPushOwedCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export GIT_AUTHOR_NAME=rig GIT_AUTHOR_EMAIL=rig@example.invalid GIT_COMMITTER_NAME=rig GIT_COMMITTER_EMAIL=rig@example.invalid
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

rigWs="$rigTmp/ws"
rigStore="$rigTmp/store"
rigRemoteGit="$rigTmp/owed.git"
rigLock="$rigStore/.git/team-data-commit/store.lock"
rigOwed="$rigWs/.local/agents/team-data-push.owed"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCount(){ ## file, fixed text
	grep -c -F -- "$2" "$1" 2> /dev/null || :
}

mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/bin"
printf 'TEAM_DATA_GIT_REMOTE=%s\n' "$rigRemoteGit" > "$rigWs/.local/.agents/magic-team.agent.env"

## One bare remote with one seed commit on main, then the store it is cloned into.
git init -q --bare "$rigRemoteGit" || rigRefuse "could not init the bare remote"
git -C "$rigRemoteGit" symbolic-ref HEAD refs/heads/main
rm -rf "$rigTmp/seed" ; git init -q "$rigTmp/seed" && git -C "$rigTmp/seed" symbolic-ref HEAD refs/heads/main
printf 'seed\n' > "$rigTmp/seed/README.md"
git -C "$rigTmp/seed" add -A && git -C "$rigTmp/seed" commit -q -m seed || rigRefuse "could not seed the remote"
git -C "$rigTmp/seed" push -q "$rigRemoteGit" main 2> /dev/null || rigRefuse "could not push the seed"
git clone -q "$rigRemoteGit" "$rigStore" 2> /dev/null || rigRefuse "could not clone the store"

## Runs a piece of shell with the team-data functions at hand, as the tooling has them,
## under the rig's own workspace, store and myx.common. The dispatcher is the rig's own.
rigRun(){ ## result file, shell text
	env -i MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigStore" MDLT_ORIGIN="$MDLT_ORIGIN" MYXROOT="$rigMyx" \
		GIT_AUTHOR_NAME=rig GIT_AUTHOR_EMAIL=rig@example.invalid GIT_COMMITTER_NAME=rig GIT_COMMITTER_EMAIL=rig@example.invalid \
		GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
		RIG_TMP="$rigTmp" RIG_FN="$rigFn" RIG_TEXT="$2" \
		bash -c '
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/store) ;; *) echo "RIG-GUARD: store outside the rig tree" >&2 ; exit 99 ;; esac
			MDSC_CMD=DistroAgentsTools
			DistroAgentsTools(){ bash "$RIG_FN" "$@" ; }
			cd "$MMDAPP" || exit 98
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamDataCommit.decl.include"
			eval "$RIG_TEXT"
		' > "$1" 2> "$1.err"
	printf '%s' "$?" > "$1.rc"
}
rigRemoteHead(){ git -C "$rigRemoteGit" rev-parse -q --verify refs/heads/main 2> /dev/null || printf none ; }
rigAhead(){ git -C "$rigStore" rev-list --count "refs/remotes/origin/main..HEAD" 2> /dev/null || printf '?' ; }
rigBehind(){ git -C "$rigStore" rev-list --count "HEAD..refs/remotes/origin/main" 2> /dev/null || printf '?' ; }

echo "-- a local commit, whose close push meets a held store lock --"
## The four board moves of the report are exactly this: a commit by a writer that never
## pushes, with the close push to follow.
printf 'board move\n' > "$rigStore/board-move.md"
## The write and its commit take the store's one lock and give it back, so the commit lands. Then another
## process's push takes that lock and holds it for the whole of this close: the commit is already made, and
## the push cannot go out. The lock names this check, which is alive, so it is a live holder and is not broken.
rigRun "$rigTmp/p0" 'AgentsToolsTeamDataCommitPaths "board move" "$MDAT_DATA_ROOT/board-move.md"'
mkdir -p "${rigLock%/*}"
printf '%s' "$$" > "$rigLock"
rigRun "$rigTmp/p1" 'AgentsToolsTeamDataPushIfAhead "the check close one"'
rigHeadOne="$( git -C "$rigStore" rev-parse HEAD )"
rigAssert "the commit landed locally"                            "$( git -C "$rigStore" log -1 --format=%s )" "* board move"
rigAssert "the close reports success and says the push is owed"  "$( cat "$rigTmp/p1.rc" ):$( rigCount "$rigTmp/p1.err" "the push is OWED" )" "0:1"
rigAssert "the debt is recorded, not left to a hoped-for close"  "$( [ -e "$rigOwed" ] && printf owed || printf none )" "owed"
rigAssert "nothing reached the remote, as it cannot"             "$( rigRemoteHead ):$( rigAhead )" "$( git -C "$rigTmp/seed" rev-parse HEAD ):1"

echo "-- the holder holds through a second close, the remote moves, and the debt is paid rather than skipped again --"
## The same report over again: the lock is held for the whole of the next close too, so a
## close that is content to skip would skip for ever. The holder lets go at 34s, past the
## 30 tries a first close spends but inside the wait a close that owes a push will make;
## the owed store must then merge the moved remote in and publish, not skip a second time.
rm -f "$rigLock"
rm -rf "$rigTmp/adv" ; git clone -q "$rigRemoteGit" "$rigTmp/adv" 2> /dev/null || rigRefuse "could not clone to advance the remote"
printf 'from elsewhere\n' > "$rigTmp/adv/elsewhere.md"
git -C "$rigTmp/adv" add -A && git -C "$rigTmp/adv" commit -q -m "elsewhere" || rigRefuse "could not advance the remote"
git -C "$rigTmp/adv" push -q origin main 2> /dev/null || rigRefuse "could not push the advance"
printf '%s' "$$" > "$rigLock"
( sleep 34 ; rm -f "$rigLock" ) &
rigNudge=$!
rigRun "$rigTmp/p2" 'AgentsToolsTeamDataPushIfAhead "the check close two"'
wait "$rigNudge" 2> /dev/null || :
rm -f "$rigLock"
rigAssert "the next close no longer skips: it waits and pays"    "$( cat "$rigTmp/p2.rc" ):$( rigCount "$rigTmp/p2.err" "OWED" )" "0:0"
rigAssert "the remote's branch is the store's head, read back"   "$( rigRemoteHead )" "$( git -C "$rigStore" rev-parse HEAD )"
rigAssert "the local commit survived and is on the remote"       "$( git -C "$rigStore" merge-base --is-ancestor "$rigHeadOne" HEAD && printf kept || printf lost )" "kept"
rigAssert "the remote's own commit was merged in, no rebase"     "$( git -C "$rigStore" rev-list --merges -n 1 --parents HEAD | wc -w | LC_ALL=C tr -d ' ' )" "3"
rigAssert "the store is in step: nothing ahead, nothing behind"  "$( rigAhead ):$( rigBehind )" "0:0"
rigAssert "and the debt is cleared, being verified paid"         "$( [ -e "$rigOwed" ] && printf owed || printf paid )" "paid"

echo "-- control: an in-step store with no debt says nothing and pushes nothing --"
rigRun "$rigTmp/p3" 'AgentsToolsTeamDataPushIfAhead "the check close three"'
rigAssert "no word on a store in step with no debt owed"         "$( cat "$rigTmp/p3" "$rigTmp/p3.err" | wc -c | LC_ALL=C tr -d ' ' )" "0"
rigAssert "and no debt is invented"                              "$( [ -e "$rigOwed" ] && printf owed || printf none )" "none"

echo "-- every sync pushes: the lock-acquire resync sends a local commit out, best effort (sketch 9.2) --"
printf 'lock side commit\n' > "$rigStore/lock-side.md"
rigRun "$rigTmp/p4" 'AgentsToolsTeamDataCommitPaths "lock side" "$MDAT_DATA_ROOT/lock-side.md"'
rigAssert "a local commit stands ahead of origin before the resync" "$( rigAhead )" "1"
rigRun "$rigTmp/p5" '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamDataThread.decl.include" ; AgentsToolsTeamDataThreadRequestAsk sync "$MDAT_DATA_ROOT" "$(cat "$MMDAPP/.local/.agents/magic-team.agent.env" | sed s/TEAM_DATA_GIT_REMOTE=//)" main > /dev/null ; printf "rc=%s\n" "$?"'
rigAssert "the resync succeeds and leaves nothing ahead: the commit reached origin" "$( grep -c '^rc=0$' "$rigTmp/p5" ):$( rigAhead ):$( [ "$( rigRemoteHead )" = "$( git -C "$rigStore" rev-parse HEAD )" ] && printf level || printf behind )" "1:0:level"
rigAssert "and no debt is left" "$( [ -e "$rigOwed" ] && printf owed || printf none )" "none"

echo "-- a commit raises the flag, whoever makes it --"
printf 'flagged\n' > "$rigStore/flagged.md"
rigRun "$rigTmp/p6" 'AgentsToolsTeamDataCommitPaths "flagged" "$MDAT_DATA_ROOT/flagged.md"'
rigAssert "a direct commit leaves the sync flag raised" "$( [ -e "$rigOwed" ] && printf raised || printf none )" "raised"

echo "-- origin moved and the store holds an unrelated uncommitted file: the sync pulls in and pushes out --"
git -C "$rigTmp/adv" pull -q --no-rebase 2> /dev/null || rigRefuse "could not refresh the second clone"
printf 'from elsewhere again\n' > "$rigTmp/adv/elsewhere-two.md"
git -C "$rigTmp/adv" add -A && git -C "$rigTmp/adv" commit -q -m "elsewhere two" || rigRefuse "could not advance the remote again"
git -C "$rigTmp/adv" push -q origin main 2> /dev/null || rigRefuse "could not push the second advance"
printf 'not committed\n' >> "$rigStore/board-move.md"
rigRun "$rigTmp/p7" 'AgentsToolsTeamDataPushIfAhead "the check close four"'
rigAssert "nothing ahead, nothing behind" "$( rigAhead ):$( rigBehind )" "0:0"
rigAssert "the uncommitted change stays in place, uncommitted" "$( git -C "$rigStore" status --porcelain -- board-move.md | cut -c1-2 )" " M"

echo "-- nothing to send and origin moved: an idle pull brings it in --"
git -C "$rigTmp/adv" pull -q --no-rebase 2> /dev/null || rigRefuse "could not refresh the second clone"
printf 'while idle\n' > "$rigTmp/adv/elsewhere-idle.md"
git -C "$rigTmp/adv" add -A && git -C "$rigTmp/adv" commit -q -m "elsewhere idle" || rigRefuse "could not advance the remote again"
git -C "$rigTmp/adv" push -q origin main 2> /dev/null || rigRefuse "could not push the idle advance"
rigRun "$rigTmp/p8" 'AgentsToolsTeamDataPushIfAhead "the check close five" pull'
rigAssert "the pull brought origin in" "$( [ -f "$rigStore/elsewhere-idle.md" ] && printf here || printf absent ):$( rigAhead ):$( rigBehind )" "here:0:0"

echo "-- queued writes go out as one commit --"
rigBefore="$( git -C "$rigStore" rev-list --count HEAD )"
printf 'batch one\n' > "$rigStore/batch-one.md"
printf 'batch two\n' > "$rigStore/batch-two.md"
rigRun "$rigTmp/p9" 'queueDir="$( AgentsToolsTeamDataCommit )" ; mkdir -p "$queueDir"
	printf "\nfirst\n%s\n" "$MDAT_DATA_ROOT/batch-one.md" > "$queueDir/write.one.entry"
	printf "\nsecond\n%s\n" "$MDAT_DATA_ROOT/batch-two.md" > "$queueDir/write.two.entry"
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamDataThread.decl.include"
	{ AgentsToolsTeamDataThreadPass commit ; } 3> /dev/null'
rigAssert "two queued writes, one commit" "$(( $( git -C "$rigStore" rev-list --count HEAD ) - rigBefore )):$( git -C "$rigStore" ls-files batch-one.md batch-two.md | wc -l | tr -d ' ' )" "1:2"

echo "-- a conflict the tooling cannot settle reaches the coordinator's duty session, once --"
mkdir -p "$rigWs/.local/agents/schedule/duty-session" "$rigWs/.local/agents/sessions/rig-duty"
printf 'rig-duty\n' > "$rigWs/.local/agents/schedule/duty-session/magic-coordinator"
git -C "$rigTmp/adv" pull -q --no-rebase 2> /dev/null || rigRefuse "could not refresh the second clone"
printf 'changed there\n' >> "$rigTmp/adv/batch-one.md"
git -C "$rigTmp/adv" commit -q -a -m "changed there" && git -C "$rigTmp/adv" push -q origin main 2> /dev/null || rigRefuse "could not push the conflicting change"
mkdir -p "$rigStore/.git/hooks"
printf '#!/bin/sh\nexit 1\n' > "$rigStore/.git/hooks/pre-commit"
cp "$rigStore/.git/hooks/pre-commit" "$rigStore/.git/hooks/pre-merge-commit"
chmod +x "$rigStore/.git/hooks/pre-commit" "$rigStore/.git/hooks/pre-merge-commit"
rigRun "$rigTmp/p10" 'git -C "$MDAT_DATA_ROOT" rm -q batch-one.md && git -C "$MDAT_DATA_ROOT" commit --no-verify -q -m "deleted here"
	AgentsToolsTeamDataPushIfAhead "the check close six" ; AgentsToolsTeamDataPushIfAhead "the check close seven"'
grep -F 'WARNING' "$rigTmp/p10.err"
rigAssert "one emergency message waits for the duty session" "$( cat "$rigWs/.local/agents/sessions/rig-duty/chat.inbox"/*.msg 2> /dev/null | grep -c 'team-data conflict' )" "1"

echo "-- nobody was called: a merge left unsettled calls again --"
rm -f "$rigStore/.git/team-data-conflict.told" "$rigWs/.local/agents/sessions/rig-duty/chat.inbox"/*.msg
rigRun "$rigTmp/p11" 'git -C "$MDAT_DATA_ROOT" merge --no-ff --no-commit origin/main > /dev/null 2>&1
	AgentsToolsTeamDataPushIfAhead "the check close eight"'
rigAssert "control: the merge stands unfinished" "$( [ -e "$rigStore/.git/MERGE_HEAD" ] && printf unfinished || printf none )" "unfinished"
rigAssert "a later push calls the duty session for the unsettled merge" "$( cat "$rigWs/.local/agents/sessions/rig-duty/chat.inbox"/*.msg 2> /dev/null | grep -c 'team-data conflict' )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ TEAM DATA PUSH OWED CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'TEAM_DATA_PUSH_OWED: OK (%d assertions, offline, temp stores only)\n' "$rigPassCount"
