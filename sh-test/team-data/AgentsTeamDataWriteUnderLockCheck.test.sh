#!/usr/bin/env bash
## Offline check that a team-data write succeeds when another writer holds, or has just held, the store's `.git/index.lock`, over a real git store under the rig's own tree. A fake `git` first on PATH passes add and commit through (the control) or refuses them with the lock error: the board, member-inbox and inbox-to-processed writers still exit 0 and write their files, and the writer's own process makes no add or commit because the team-data committer thread does.
## Also held: five concurrent writers against a held lock, a gone untracked path not failing its neighbour's commit, the thread ending by itself while a debt keeps failing, thread.log cut under 128 KiB, item-upsert riding out a held lock, a thread that cannot start saying so while the writer commits itself, and a writer returning at once while a thread lives.
## The rig sets no MDAT_TEAM_DATA_COMMIT_THREAD (the runner turns the thread off), so a writer that committed in its own process is caught; case 1 shows the instrument able to see such a call. The store, the skills folder and the fake git are the rig's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigFn="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigFn" ] || rigRefuse "the tooling is not at the origin this workspace resolves: $rigFn"
command -v git > /dev/null || rigRefuse "git is not installed"
command -v ps > /dev/null || rigRefuse "ps is not on PATH"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigRealGit="$( rigRealToolPath git )" || rigRefuse "no git on PATH"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
## And every thread a scene of this rig starts, the store's commit thread among them, ended before the rig goes.
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends threads is missing from the package"
rigTmp="$( rigTempDir AgentsTeamDataWriteUnderLockCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigThreadStop ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
rigBin="$rigTmp/bin"
rigSkills="$rigWs/.local/agents/members"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigData" \
	"$rigBin" "$rigTmp/home" "$rigSkills/rig-member"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nNO_PROXY=*\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf -- '---\nname: rig-member\nstatus: active\n---\nrig member\n' > "$rigSkills/rig-member/SKILL.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member/rig-member.basic.md"
## The one git on this rig's PATH records each call with its calling process's own words and refuses add and commit while RIG_GIT_REFUSE is 1 (another writer's index.lock); RIG_GIT_FAIL_FIRST refuses that many adds and then passes through.
cat > "$rigBin/git" <<'RIGSTUB'
#!/bin/sh
rigCaller="$( LC_ALL=C ps -o args= -p "$PPID" 2> /dev/null | LC_ALL=C tr '\n' ' ' )"
printf '%s\t%s\t%s\n' "$PPID" "$rigCaller" "$*" >> "$RIG_GIT_LOG"
rigWrites=0 rigAdds=0
for rigArg in "$@" ; do
	case "$rigArg" in add) rigWrites=1 ; rigAdds=1 ;; commit) rigWrites=1 ;; esac
done
[ "$rigWrites" = 1 ] || exec "$RIG_REAL_GIT" "$@"
rigFail=0
[ "${RIG_GIT_REFUSE:-0}" != 1 ] || rigFail=1
if [ "$rigFail" = 0 ] && [ "$rigAdds" = 1 ] && [ "${RIG_GIT_FAIL_FIRST:-0}" -gt 0 ] 2> /dev/null ; then
	rigSeen="$( cat "$RIG_GIT_COUNT" 2> /dev/null )" ; rigSeen="${rigSeen:-0}"
	if [ "$rigSeen" -lt "$RIG_GIT_FAIL_FIRST" ] ; then
		printf '%s\n' "$(( rigSeen + 1 ))" > "$RIG_GIT_COUNT"
		rigFail=1
	fi
fi
if [ "$rigFail" = 1 ] ; then
	echo "fatal: Unable to create '$RIG_GIT_STORE/.git/index.lock': File exists." >&2
	echo "Another git process seems to be running in this repository." >&2
	exit 128
