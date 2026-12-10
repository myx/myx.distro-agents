#!/usr/bin/env bash
## Check on the shared on-demand thread and its first use, the team-data committer. Held: a caller reads the handler's own answer (a second handler shows the instrument can fail); two callers at once are each answered; a no-answer call returns at once; a gone reply fifo does not end the thread; a silent handler reads served-and-empty and a folder with no thread rc 1.
## Held also: the thread ends on its idle bound and on TERM and gives its lock back; a start says alive or starts one; a request written at the thread's birth is answered; an unreadable lock is no living thread; a dead holder's lock is taken over; two starts at once start one thread.
## Offline: every thread, store and reply fifo is under this rig's own temp folder.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
for rigInc in "$rigOrigin/myx/myx.distro-agents/sh-lib"/*/AgentsTools.OnDemandThread.include ; do break ; done

[ -f "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: the tooling is not at the origin this workspace resolves: $rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigInc" ] || { echo "⛔ ERROR: the on-demand thread include is not at the origin this workspace resolves: $rigOrigin/myx/myx.distro-agents/sh-lib/*/AgentsTools.OnDemandThread.include -- refusing to report a result" >&2 ; exit 1 ; }
command -v git > /dev/null || { echo "⛔ ERROR: git is not installed -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
## Every thread on the shared on-demand pattern is ended by its lock before the rig goes.
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOnDemandThreadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigThreadsStop ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The owner the thread serves here: its handler answers the request's fields, its tick counts itself, and a second handler answers other words.
rigOwner="$rigTmp/owner.sh"
cat > "$rigOwner" <<'RIGOWNER'
rigAnswerHandler(){
	if [ "${1:-}" = "wrong" ] ; then
		printf 'the other words\n' >&3
	else
		printf 'handled %s\n' "${1:-nothing}" >&3
	fi
	return 0
}
rigSilentHandler(){ return 0 ; }
rigTickCount(){ printf 'tick\n' >> "$RIG_TICK_FILE" ; }
rigTickWork(){ return 2 ; }
RIGOWNER

## One serving thread of its own, under its own folder: started in the background as an owner starts one, stopped by its pid.
rigThreadsStop(){
	[ -z "${rigThreadPids:-}" ] || rigProcSignal TERM $rigThreadPids
	rigThreadPids=""
}
rigThreadPids=""
rigServe(){ ## folder, idle seconds, handler, tick -- starts a serving thread there
	(
		cd "$rigTmp" || exit 1
		. "$rigInc" || exit 1
		. "$rigOwner" || exit 1
		AgentsToolsOnDemandThreadServe "$1" "$2" "$3" "$4" no
	) >> "$1.log" 2>&1 &
	rigThreadPids="$rigThreadPids $!" ; rigProcNote "${rigThreadPids##* }"
	rigWaitForFifo "$1"
}
rigWaitForFifo(){ ## folder -- up to 20s, then says so loudly
	local fifoWaited=0
	while [ "$fifoWaited" -lt 20 ] && [ ! -p "$1/request.fifo" ] ; do sleep 1 ; fifoWaited=$(( fifoWaited + 1 )) ; done
	[ -p "$1/request.fifo" ] || { echo "⛔ ERROR: the thread never made its request fifo: $1" >&2 ; exit 1 ; }
}
rigAsk(){ ## folder, bound, the request's fields... -- the answer, and the caller's own rc beside it
	(
		. "$rigInc" || exit 1
		AgentsToolsOnDemandThreadAsk "$@"
	) > "$rigTmp/ask.out" 2>&1
	printf '%s' "$?"
}

echo "-- control: a caller's answer is the handler's own words --"
rigDir1="$rigTmp/thread1"
mkdir -p "$rigDir1"
export RIG_TICK_FILE="$rigTmp/ticks1"
rigServe "$rigDir1" 20 rigAnswerHandler rigTickCount
rigAssert "the caller's ask exits 0" "$( rigAsk "$rigDir1" 8 hello )" 0
rigAssert "and its answer is the handler's own words" "$( cat "$rigTmp/ask.out" 2> /dev/null )" "handled hello"
## The known positive for the assertion above: the same reading, against words the assertion does not claim.
rigDir1b="$rigTmp/thread1b"
mkdir -p "$rigDir1b"
rigServe "$rigDir1b" 20 rigAnswerHandler rigTickCount
rigAsk "$rigDir1b" 8 wrong > /dev/null
rigAssert "the instrument is not blind: other words read as other words" "$( cat "$rigTmp/ask.out" 2> /dev/null )" "the other words"
rigThreadsStop

echo "-- two callers at once are each answered with their own request --"
rigDir2="$rigTmp/thread2"
mkdir -p "$rigDir2"
export RIG_TICK_FILE="$rigTmp/ticks2"
rigServe "$rigDir2" 20 rigAnswerHandler rigTickCount
(
	. "$rigInc" || exit 1
	AgentsToolsOnDemandThreadAsk "$rigDir2" 10 first
) > "$rigTmp/ask2a.out" 2>&1 &
rigAskFirst=$!
(
	. "$rigInc" || exit 1
	AgentsToolsOnDemandThreadAsk "$rigDir2" 10 second
) > "$rigTmp/ask2b.out" 2>&1 &
rigAskSecond=$!
wait "$rigAskFirst" ; wait "$rigAskSecond"
rigAssert "the first caller holds its own answer" "$( cat "$rigTmp/ask2a.out" )" "handled first"
rigAssert "the second caller holds its own answer" "$( cat "$rigTmp/ask2b.out" )" "handled second"
rigThreadsStop

echo "-- a caller that wants no answer returns at once, and its work is done --"
rigDir3="$rigTmp/thread3"
mkdir -p "$rigDir3"
export RIG_TICK_FILE="$rigTmp/ticks3"
rigServe "$rigDir3" 20 rigAnswerHandler rigTickCount
rigFrom="$SECONDS"
rigAsk "$rigDir3" - fire > /dev/null
rigTook=$(( SECONDS - rigFrom ))
rigAssert "and it returns in under 3s" "$( [ "$rigTook" -lt 3 ] && printf at-once || printf 'took %ss' "$rigTook" )" at-once
sleep 2
rigAssert "its request reached the handler" "$( [ -s "$rigTmp/ticks3" ] && printf ticked || printf quiet )" ticked
rigThreadsStop

echo "-- a request naming a reply fifo that is gone does not end the thread --"
rigDir4="$rigTmp/thread4"
mkdir -p "$rigDir4"
export RIG_TICK_FILE="$rigTmp/ticks4"
rigServe "$rigDir4" 20 rigAnswerHandler rigTickCount
mkfifo "$rigDir4/reply.gone" 2> /dev/null
exec 7<> "$rigDir4/reply.gone"
printf 'gone\t%s\n' "$rigDir4/reply.gone" > "$rigDir4/request.fifo"
exec 7>&-
rm -f "$rigDir4/reply.gone"
sleep 2
rigAssert "the thread is still there" "$( [ -e "$rigDir4/thread.lock" ] && printf 1 || printf 0 )" 1
rigAsk "$rigDir4" 8 after > /dev/null
rigAssert "and the next caller is still answered" "$( cat "$rigTmp/ask.out" 2> /dev/null )" "handled after"
rigThreadsStop

echo "-- a handler that ran and said nothing reads as served-and-empty; no thread at all is no answer --"
rigDir5="$rigTmp/thread5"
mkdir -p "$rigDir5"
export RIG_TICK_FILE="$rigTmp/ticks5"
rigServe "$rigDir5" 20 rigSilentHandler rigTickCount
rigAssert "a caller served by a silent handler reads rc 0, its answer empty" "$( rigAsk "$rigDir5" 5 quiet )" 0
rigAssert "and its answer is empty" "$( cat "$rigTmp/ask.out" 2> /dev/null )" ""
rigAssert "and the caller left no reply fifo behind" \
	"$( LC_ALL=C find "$rigDir5" -maxdepth 1 -name 'reply.*' 2> /dev/null | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" 0
rigThreadsStop
## The other direction: a folder with no thread at all is still no answer, and is rc 1.
rigDir5b="$rigTmp/thread5b"
mkdir -p "$rigDir5b"
rigAssert "a folder holding no thread reads rc 1, so the two outcomes separate" "$( rigAsk "$rigDir5b" 2 quiet )" 1

echo "-- the thread ends by itself once no request came for its idle bound --"
rigDir6="$rigTmp/thread6"
mkdir -p "$rigDir6"
export RIG_TICK_FILE="$rigTmp/ticks6"
rigServe "$rigDir6" 3 rigAnswerHandler rigTickCount
rigAssert "the thread held its lock while it lived" "$( [ -e "$rigDir6/thread.lock" ] && printf 1 || printf 0 )" 1
rigWaited=0
while [ "$rigWaited" -lt 25 ] && [ -e "$rigDir6/thread.lock" ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "and gave its lock back within 25s of its idle bound" "$( [ -e "$rigDir6/thread.lock" ] && printf 1 || printf 0 )" 0
rigAssert "its log says why it left" "$( LC_ALL=C grep -c 'no request came for' "$rigDir6.log" )" 1
rigThreadsStop

echo "-- TERM ends the thread, and it gives its lock back --"
rigDir7="$rigTmp/thread7"
mkdir -p "$rigDir7"
export RIG_TICK_FILE="$rigTmp/ticks7"
(
	cd "$rigTmp" || exit 1
	. "$rigInc" || exit 1
	. "$rigOwner" || exit 1
	AgentsToolsOnDemandThreadServe "$rigDir7" 300 rigAnswerHandler rigTickCount no
) >> "$rigDir7.log" 2>&1 &
rigSeven="$!" ; rigProcNote "$rigSeven"
rigWaitForFifo "$rigDir7"
rigProcSignal TERM "$rigSeven"
rigWaited=0
while [ "$rigWaited" -lt 10 ] && kill -0 "$rigSeven" 2> /dev/null ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "the thread ended on TERM within 10s" "$( [ "$rigWaited" -lt 10 ] && printf ended || printf alive )" ended
rigAssert "and gave its lock back" "$( [ -e "$rigDir7/thread.lock" ] && printf 1 || printf 0 )" 0
rigAssert "its log names the TERM" "$( LC_ALL=C grep -c 'ended by TERM' "$rigDir7.log" )" 1

echo "-- a start says alive for a living thread, and starts one where none lives --"
rigDir8="$rigTmp/thread8"
mkdir -p "$rigDir8"
export RIG_TICK_FILE="$rigTmp/ticks8"
rigSaid8="$( . "$rigInc" || exit 1 ; . "$rigOwner" || exit 1 ; AgentsToolsOnDemandThreadStart "$rigDir8" --intern-team-data-commit --one )"
rigAssert "a start with no thread there starts one" "$( printf '%s\n' "$rigSaid8" | LC_ALL=C awk 'NR == 1 { print $1 ; }' )" started
rigWaitForFifo "$rigDir8"
## The started process holds the start's claim until it ends. Its operation serves another folder, so it ends, and the thread below takes the lock it left.
rigPid8="$( printf '%s\n' "$rigSaid8" | LC_ALL=C sed -n '1s/^started //p' )"
rigWaited=0
while [ -n "$rigPid8" ] && [ "$rigWaited" -lt 20 ] && kill -0 "$rigPid8" 2> /dev/null ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
(
	cd "$rigTmp" || exit 1
	. "$rigInc" || exit 1
	. "$rigOwner" || exit 1
	AgentsToolsOnDemandThreadServe "$rigDir8" 30 rigAnswerHandler rigTickCount no
) >> "$rigDir8.log" 2>&1 &
rigThreadPids="$rigThreadPids $!" ; rigProcNote "${rigThreadPids##* }"
rigWaited=0
while [ "$rigWaited" -lt 20 ] && [ ! -e "$rigDir8/thread.lock" ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "a start over a living thread says alive" \
	"$( . "$rigInc" || exit 1 ; AgentsToolsOnDemandThreadStart "$rigDir8" --intern-team-data-commit --one | LC_ALL=C awk '{ print $1 ; }' )" alive
rigThreadsStop

echo "-- the team data's first use: a request fifo and the commit reaching the store --"
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
rigSkills="$rigWs/.local/agents/members"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigTmp/home" "$rigSkills/rig-member" "$rigData"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nNO_PROXY=*\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf -- '---\nname: rig-member\nstatus: active\n---\nrig member\n' > "$rigSkills/rig-member/SKILL.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member/rig-member.basic.md"
git -C "$rigData" init -q || { echo "⛔ ERROR: could not init the rig store -- refusing to report a result" >&2 ; exit 1 ; }
git -C "$rigData" config user.email rig@example.invalid
git -C "$rigData" config user.name rig
printf 'seed\n' > "$rigData/README.md"
git -C "$rigData" add -A && git -C "$rigData" commit -q -m seed || { echo "⛔ ERROR: could not seed the rig store -- refusing to report a result" >&2 ; exit 1 ; }
rigThreadFolder="$rigData/.git/team-data-commit"
rigOwnerBoardWrite running "note-rig-s12.md" -- '---\ntype: note\nowner: rig-member\n---\n\nRIG-S12\n'
(
	cd "$rigWs" || exit 1
	printf 'rig body\n' | env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member \
		MDAT_TEAM_DATA_COMMIT_WAIT=yes \
		bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-board-upsert-move-edit running note-rig-s12.md \
			--from-state:running --header:upsert:rig-word:s12 --context rig
) > "$rigTmp/s12.out" 2>&1 < /dev/null
rigAssert "the writer exits 0" "$?" 0
rigAssert "its item holds the new word" "$( LC_ALL=C grep -c -x -F 'rig-word: s12' "$rigData/board/running/note-rig-s12.md" )" 1
rigAssert "the thread's request fifo is there" "$( [ -p "$rigThreadFolder/request.fifo" ] && printf fifo || printf none )" fifo
rigAssert "and the thread is the one the store's writers start" \
	"$( LC_ALL=C grep -c 'the thread runs as pid' "$rigThreadFolder/thread.log" 2> /dev/null )" 1
rigWaited=0
while [ "$rigWaited" -lt 30 ] && [ -n "$( git -C "$rigData" status --porcelain --untracked-files=all )" ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "the store ends clean within 30s" \
	"$( [ -z "$( git -C "$rigData" status --porcelain --untracked-files=all )" ] && printf clean || printf dirty )" clean
rigAssert "and the item's own path is committed" \
	"$( LC_ALL=C git -C "$rigData" log --format=%s -1 -- board/running/note-rig-s12.md 2> /dev/null | LC_ALL=C grep -c . )" 1
## The store's thread is this rig's, and it is ended here rather than left behind.
if [ -f "$rigThreadFolder/thread.lock" ] ; then
	rigProcNoteFrom "$rigThreadFolder/thread.lock" ; { IFS=' ' read -r rigLockPid rigLockStart ; } < "$rigThreadFolder/thread.lock" || : ; rigProcSignal TERM "$rigLockPid"
	rigWaited=0
	while [ "$rigWaited" -lt 15 ] && [ -f "$rigThreadFolder/thread.lock" ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
fi
rigAssert "the rig's own thread is ended, with no lock left" "$( [ -f "$rigThreadFolder/thread.lock" ] && printf locked || printf clear )" clear

## A request written at the thread's birth is not lost: the start holds the fifo open across its fork.
echo "-- a request written the moment a thread is started is answered --"
rigData10="$rigTmp/store10"
mkdir -p "$rigTmp/ws10/.local/agents" "$rigData10"
git -C "$rigData10" init -q || { echo "⛔ ERROR: could not init the store of the birth request -- refusing to report a result" >&2 ; exit 1 ; }
git -C "$rigData10" config user.email rig@example.invalid
git -C "$rigData10" config user.name rig
printf 'seed\n' > "$rigData10/README.md"
git -C "$rigData10" add -A && git -C "$rigData10" commit -q -m seed || { echo "⛔ ERROR: could not seed the store of the birth request -- refusing to report a result" >&2 ; exit 1 ; }
rigAnswered=0
rigRound=1
while [ "$rigRound" -le 3 ] ; do
	(
		cd "$rigTmp" || exit 1
		MDAT_DATA_ROOT="$rigData10" MMDAPP="$rigTmp/ws10" MDLT_ORIGIN="$rigOrigin" MDAT_TEAM_DATA_COMMIT_IDLE_SECONDS=20 \
			bash -c '
				. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.OnDemandThread.include || exit 1
				threadFolder="$( . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.TeamDataCommit.include || exit 1 ; AgentsToolsTeamDataThreadDir )" || exit 1
				AgentsToolsOnDemandThreadStart "$threadFolder" --intern-team-data-commit --run > /dev/null
				AgentsToolsOnDemandThreadAsk "$threadFolder" 40 commit
			' rigten > "$rigTmp/ask10.out" 2>&1 || exit 1
		printf 'answered\n' > "$rigTmp/ask10.ok"
	) > /dev/null 2>&1 &
	rigTen=$!
	rigWaited=0
	while [ "$rigWaited" -lt 60 ] && [ ! -f "$rigTmp/ask10.ok" ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
	[ ! -f "$rigTmp/ask10.ok" ] || rigAnswered=$(( rigAnswered + 1 ))
	printf 'round %s waited %ss: %s\n' "$rigRound" "$rigWaited" "$( LC_ALL=C tr '\n' ' ' < "$rigTmp/ask10.out" 2> /dev/null )" >> "$rigTmp/ask10.detail"
	rm -f "$rigTmp/ask10.ok"
	if [ -f "$rigData10/.git/team-data-commit/thread.lock" ] ; then
		rigProcNoteFrom "$rigData10/.git/team-data-commit/thread.lock"
		{ IFS=' ' read -r rigLockPid rigLockStart ; } < "$rigData10/.git/team-data-commit/thread.lock" || :
		rigProcSignal TERM "$rigLockPid"
		rigWaited=0
		while [ "$rigWaited" -lt 10 ] && [ -f "$rigData10/.git/team-data-commit/thread.lock" ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
	fi
	wait "$rigTen" 2> /dev/null
	rigRound=$(( rigRound + 1 ))
done
rigAssert "all three requests written at the thread's birth are answered" "$rigAnswered" 3
[ "$rigAnswered" = 3 ] || { printf '  what each round read:\n' ; LC_ALL=C sed 's/^/    /' "$rigTmp/ask10.detail" 2> /dev/null ; }

echo "-- a lock whose holder cannot be told is no living thread --"
## The lock names this shell's pid with a start that does not match, and ps answers nothing: the holder is neither proved alive nor gone, so a start says so and starts nothing.
rigDir11="$rigTmp/thread11"
mkdir -p "$rigDir11" "$rigTmp/bin11"
printf '#!/bin/sh\nexit 1\n' > "$rigTmp/bin11/ps"
chmod +x "$rigTmp/bin11/ps"
printf '%s %s\n' "$$" "Sun_Nov__1_00:00:00_2026" > "$rigDir11/thread.lock"
rigAssert "a lock that cannot be told reads as a failed start, not an alive one" \
	"$( PATH="$rigTmp/bin11:$PATH" ; . "$rigInc" || exit 1 ; . "$rigOwner" || exit 1 ; AgentsToolsOnDemandThreadStart "$rigDir11" --intern-team-data-commit --one | LC_ALL=C awk '{ print $1 ; }' )" "failed"
rigAssert "and nothing was started there" "$( [ -p "$rigDir11/request.fifo" ] && printf fifo || printf none )" none

echo "-- a lock whose holder is gone is taken over, and the start says so --"
rigDir12="$rigTmp/t12" ; mkdir -p "$rigDir12"
## The holder: a process that ended, its pid and start kept as the lock names them.
rigGone12="$( sleep 0 & echo $! )"
printf '%s %s\n' "$rigGone12" "Sun_Nov__1_00:00:00_2026" > "$rigDir12/thread.lock"
rigSaid12="$( . "$rigInc" || exit 1 ; . "$rigOwner" || exit 1 ; AgentsToolsOnDemandThreadStart "$rigDir12" --intern-team-data-commit --one )"
rigAssert "the first line is the start, as its readers match it" "$( printf '%s\n' "$rigSaid12" | LC_ALL=C sed -n '1s/^started [0-9][0-9]*$/started/p' )" started
rigAssert "the second line names the lock that outlived its process" "$( printf '%s\n' "$rigSaid12" | LC_ALL=C sed -n '2p' )" "the lock of $rigGone12 outlived its process: taken over"
rigAssert "and the thread's log records the take-over" "$( LC_ALL=C grep -c -F "the lock of $rigGone12 Sun_Nov__1_00:00:00_2026 outlived its process: taken over by this start" "$rigDir12/thread.log" 2> /dev/null )" 1
rigPid12="$( printf '%s\n' "$rigSaid12" | LC_ALL=C sed -n '1s/^started //p' )"
[ -z "$rigPid12" ] || { rigThreadPids="$rigThreadPids $rigPid12" ; rigProcNoteFrom "$rigDir12/thread.lock" ; }

echo "-- a tick whose work stands keeps a thread alive, but in a check's rig (team-rig) it ends on its idle bound --"
rigDir13="$rigTmp/t13" ; rigDir13b="$rigTmp/t13b" ; mkdir -p "$rigDir13" "$rigDir13b"
MDAT_WORKSPACE_MODE=team-rig rigServe "$rigDir13" 2 rigSilentHandler rigTickWork
MDAT_WORKSPACE_MODE= rigServe "$rigDir13b" 2 rigSilentHandler rigTickWork
sleep 7
rigAssert "in a check's rig the thread ended on its idle bound, its lock given back" "$( [ -e "$rigDir13/thread.lock" ] && printf 1 || printf 0 )" 0
rigAssert "control: outside a rig the same thread is still there" "$( [ -e "$rigDir13b/thread.lock" ] && printf 1 || printf 0 )" 1

echo "-- of two starts at once, one claims the start and starts the thread, and the other reads the claim and says alive --"
rigData14="$rigTmp/store14"
mkdir -p "$rigTmp/ws14/.local/agents" "$rigData14"
git -C "$rigData14" init -q || { echo "⛔ ERROR: could not init the store of the two starts -- refusing to report a result" >&2 ; exit 1 ; }
git -C "$rigData14" config user.email rig@example.invalid
git -C "$rigData14" config user.name rig
printf 'seed\n' > "$rigData14/README.md"
git -C "$rigData14" add -A && git -C "$rigData14" commit -q -m seed || { echo "⛔ ERROR: could not seed the store of the two starts -- refusing to report a result" >&2 ; exit 1 ; }
rigFolder14="$rigData14/.git/team-data-commit"
(
	cd "$rigTmp" || exit 1
	MDAT_DATA_ROOT="$rigData14" MMDAPP="$rigTmp/ws14" MDLT_ORIGIN="$rigOrigin" MDAT_TEAM_DATA_COMMIT_IDLE_SECONDS=30 \
		bash -c '
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.OnDemandThread.include || exit 1
			AgentsToolsOnDemandThreadStart "$1" --intern-team-data-commit --run > "$2.a" 2>&1 &
			AgentsToolsOnDemandThreadStart "$1" --intern-team-data-commit --run > "$2.b" 2>&1 &
			wait
		' rigfourteen "$rigFolder14" "$rigTmp/start14"
) > /dev/null 2>&1 < /dev/null
rigWaited=0
while [ "$rigWaited" -lt 20 ] && [ "$( LC_ALL=C grep -c 'the thread runs as pid' "$rigFolder14/thread.log" 2> /dev/null )" != 1 ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
## A second process, where one was forked, reaches its own take within this: it waits up to 5 s for a claim to pass.
sleep 7
rigAssert "one of the two starts says started" "$( cat "$rigTmp/start14.a" "$rigTmp/start14.b" 2> /dev/null | LC_ALL=C grep -c '^started ' )" 1
rigAssert "and the other says alive" "$( cat "$rigTmp/start14.a" "$rigTmp/start14.b" 2> /dev/null | LC_ALL=C grep -c '^alive ' )" 1
rigAssert "one thread runs there" "$( LC_ALL=C grep -c 'the thread runs as pid' "$rigFolder14/thread.log" 2> /dev/null )" 1
rigAssert "and no second process was started only to be refused" "$( LC_ALL=C grep -c 'a second one is not started' "$rigFolder14/thread.log" 2> /dev/null )" 0
if [ -f "$rigFolder14/thread.lock" ] ; then
	rigProcNoteFrom "$rigFolder14/thread.lock"
	{ IFS=' ' read -r rigLockPid rigLockStart ; } < "$rigFolder14/thread.lock" || :
	rigProcSignal TERM "$rigLockPid"
	rigWaited=0
	while [ "$rigWaited" -lt 10 ] && [ -f "$rigFolder14/thread.lock" ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
fi

echo "-- a thread that cannot take the lock ends at once, and runs no pass --"
rigDir15="$rigTmp/t15" ; mkdir -p "$rigDir15"
## The lock names this rig's own shell, which lives, so a thread served over it is the second one; the lock goes at the end of the case.
rigMe15="$( . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.RunProcessesBegan.include || exit 1 ; printf '%s\n' "$$" | AgentsToolsRunProcessesBegan )"
printf '%s' "$rigMe15" > "$rigDir15/thread.lock"
export RIG_TICK_FILE="$rigTmp/ticks15"
rigBegan15="$SECONDS"
( cd "$rigTmp" || exit 1 ; . "$rigInc" || exit 1 ; . "$rigOwner" || exit 1 ; AgentsToolsOnDemandThreadServe "$rigDir15" 30 rigAnswerHandler rigTickCount no ) > "$rigDir15.log" 2>&1 < /dev/null
rigAssert "the thread ends with rc 1" "$?" 1
rigAssert "within 3s" "$( [ $(( SECONDS - rigBegan15 )) -le 3 ] && printf soon || printf late )" soon
rigAssert "it ran no pass" "$( [ -f "$RIG_TICK_FILE" ] && printf ticked || printf none )" none
{ IFS= read -r rigLock15 ; } 2> /dev/null < "$rigDir15/thread.lock" || :
rigAssert "and the lock still names the living holder" "$rigLock15" "$rigMe15"
rm -f "$rigDir15/thread.lock"

if [ "$rigFailCount" -ne 0 ] ; then
	printf '⛔ ON_DEMAND_THREAD CHECK FAILED: %s of %s assertion(s)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'ON_DEMAND_THREAD: OK (%d assertions, offline, rig threads only)\n' "$rigPassCount"