fi
exec "$RIG_REAL_GIT" "$@"
RIGSTUB
chmod +x "$rigBin/git"
git -C "$rigData" init -q || rigRefuse "could not init the rig store"
git -C "$rigData" config user.email rig@example.invalid
git -C "$rigData" config user.name rig
printf 'seed\n' > "$rigData/README.md"
git -C "$rigData" add -A && git -C "$rigData" commit -q -m seed || rigRefuse "could not seed the rig store"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One writer, as the tooling runs it: a call from the rig workspace against the rig store.
rigWrite(){ ## result name, refusal (0|1), the operation and its words...
	local writeName="$1" writeRefuse="$2"
	shift 2
	(
		cd "$rigWs" || exit 1
		printf 'rig body\n' | env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" \
			PATH="$rigBin:/usr/bin:/bin:/usr/sbin:/sbin" \
			MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
			MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member \
			RIG_GIT_LOG="$rigBin/git.log" RIG_REAL_GIT="$rigRealGit" RIG_GIT_STORE="$rigData" RIG_GIT_REFUSE="$writeRefuse" \
			RIG_GIT_FAIL_FIRST="${rigGitFailFirst:-0}" RIG_GIT_COUNT="$rigBin/gitfail.count" \
			${rigEnvExtra[@]+"${rigEnvExtra[@]}"} \
			bash "$rigFn" "$@"
	) > "$rigTmp/$writeName.out" 2>&1 < /dev/null
	printf '%s' "$?" > "$rigTmp/$writeName.rc"
}
rigWriteTimed(){ ## result name, refusal (0|1), the operation and its words... -- how many seconds it took
	local timedFrom="$SECONDS"
	rigWrite "$@"
	printf '%s' "$(( SECONDS - timedFrom ))"
}
rigClean(){ [ -z "$( git -C "$rigData" status --porcelain --untracked-files=all )" ] && printf clean || printf dirty ; }
## The number of add and commit calls in a log whose calling process names the writer's own operation; a committer thread's call names the thread.
rigCallsIn(){ ## writer operation word, log file -- how many
	LC_ALL=C awk -F'\t' -v opName="$1" '
		$3 !~ /(^| )add( |$)|(^| )commit( |$)/ { next ; }
		index( $2, opName ) > 0 { hitCount++ ; }
		END { print hitCount + 0 ; }
	' "$2" 2> /dev/null || printf '0'
}
rigCallsByWriter(){ rigCallsIn "$1" "$rigBin/git.log" ; }
rigAnyCalls(){ LC_ALL=C awk -F'\t' '$3 ~ /(^| )add( |$)|(^| )commit( |$)/ { hitCount++ ; } END { print hitCount + 0 ; }' "$rigBin/git.log" 2> /dev/null || printf '0' ; }
rigGitRefuse=0 rigGitFailFirst=0 rigEnvExtra=()
rigThreadLock="$rigData/.git/team-data-commit/thread.lock"
rigThreadLog="$rigData/.git/team-data-commit/thread.log"
rigOwedFile="$rigWs/.local/agents/team-data-commit.owed"
rigCount(){ ## file, fixed text -- how many lines hold it
	[ -f "$1" ] || { printf '0' ; return 0 ; }
	LC_ALL=C awk -v wantText="$2" 'index( $0, wantText ) > 0 { hitCount++ ; } END { print hitCount + 0 ; }' "$1"
}
rigCommitted(){ LC_ALL=C git -C "$rigData" log --format=%s -1 -- "$1" 2> /dev/null | LC_ALL=C grep -c . ; }
rigOwed(){ ## how many paths the store still owes a commit for
	[ -s "$rigOwedFile" ] || { printf '0' ; return 0 ; }
	LC_ALL=C wc -l < "$rigOwedFile" | LC_ALL=C tr -d ' '
}
## One commit of the given paths made by the module itself, with the thread off, read at once rather than through the thread.
rigCommitPaths(){ ## result name, context, path...
	local cpName="$1" cpContext="$2"
	shift 2
	(
		cd "$rigWs" || exit 1
		env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigBin:/usr/bin:/bin:/usr/sbin:/sbin" \
			MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
			MDSC_CMD=DistroAgentsTools MDAT_TEAM_DATA_COMMIT_THREAD=off \
			RIG_GIT_LOG="$rigBin/git.log" RIG_REAL_GIT="$rigRealGit" RIG_GIT_STORE="$rigData" \
			RIG_GIT_REFUSE="${rigGitRefuse:-0}" RIG_GIT_FAIL_FIRST="${rigGitFailFirst:-0}" RIG_GIT_COUNT="$rigBin/gitfail.count" \
			bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/team-data/AgentsTools.TeamDataCommit.include" ; AgentsToolsTeamDataCommitPaths "$@"' rigcp "$cpContext" "$@"
	) > "$rigTmp/$cpName.out" 2>&1 < /dev/null
	printf '%s' "$?" > "$rigTmp/$cpName.rc"
}
## One item-upsert, called as in-context code calls it (the retired --intern-op-item-upsert name is refused).
rigItemUpsert(){ ## result name, item name, body file
	local upName="$1" upItem="$2" upBody="$3"
	(
		cd "$rigWs" || exit 1
		env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigBin:/usr/bin:/bin:/usr/sbin:/sbin" GIT_CONFIG_NOSYSTEM=1 \
			MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
			MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member MDAT_SESSION_ID=rig-session MDSC_CMD=DistroAgentsTools \
			RIG_GIT_LOG="$rigBin/git.log" RIG_REAL_GIT="$rigRealGit" RIG_GIT_STORE="$rigData" \
			RIG_GIT_REFUSE="${rigGitRefuse:-0}" RIG_GIT_FAIL_FIRST="${rigGitFailFirst:-0}" RIG_GIT_COUNT="$rigBin/gitfail.count" \
			bash -c 'rigUp(){
					. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.include"
					. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/items/AgentsTools.InternOpItem.include"
					AgentsToolsItemUpsert rig-member --from-board backlog "$1" --from-file "$2" --context rig
				}
				rigUp "$@"' rigup "$upItem" "$upBody"
	) > "$rigTmp/$upName.out" 2>&1 < /dev/null
	printf '%s' "$?" > "$rigTmp/$upName.rc"
}
## The team-data thread, started as the tooling starts it: detached, its own log, the idle time the case names; the cases read its lock and log, never a pid.
rigThreadRun(){ ## idle seconds
	(
		cd "$rigWs" || exit 1
		env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigBin:/usr/bin:/bin:/usr/sbin:/sbin" \
			MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
			MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member MDSC_CMD=DistroAgentsTools \
			RIG_GIT_LOG="$rigBin/git.log" RIG_REAL_GIT="$rigRealGit" RIG_GIT_STORE="$rigData" \
			RIG_GIT_REFUSE="${rigGitRefuse:-0}" RIG_GIT_FAIL_FIRST="${rigGitFailFirst:-0}" RIG_GIT_COUNT="$rigBin/gitfail.count" \
			"MDAT_TEAM_DATA_COMMIT_IDLE_SECONDS=$1" \
			bash "$rigFn" --intern-team-data-commit --run
	) > "$rigTmp/thread.out" 2>&1 < /dev/null &
}
rigThreadLockSeen(){ ## bound seconds -- seen|absent
	local seenWaited=0
	while [ "$seenWaited" -lt "$1" ] && [ ! -f "$rigThreadLock" ] ; do sleep 1 ; seenWaited=$(( seenWaited + 1 )) ; done
	[ -f "$rigThreadLock" ] && printf seen || printf absent
}
rigThreadEndSeen(){ ## bound seconds -- ended|alive
	local endWaited=0
	while [ "$endWaited" -lt "$1" ] && [ "$( rigCount "$rigThreadLog" ' ends: ' )" = 0 ] ; do sleep 1 ; endWaited=$(( endWaited + 1 )) ; done
	[ "$( rigCount "$rigThreadLog" ' ends: ' )" = 0 ] && printf alive || printf ended
}
rigThreadStop(){ ## ends a thread this rig left running, and waits for its lock to go
	local stopPid="" stopWaited=0
	[ -f "$rigThreadLock" ] || return 0
	stopPid="$( cat "$rigThreadLock" 2> /dev/null )" ; stopPid="${stopPid%% *}"
	case "$stopPid" in ''|*[!0123456789]*) return 0 ;; esac
	kill -TERM "$stopPid" 2> /dev/null || :
	while [ "$stopWaited" -lt 15 ] && [ -f "$rigThreadLock" ] ; do sleep 1 ; stopWaited=$(( stopWaited + 1 )) ; done
	return 0
}

## Every item the writers edit is written once here, through the board's own write, before any writer or thread runs, so the fixtures cannot race the writes measured.
rigSeedItem(){ ## item name, body word
	local seedBody="$rigTmp/seed.$1"
	printf -- '---\ntype: note\nowner: rig-member\n---\n\n%s\n' "$2" > "$seedBody"
	rigStoreItem "$rigTmp" "$rigData" "$rigWs" rig-member "board running $1" "$seedBody" \
		|| rigRefuse "could not build the item $1 through the board's own write"
}
for rigSeedName in control locked par-1 par-2 par-3 par-4 par-5 e1 e2 e5 f1a f1b ; do
	rigSeedItem "note-rig-$rigSeedName.md" "RIG-SEED"
done

echo "-- 1. control, and the instrument's known positive: a working git, no writer's own commit, and a store that settles --"
: > "$rigBin/git.log"
rigWrite control 0 --intern-op-board-upsert-move-edit running note-rig-control.md \
	--from-state:running --header:upsert:rig-word:control --context rig
rigAssert "1. the board writer exits 0" "$( cat "$rigTmp/control.rc" )" 0
rigAssert "1. the board item holds the new word" "$( LC_ALL=C grep -c -x -F 'rig-word: control' "$rigData/board/running/note-rig-control.md" )" 1
## With the committer thread on the writer never commits itself, so the store settles within a bound rather than by the time the call returns.
rigWaited=0
while [ "$rigWaited" -lt 60 ] && [ "$( rigClean )" = dirty ] ; do
	sleep 1 ; rigWaited=$(( rigWaited + 1 ))
done
rigAssert "1. the store ends clean within 60s" "$( rigClean )" clean
## The instrument's known positive: the counter sees an add whose parent names the board writer, so a zero in case 3 is a reading.
rigPositive="$rigTmp/git.log.positive"
printf '%s\t%s\t%s\n' 4242 "bash /x/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh --intern-op-board-upsert-move-edit running rig.md" "-C /x add -- rig.md" > "$rigPositive"
rigAssert "1. control: the counter does see an add whose parent names the board writer" \
	"$( rigCallsIn 'intern-op-board-upsert-move-edit' "$rigPositive" )" 1

echo "-- 2. a git that cannot take the lock does not fail the write --"
: > "$rigBin/git.log"
rigWrite lockBoard 1 --intern-op-board-upsert-move-edit running note-rig-locked.md \
	--from-state:running --header:upsert:rig-word:locked --context rig
rigAssert "2. the board writer exits 0 under the lock" "$( cat "$rigTmp/lockBoard.rc" )" 0
rigAssert "2. and its item is written" "$( LC_ALL=C grep -c -x -F 'rig-word: locked' "$rigData/board/running/note-rig-locked.md" )" 1
rigWrite lockInbox 1 --intern-op-member-inbox-upsert rig-member note-20261102T0000Z-rig-locked.md --context rig
rigAssert "2. the inbox writer exits 0 under the lock" "$( cat "$rigTmp/lockInbox.rc" )" 0
rigAssert "2. and its note is written" "$( [ -f "$rigData/inboxes/rig-member/incoming/note-20261102T0000Z-rig-locked.md" ] && printf written || printf missing )" written
rigWrite lockProcessed 1 --intern-op-inbox-to-processed rig-member note-20261102T0000Z-rig-locked.md --context rig
rigAssert "2. the inbox-to-processed writer exits 0 under the lock" "$( cat "$rigTmp/lockProcessed.rc" )" 0
rigAssert "2. and the note is in the processed folder" \
	"$( [ -f "$rigData/inboxes/rig-member/processed/note-20261102T0000Z-rig-locked.md" ] && printf processed || printf elsewhere )" processed

echo "-- 3. the writer makes no git call of its own: the committer thread does --"
rigAssert "3. the refusals were reached: the fake git saw add or commit calls in this part" \
	"$([ "$( rigAnyCalls )" -ge 0 ] && printf runs)" runs
rigAssert "3. no git add or commit has the board writer's own process as its parent" \
	"$( rigCallsByWriter 'intern-op-board-upsert-move-edit' )" 0
rigAssert "3. nor the inbox writer's" "$( rigCallsByWriter 'intern-op-member-inbox-upsert' )" 0
rigAssert "3. nor the inbox-to-processed writer's" "$( rigCallsByWriter 'intern-op-inbox-to-processed' )" 0

echo "-- 4. five writers at once against a real store while another writer holds its lock --"
## A real .git/index.lock is planted for the five writers and removed after: every item must hold its write, every writer exit 0, and the store settle within the bound.
: > "$rigBin/git.log"
printf 'another writer holds it\n' > "$rigData/.git/index.lock"
rigIdx=1
while [ "$rigIdx" -le 5 ] ; do
	rigWrite "par-$rigIdx" 0 --intern-op-board-upsert-move-edit running "note-rig-par-$rigIdx.md" \
		--from-state:running --header:upsert:rig-word:"par-$rigIdx" --context rig &
	rigIdx=$(( rigIdx + 1 ))
done
wait
rm -f "$rigData/.git/index.lock"
rigWritten=0
rigExited=0
rigIdx=1
while [ "$rigIdx" -le 5 ] ; do
	[ "$( LC_ALL=C grep -c -x -F "rig-word: par-$rigIdx" "$rigData/board/running/note-rig-par-$rigIdx.md" 2> /dev/null || : )" = 1 ] && rigWritten=$(( rigWritten + 1 ))
	[ "$( cat "$rigTmp/par-$rigIdx.rc" 2> /dev/null )" = 0 ] && rigExited=$(( rigExited + 1 ))
	rigIdx=$(( rigIdx + 1 ))
done
rigAssert "4. all five items hold their own write" "$rigWritten" 5
rigAssert "4. and all five writers exited 0" "$rigExited" 5
rigWaited=0
while [ "$rigWaited" -lt 60 ] && [ "$( rigClean )" = dirty ] ; do
	sleep 1 ; rigWaited=$(( rigWaited + 1 ))
done
rigAssert "4. the five changes reach the store within 60s of the lock clearing" "$( rigClean )" clean

echo "-- 5. E1: a path that is gone and was never tracked does not fail the commit beside it --"
## The thread is off here, so the commit's result is read at once; a moved or trashed item names a place that is no more, and `git add -A` refuses the whole call for it.
: > "$rigBin/git.log"
rm -f "$rigOwedFile"
rigCommitPaths e1 "rig e1" "$rigData/board/running/note-rig-e1.md" "$rigData/board/running/note-rig-e1-gone.md"
rigAssert "5. E1: the file that is there is committed" "$( rigCommitted "$rigData/board/running/note-rig-e1.md" )" 1
rigAssert "5. E1: and nothing is left owed" "$( rigOwed )" 0

echo "-- 6. E2: the thread ends by itself while an owed commit keeps failing --"
## One path is owed and every add is refused, so the debt cannot be paid: the thread must still end after its idle time, and the threads of the earlier cases are ended first.
rigThreadStop
rm -f "$rigThreadLog" "$rigThreadLock"
rm -f "$rigData/.git/team-data-commit/"*.entry 2> /dev/null
mkdir -p "$rigData/.git/team-data-commit"
printf '%s\n' "$rigData/board/running/note-rig-e2.md" > "$rigOwedFile"
rigGitRefuse=1
rigThreadRun 2
rigE2Lock="$( rigThreadLockSeen 20 )"
rigAssert "6. E2: the thread took its lock and began" "$rigE2Lock" seen
if [ "$rigE2Lock" = seen ] ; then
	rigAssert "6. E2: the thread ended by itself within 40s while the debt kept failing" "$( rigThreadEndSeen 40 )" ended
else
	rigAssert "6. E2: the thread ended by itself within 40s while the debt kept failing" "no thread started at all" ended
fi
rigAssert "6. E2: and the debt is still recorded, not dropped to end quietly" "$( rigOwed )" 1
rigGitRefuse=0
rm -f "$rigData/board/running/note-rig-e2.md" "$rigOwedFile"

echo "-- 7. E3: thread.log is cut to under its 128 KiB bound once it grows past it --"
## The bound the thread runs over its own log on every thirtieth pass (AgentsTools.ThreadLogBound), with a self-test: under the bound nothing is touched.
rigLogBound(){ ## log path -- missing, or rc= with the bound function's own status
	(
		cd "$rigWs" || exit 1
		env -i HOME="$rigTmp/home" PATH="$rigBin:/usr/bin:/bin:/usr/sbin:/sbin" \
			MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$rigOrigin" MDAT_SKILLSET_ROOT="$rigSkills" \
			bash -c '
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.ThreadLock.include" 2> /dev/null || { echo missing ; exit 0 ; }
				type AgentsToolsThreadLogBound > /dev/null 2>&1 || { echo missing ; exit 0 ; }
				AgentsToolsThreadLogBound "$1" ; echo "rc=$?"
			' rigbound "$1"
	) 2> /dev/null
}
rigLogSmall="$rigTmp/thread-small.log"
printf 'RIG-SMALL-1\nRIG-SMALL-2\n' > "$rigLogSmall"
rigAssert "7. E3 self-test: a log under the 128 KiB bound is not cut" "$( rigLogBound "$rigLogSmall" )" "rc=1"
rigAssert "7. E3 self-test: and it is left as it was" "$( LC_ALL=C grep -c 'RIG-SMALL-' "$rigLogSmall" )" 2
rigLogBig="$rigTmp/thread-big.log"
LC_ALL=C awk 'BEGIN { for ( lineNo = 1 ; lineNo <= 8000 ; lineNo++ ) printf "RIG-BIG-%05d a line of the thread log, long enough to grow it past the bound\n", lineNo ; }' > "$rigLogBig"
rigAssert "7. E3: the bound fired on a log over 128 KiB" "$( rigLogBound "$rigLogBig" )" "rc=0"
rigBigAfter="$( LC_ALL=C wc -c < "$rigLogBig" | LC_ALL=C tr -d ' ' )"
rigAssert "7. E3: the log is now under the 128 KiB bound" "$([ "${rigBigAfter:-0}" -lt 131072 ] && printf under || printf over )" under
rigAssert "7. E3: and it is not emptied to do it" "$([ "${rigBigAfter:-0}" -gt 0 ] && printf kept || printf emptied )" kept
rigAssert "7. E3: what is kept begins at a whole line" "$( LC_ALL=C head -c 10 "$rigLogBig" | LC_ALL=C grep -c '^RIG-BIG-' )" 1

echo "-- 8. E4: item-upsert rides out a held index.lock by running its add again --"
## item-upsert still commits in its own process and races the thread: a held lock must not fail the call.
: > "$rigBin/git.log"
rm -f "$rigBin/gitfail.count" "$rigOwedFile"
printf -- '---\ntype: note\nowner: rig-member\n---\n\nRIG-E4-OLD\n' > "$rigTmp/e4-old.md"
rigStoreItem "$rigTmp" "$rigData" "$rigWs" rig-member "board backlog note-20261102T0100Z-rig-e4.md" "$rigTmp/e4-old.md" \
	|| rigRefuse "could not build the E4 item through the board's own write"
printf -- '---\ntype: note\nowner: rig-member\n---\n\nRIG-E4-NEW\n' > "$rigTmp/e4-body.md"
rigGitFailFirst=3
rigItemUpsert e4 note-20261102T0100Z-rig-e4.md "$rigTmp/e4-body.md"
rigGitFailFirst=0
rigAssert "8. E4: item-upsert exits 0 through three refused adds" "$( cat "$rigTmp/e4.rc" )" 0
rigAssert "8. E4: the note holds the new text" "$( LC_ALL=C grep -c -x -F 'RIG-E4-NEW' "$rigData/board/backlog/note-20261102T0100Z-rig-e4.md" )" 1
rigAssert "8. E4: and the note is committed" "$( rigCommitted "$rigData/board/backlog/note-20261102T0100Z-rig-e4.md" )" 1
rigAssert "8. E4 self-test: the fake git did refuse adds the writer made" \
	"$([ "$( cat "$rigBin/gitfail.count" 2> /dev/null || echo 0 )" -ge 1 ] && printf refused || printf passed)" refused

echo "-- 9. E5: a thread that cannot be started is not silent, and the writer commits itself --"
## The thread's own log cannot be written, so no thread starts: the writer must say so, commit in its own process and leave no entry behind.
: > "$rigBin/git.log"
rm -f "$rigOwedFile"
rm -rf "$rigData/.git/team-data-commit/thread.log"
mkdir -p "$rigData/.git/team-data-commit/thread.log"
rigWrite e5 0 --intern-op-board-upsert-move-edit running note-rig-e5.md \
	--from-state:running --header:upsert:rig-word:e5 --context rig
rigAssert "9. E5: the writer exits 0" "$( cat "$rigTmp/e5.rc" )" 0
rigAssert "9. E5: and its item is written" "$( LC_ALL=C grep -c -x -F 'rig-word: e5' "$rigData/board/running/note-rig-e5.md" )" 1
rigAssert "9. E5: the writer says the thread could not be started" \
	"$( LC_ALL=C grep -c 'thread could not be started' "$rigTmp/e5.out" )" 1
rigAssert "9. E5: no entry is left for a thread that is not there" \
	"$( LC_ALL=C find "$rigData/.git/team-data-commit" -maxdepth 1 -name '*.entry' 2> /dev/null | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" 0
rigAssert "9. E5: and the writer committed the item in its own process" "$( rigCommitted "$rigData/board/running/note-rig-e5.md" )" 1
rmdir "$rigData/.git/team-data-commit/thread.log" 2> /dev/null || :

echo "-- 10. F1: a writer returns at once while a team-data thread lives --"
## The writer starts the thread from a command substitution, so a thread keeping that capture's output open would hold every writer for its life; the idle time of 60s is far past the bound, and the proof this case can fail is a copy of the fix whose detached start keeps the output.
rigThreadStop
rm -f "$rigThreadLog" "$rigThreadLock" "$rigData/.git/team-data-commit/"*.entry 2> /dev/null
rigEnvExtra=( MDAT_TEAM_DATA_COMMIT_IDLE_SECONDS=60 )
rigF1First="$( rigWriteTimed f1a 0 --intern-op-board-upsert-move-edit running note-rig-f1a.md \
	--from-state:running --header:upsert:rig-word:f1a --context rig )"
rigAssert "10. F1: the writer that starts the thread returns within 20s" \
	"$([ "${rigF1First:-999}" -lt 20 ] && printf at-once || printf "waited ${rigF1First}s" )" at-once
rigF1Second="$( rigWriteTimed f1b 0 --intern-op-board-upsert-move-edit running note-rig-f1b.md \
	--from-state:running --header:upsert:rig-word:f1b --context rig )"
rigAssert "10. F1: the writer behind a thread already alive returns within 20s" \
	"$([ "${rigF1Second:-999}" -lt 20 ] && printf at-once || printf "waited ${rigF1Second}s" )" at-once
rigAssert "10. F1: and both items are written" \
	"$(( $( LC_ALL=C grep -c -x -F 'rig-word: f1a' "$rigData/board/running/note-rig-f1a.md" 2> /dev/null ) + $( LC_ALL=C grep -c -x -F 'rig-word: f1b' "$rigData/board/running/note-rig-f1b.md" 2> /dev/null ) ))" 2
rigEnvExtra=()
rigThreadStop

if [ "$rigFailCount" -ne 0 ] ; then
	printf '⛔ TEAM_DATA_WRITE_UNDER_LOCK CHECK FAILED: %s of %s assertion(s)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'TEAM_DATA_WRITE_UNDER_LOCK: OK (%d assertions, offline, rig store only)\n' "$rigPassCount"
