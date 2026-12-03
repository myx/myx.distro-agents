#!/usr/bin/env bash
## Behavioural check on the communications reader and writer (F9.3 of the refactorings epic): one process of a workspace on a host
## that keeps the session chat files up to date with Slack, and Slack with them (--intern-session-comms,
## sh-lib/session/AgentsTools.SessionComms.include). Held, run and not read:
##   1. THE READER. A pass reads the thread of each session whose control thread lives, as the team bot, from the newest ts the
##      file holds (`oldest`), and brings what is new into the file: a message once, the ones from before the run's launch as
##      history; the next pass asks from the newest. A quiet pass writes nothing in the session's folder. A session with no
##      control thread, or no thread, is not read; a session named is read whatever.
##   2. THE WRITER, for a post that failed. The send operation leaves the message in the file and its post in the outbox of the
##      session: `retry` where Slack was not reached, `unknown` where it may have been (never posted again), `refused` where
##      Slack answered and said no (never posted again); the last two are said in the index. The writer posts a `retry` once
##      Slack answers, as the same sender under the same identity, stamps the block, and takes it out of the outbox; one that
##      Slack answers with a rate limit stays, nothing behind it overtakes it, and the Retry-After is waited out. No token is
##      kept in the outbox.
##   3. THE CONSOLE. A message the console leaves for a session (--inject) is taken by the writer: recorded as the console's,
##      posted to the session thread, stamped; one that cannot be sent is kept aside with the reason.
##   4. THE BUDGET AND THE CADENCE. Reads are counted over the last minute and stop at twenty; a session a wait is blocked on, or
##      that spoke in the last minute, is looked at every five seconds, a quiet one after 30, 60, ... 300.
##   5. THE PROCESS. One for the workspace on the host, started detached, holding a lock that names it; a second start is told it
##      lives; TERM ends it in order; a lock whose holder is gone is taken over; it ends by itself when no session has wanted it
##      for a while; it is never started where MDAT_COMMS_READER is `off`. It imports what a thread says while it runs.
##   5b. A PASS THAT READS NOTHING STARTS NOTHING: the due test of a session (a quiet one, asked whether it is active) and the budget
##      of a session at the budget's end run no subshell and start no program, and still answer as before.
##   6. THE WAIT STANDS DOWN while the reader is current, and says it is blocked: a wait touches the session's marker, and reads
##      the thread itself only when the reader's last look is older than its own TTL and ten seconds more.
##   7. THE FLOOR WAITS FOR A POST THAT IS NOT YET: a block of another member that has no ts yet is not passed by the pointer of a
##      reader, until it has one, or five minutes have gone, or it is given up (`refused`, `unknown`); the reader's own is no stop.
##   8. THE PLACES that start it, end it in a rig, and keep it out of the runner.
## Offline: a Slack-shaped fake curl is first on PATH, every workspace is a folder of the rig's own, no model CLI is started, and
## every process this check starts is ended by it, through the rig's process helper.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTest="$rigPackage/sh-test"
rigFixtures="$rigTest/check-fixtures"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the team tooling is not at the origin this workspace resolves: $rigTool"
. "$rigFixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package"
. "$rigFixtures/rig-temp.include.sh" || exit 1
. "$rigFixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's fixture that writes through the store's owner is missing from the package"
## And the control thread and comms reader a scene of this rig starts, by their logs and locks, ended before the rig goes.
. "$rigFixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends threads is missing from the package"
## And the comms reader and control thread a scene starts here, by their logs and locks, ended before the rig goes.
. "$rigFixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends threads is missing from the package"
rigTmp="$( rigTempDir AgentsSessionCommsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigStarted=""
trap 'rigProcSignalWithChildren KILL $rigStarted ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$rigTmp/bin" "$rigTmp/bin-fast" "$rigTmp/skills/keeper-rig" "$rigTmp/skills/keeper-addr" "$rigTmp/skills/keeper-exec" "$rigTmp/skills/keeper-old"
for rigMember in keeper-rig keeper-addr keeper-exec keeper-old ; do printf '%s\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.basic.md" ; done
cp "$rigFixtures/session-comms.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
printf '#!/bin/sh\nexit 0\n' > "$rigTmp/bin-fast/sleep"
chmod +x "$rigTmp/bin-fast/sleep"
[ "$( PATH="$rigTmp/bin:$PATH" command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on its PATH"
rigPath="$rigTmp/bin:$PATH"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}

rigNow="$( date +%s )"
rigDir="" rigSession="" rigSessDir="" rigThread="" rigRoot="" rigChat="" rigRc=0 rigStandPid=""
rigOwnMeta='"metadata":{"event_type":"rig","event_payload":{"sender":"keeper-old"}}'
## The root of a session thread is the team bot's post: a reply under it answers no person (A REPLY ANSWERS A PERSON, AgentsTools.InternOpCommsSlackSend.include).
rigBotMeta='"bot_id":"BRIGBOT01"'
rigStamp(){ ## epoch -- a touch -t stamp of it, BSD or GNU date
	date -r "$1" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$1" +%Y%m%d%H%M.%S
}
rigIso(){ ## seconds back from now -- the UTC time of a header
	date -u -r "$(( rigNow - $1 ))" +%Y-%m-%dT%H:%M:%SZ 2> /dev/null || date -u -d "@$(( rigNow - $1 ))" +%Y-%m-%dT%H:%M:%SZ
}
rigAt(){ ## seconds back from now, microseconds
	printf '%s.%06d' "$(( rigNow - $1 ))" "$2"
}
rigMsg(){ ## ts user text [thread ts] [fields]
	printf '{"ts":"%s","user":"%s","text":"%s"%s%s}' "$1" "$2" "$3" "${4:+,\"thread_ts\":\"$4\"}" "${5:+,$5}"
}
rigJoin(){ ## messages... -- comma-joined
	local joinOut="" joinOne
	for joinOne in "$@" ; do joinOut="$joinOut${joinOut:+,}$joinOne" ; done
	printf '%s' "$joinOut"
}
rigThreadData(){ ## its messages (root first) -- the thread of the scene
	printf '{"ok":true,"messages":[%s],"has_more":false}\n' "$( rigJoin "$@" )" > "$rigDir/replies.CRIGSES01.$rigRoot.json"
}
rigScene(){ ## scenario name -- a workspace with one session: its folder, thread, record, launch marker and the settings
	rigNow="$( date +%s )"
	rigDir="$rigTmp/$1"
	rigSession="rig-comm-$1"
	rm -rf "$rigDir"
	rigSessDir="$rigDir/ws/.local/agents/sessions/$rigSession"
	mkdir -p "$rigDir/ws/.local/.agents" "$rigDir/ws/.local/temp" "$rigSessDir" "$rigDir/ws/.local/agents/spawned/trk" "$rigDir/data"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=DRIGOWN01\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigDir/ws/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-RIG\n' > "$rigDir/ws/.local/.agents/keeper-rig.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-ADDR\n' > "$rigDir/ws/.local/.agents/keeper-addr.agent.env"
	rigRoot="$(( rigNow - 400 )).000001"
	rigThread="CRIGSES01:$rigRoot"
	printf '%s\n' "$rigThread" > "$rigSessDir/session.thread"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: rig\nworkspace: rigws\nowner: keeper-rig\nstatus: spawn-started\nstarted-at: 2026-10-19 09:00 +0300\n---\n\n# Spawn session: %s\n' "$rigSession" "$rigSession" "$rigSession" > "$rigDir/ws/.local/agents/spawned/trk/$rigSession.spawn.md"
	: > "$rigSessDir/launch"
	touch -t "$( rigStamp $(( rigNow - 300 )) )" "$rigSessDir/launch"
	: > "$rigDir/api.log"
	rigChat="$rigSessDir/session.chat"
	## The cache outbox of the session thread's channel (S21.13): a failed post's retry waits there.
	rigOutbox="$rigDir/ws/.local/cache/comms/slack/slack-CRIGSES01-$rigRoot/outbox.messages.txt"
	rigThreadData "$( rigMsg "$rigRoot" URIGBOT01 RIG-ROOT "$rigRoot" "$rigBotMeta" )"
}
rigLive(){ ## the control thread of the scene's session lives: a stand-in process, and the pid file that names it
	sleep 600 > /dev/null 2>&1 < /dev/null &
	rigStandPid=$!
	rigProcNote "$rigStandPid" ; rigStarted="$rigStarted $rigStandPid"
	disown "$rigStandPid" 2> /dev/null || :
	mkdir -p "$rigSessDir/control"
	rigProcBegan "$rigStandPid" > "$rigSessDir/control/pid"
}
## The operation, in the scene's workspace; its output and errors kept as <name>.out and <name>.err, the status in rigRc.
rigOpEnv=""
rigOp(){ ## output basename, then the arguments of --intern-session-comms
	local opName="$1"
	shift
	( cd "$rigDir/ws" && env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_COMMS_READER -u MDAT_COMMS_IDLE_SECONDS \
		"PATH=$rigPath" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigDir/ws" "MDAT_DATA_ROOT=$rigDir/data" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" $rigOpEnv \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 90 -- bash "$rigTool" --intern-session-comms "$@" ) > "$rigDir/$opName.out" 2> "$rigDir/$opName.err"
	rigRc=$?
}
## One push of every channel's cache outbox, as the comms reader makes it (AgentsToolsCommsCachePushAll).
rigPush(){ ## output basename
	( cd "$rigDir/ws" && env -u MDAT_DATA_ROOT -u MDAT_SESSION_THREAD -u MDAT_SPAWN_SESSION_ID -u CLAUDE_CODE_SESSION_ID \
		"PATH=$rigPath" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigDir/ws" "MDAT_DATA_ROOT=$rigDir/data" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" \
		bash -c ". \"$rigHere/session/AgentsTools.SessionComms.include\" || exit 9 ; . \"$rigHere/comms/AgentsTools.CommsCache.include\" || exit 9 ; AgentsToolsCommsCachePushAll \"\$( date +%s )\"" ) > "$rigDir/$1.out" 2> "$rigDir/$1.err"
	rigRc=$?
}
rigPass(){ ## output basename -- one pass over the scene's session
	rigOp "$1" --one --session-id "$rigSession" < /dev/null
}
## One send of keeper-rig into the session thread, with the body on its standard input. A sleep that returns at once is first on PATH.
rigSend(){ ## body, send options...
	local sendBody="$1"
	shift
	printf '%s' "$sendBody" | ( cd "$rigDir/ws" && env -u MDAT_DATA_ROOT -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_THREAD -u CLAUDE_CODE_SESSION_ID -u MDAT_TEAM_MEMBER -u MDAT_SPAWN_AGENT \
		"PATH=$rigTmp/bin-fast:$rigPath" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" "MDAT_SESSION_ID=$rigSession" \
		bash "$rigTool" --slack-send-message --team-member keeper-rig "$rigThread" "$@" --from-stdin ) > "$rigDir/send.out" 2> "$rigDir/send.err"
	rigRc=$?
}
rigBlocks(){ ## how many header lines the chat file holds
	[ -f "$rigChat" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk '/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { count++ ; } END { print count + 0 ; }' "$rigChat"
}
rigNth(){ ## the Nth header line of the chat file, without its time
	[ -f "$rigChat" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk -v want="$1" '/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { count++ ; if ( count == want ) { sub(/^[^ ]* /, "") ; print ; exit ; } ; }' "$rigChat"
}
rigBody(){ ## the first body line of block N
	[ -f "$rigChat" ] || { printf 'no-file' ; return 0 ; }
	LC_ALL=C awk -v want="$1" '/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { count++ ; next ; } count == want { print ; exit ; }' "$rigChat"
}
## The index of a session as a reader sees it: a stamp is a line of session.chat.stamps laid over the index (AgentsToolsSessionChatResolvedStream).
rigResolvedLib="$( LC_ALL=C grep -l '^AgentsToolsSessionChatResolvedStream()' "$rigHere"/*/*.include 2> /dev/null )"
[ -f "$rigResolvedLib" ] || rigRefuse "no include of the package defines AgentsToolsSessionChatResolvedStream"
rigResolved(){ ## session
	MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$1" || exit 9 ; AgentsToolsSessionChatResolvedStream "$2"' rig "$rigResolvedLib" "$1"
}
rigIndex(){ ## ts, where and origin of block N
	[ -f "$rigChat.index" ] || { printf 'no-index' ; return 0 ; }
	rigResolved "$rigSession" | LC_ALL=C awk -F'\t' -v want="$1" '$1 == want { print $2 " " $3 " " $4 ; found = 1 ; exit ; } END { if ( ! found ) { print "no-such-block" ; } ; }'
}
rigCalls(){ ## method -- how many calls of it the log holds
	LC_ALL=C awk -v want="$1" '$2 == want { count++ ; } END { print count + 0 ; }' "$rigDir/api.log"
}
rigLastCall(){ ## method, field number -- that field of the last call of it
	LC_ALL=C awk -v want="$1" -v field="$2" '$2 == want { last = $field ; } END { print last ; }' "$rigDir/api.log"
}
rigFloor(){ ## member -- the blocks of its floor from its pointer, then the number the pointer would move to
	MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" env -u MDAT_SESSION_THREAD -u MDAT_SPAWN_SESSION_ID bash -c ". '$rigHere/session/AgentsTools.SessionChat.include' ; AgentsToolsSessionChatFloor '$rigSession' '$1' > '$rigDir/floor.out' ; LC_ALL=C grep -c -E '^[0-9T:Z-]+ .* -> .*:\$' '$rigDir/floor.out' ; printf 'newest=%s\n' \"\${agentsSessionChatNewest:-}\""
}
rigFloorHolds(){ ## member, text -- whether the floor of the member holds the text
	MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" env -u MDAT_SESSION_THREAD -u MDAT_SPAWN_SESSION_ID bash -c ". '$rigHere/session/AgentsTools.SessionChat.include' ; AgentsToolsSessionChatFloor '$rigSession' '$1' | LC_ALL=C grep -c -F -e '$2'"
}
rigPointerSet(){ ## reader, value
	MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c ". '$rigHere/session/AgentsTools.SessionChat.include' ; AgentsToolsSessionChatPointerSet '$rigSession' '$1' '$2'"
}
rigFn(){ ## the body of a shell command run with the comms functions defined, in the scene's workspace
	MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" env -u MDAT_SESSION_THREAD -u MDAT_SPAWN_SESSION_ID bash -c ". '$rigHere/session/AgentsTools.SessionComms.include' || exit 9 ; $1"
}
## A chat file written by hand: block N is `<time back> <from> <to> <ts> <where> <origin>` and a body word.
rigChatBlock(){ ## number, seconds back, from, to, ts, where, origin, body word
	local blockLine=1
	[ ! -f "$rigChat" ] || blockLine=$(( $( LC_ALL=C wc -l < "$rigChat" | LC_ALL=C tr -d ' ' ) + 1 ))
	printf '%s %s -> %s:\n%s\n\n' "$( rigIso "$2" )" "$3" "$4" "$8" >> "$rigChat"
	printf '%s\t%s\t%s\t%s\t%s\t-\n' "$1" "$5" "$6" "$7" "$blockLine" >> "$rigChat.index"
}

echo "-- 1. the reader --"
rigScene read
rigLive
rigThreadData "$( rigMsg "$rigRoot" URIGBOT01 RIG-ROOT "$rigRoot" "$rigBotMeta" )" \
	"$( rigMsg "$(( rigNow - 100 )).000001" URIGHUM1 RIG-REPLY-ONE "$rigRoot" "$rigOwnMeta" )" \
	"$( rigMsg "$(( rigNow - 90 )).000001" URIGOWNER RIG-REPLY-TWO "$rigRoot" )"
rigOp pass-1 --one < /dev/null
rigAssert "a pass over the live sessions ends well"                    "$rigRc" 0
rigAssert "the thread was read once, as the team bot, from the start"  "$( rigCalls conversations.replies ):$( rigLastCall conversations.replies 6 ):$( rigLastCall conversations.replies 5 )" "1:rig-bot-token-TEAM:-"
rigAssert "three blocks: the root, and the two replies"                "$( rigBlocks )" 3
rigAssert "the one from before the launch is history, the others come as slack" "$( rigIndex 1 | LC_ALL=C awk '{ print $3 ; }' )/$( rigIndex 2 | LC_ALL=C awk '{ print $3 ; }' )/$( rigIndex 3 | LC_ALL=C awk '{ print $3 ; }' )" "history/slack/slack"
rigAssert "from is the sender the tooling recorded"                    "$( rigNth 2 )" "keeper-old -> all:"
rigAssert "and the body is its text"                                   "$( rigBody 2 )" "RIG-REPLY-ONE"
rigAssert "the floor of the executor is the two replies, not the root" "$( rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' )" "0 newest= "
rigPointerSet read:keeper-exec 0
rigAssert "from a pointer at the start"                                "$( rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' )" "2 newest=3 "
touch "$rigDir/marker" ; sleep 1.2
rigPass pass-2
rigAssert "the next pass asks from the newest ts the file holds"       "$( rigCalls conversations.replies ):$( rigLastCall conversations.replies 5 )" "2:$(( rigNow - 90 )).000001"
rigAssert "and adds nothing"                                           "$( rigBlocks )" 3
rigAssert "a pass that finds nothing writes nothing in the session's folder" "$( find "$rigSessDir" -type f -newer "$rigDir/marker" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" 0
rigThreadData "$( rigMsg "$rigRoot" URIGBOT01 RIG-ROOT "$rigRoot" "$rigBotMeta" )" "$( rigMsg "$(( rigNow - 100 )).000001" URIGHUM1 RIG-REPLY-ONE "$rigRoot" "$rigOwnMeta" )" \
	"$( rigMsg "$(( rigNow - 90 )).000001" URIGOWNER RIG-REPLY-TWO "$rigRoot" )" "$( rigMsg "$(( rigNow - 5 )).000001" URIGHUM1 RIG-REPLY-THREE "$rigRoot" )"
rigPass pass-3
rigAssert "a message that came in since is added, once"                "$( rigBlocks ):$( rigBody 4 )" "4:RIG-REPLY-THREE"
rigScene dead
rigPass dead-1
rigAssert "a session with no control thread is read when it is named"  "$( rigCalls conversations.replies )" 1
rigOp dead-2 --one < /dev/null
rigAssert "and is not read when the pass is over the live ones"        "$( rigCalls conversations.replies )" 1
rigScene nothread
rigLive
rm -f "$rigSessDir/session.thread"
rigOp nothread-1 --one < /dev/null
rigAssert "a live session with no thread is not read"                  "$( rigCalls conversations.replies )" 0

echo "-- 2. the writer, for a post that failed --"
rigScene retry
rigLive
printf 'curl:7\ncurl:7\ncurl:7\ncurl:7\ncurl:7\n' > "$rigDir/post-script"
rigSend "RIG-RETRY-BODY"
rigAssert "a send that Slack was not reached for fails as it did"      "$( [ "$rigRc" != 0 ] && printf failed )" failed
rigAssert "and is in the file, with no ts yet"                         "$( rigBlocks ):$( rigIndex 1 )" "1:- - own"
rigAssert "its post waits in the channel's cache outbox, as one record" "$( LC_ALL=C wc -l < "$rigOutbox" 2> /dev/null | LC_ALL=C tr -d ' ' )" 1
rigAssert "naming the session, the block, the sender, the identity it posts under and the method" "$( LC_ALL=C cut -f1-5 "$rigOutbox" 2> /dev/null | LC_ALL=C tr '\t' ' ' )" "$rigSession 1 keeper-rig user chat.postMessage"
rigAssert "with the payload Slack was to get"                          "$( LC_ALL=C grep -c -F -e RIG-RETRY-BODY -e 'thread_ts' "$rigOutbox" 2> /dev/null )" 1
rigAssert "and no token"                                               "$( LC_ALL=C grep -c -F -e rig-user-token -e rig-bot-token -e 'Bearer' "$rigOutbox" 2> /dev/null )" 0
rigAssert "the floor of another reader does not pass it by"            "$( rigPointerSet read:keeper-exec 0 ; rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' )" "0 newest=0 "
rigPass retry-1
rigAssert "a pass posts it: as the sender, under its token, the same payload" "$( rigCalls chat.postMessage ):$( rigLastCall chat.postMessage 6 ):$( cmp -s "$rigDir/post.6" "$rigDir/post.1" && printf same )" "6:rig-user-token-RIG:same"
rigAssert "the block has its ts and its conversation now"              "$( rigIndex 1 )" "1760000000.000106 CRIGSES01:$rigRoot own"
rigAssert "and the outbox is cut back to nothing"                      "$( [ -e "$rigOutbox" ] && printf left || printf empty )" "empty"
rigPass retry-2
rigAssert "the floor of another reader has it now, and the thread's root the pass read after it is no floor" "$( rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' )" "1 newest=2 "
rigScene unknown
rigLive
printf 'curl:28\n' > "$rigDir/post-script"
rigSend "RIG-UNKNOWN-BODY"
rigAssert "a curl that failed after the request may have gone out is unknown" "$( ls "$rigSessDir/chat.outbox" 2> /dev/null | LC_ALL=C tr '\n' ' ' ):$( rigIndex 1 )" "1.unknown :- unknown own"
rigPass unknown-1
rigAssert "and is never posted again"                                  "$( rigCalls chat.postMessage )" 1
rigScene refused
rigLive
printf 'error:is_archived\n' > "$rigDir/post-script"
rigSend "RIG-REFUSED-BODY"
rigAssert "a post Slack answers and refuses is refused"                "$( ls "$rigSessDir/chat.outbox" 2> /dev/null | LC_ALL=C tr '\n' ' ' ):$( rigIndex 1 )" "1.refused :- refused own"
rigPass refused-1
rigAssert "and is never posted again"                                  "$( rigCalls chat.postMessage )" 1
rigAssert "the floor of another reader reads past a post given up"     "$( rigPointerSet read:keeper-exec 0 ; rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' )" "0 newest=2 "
rigScene rate
rigLive
printf 'curl:7\ncurl:7\ncurl:7\ncurl:7\ncurl:7\n' > "$rigDir/post-script"
rigSend "RIG-FIRST-BODY"
printf 'curl:7\ncurl:7\ncurl:7\ncurl:7\ncurl:7\n' > "$rigDir/post-script"
rigSend "RIG-SECOND-BODY"
rigAssert "two posts wait, in the order they were sent"                "$( LC_ALL=C cut -f2 "$rigOutbox" | LC_ALL=C tr '\n' ' ' )" "1 2 "
printf 'rate:2\n' > "$rigDir/post-script"
rigPass rate-1
## The push already took the outbox aside as outbox.pushing.txt, the first record kept for the retry the rate limit asked for.
rigAssert "Slack says wait: the first is left for later, and the outbox keeps both" "$( rigCalls chat.postMessage ):$( LC_ALL=C wc -l < "${rigOutbox%/*}/outbox.pushing.txt" | LC_ALL=C tr -d ' ' ):$( LC_ALL=C awk '{ print $3 ; }' "${rigOutbox%/*}/.push.txt" 2> /dev/null )" "11:2:1"
rigPushNow="$( date +%s )"
rigAssert "the moment to try again is kept, two seconds on"             "$( LC_ALL=C awk -v now="$rigPushNow" '{ print ( $2 >= now + 1 && $2 <= now + 3 ? "ok" : "bad:" $2 ) ; }' "${rigOutbox%/*}/.push.txt" 2> /dev/null )" ok
rigPass rate-2
rigAssert "a push inside it posts nothing"                             "$( rigCalls chat.postMessage )" 11
printf '%s\n' "0 0 0" > "${rigOutbox%/*}/.push.txt"
rigPass rate-3
rigAssert "once it has passed, both go, the first first"               "$( rigCalls chat.postMessage ):$( [ -e "$rigOutbox" ] && printf left || printf empty ):$( LC_ALL=C grep -c RIG-FIRST-BODY "$rigDir/post.12" ):$( LC_ALL=C grep -c RIG-SECOND-BODY "$rigDir/post.13" )" "13:empty:1:1"

echo "-- 3. the console --"
rigScene inject
rigLive
printf 'RIG-CONSOLE-BODY' | { cd "$rigDir/ws" && env MDAT_COMMS_READER=off "PATH=$rigPath" "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" bash "$rigTool" --intern-session-comms --inject --session-id "$rigSession" --from keeper-rig --to keeper-addr ; } > "$rigDir/inject.out" 2> "$rigDir/inject.err"
rigAssert "a message is left for the session in its inbox"             "$( ls "$rigSessDir/chat.inbox" 2> /dev/null | LC_ALL=C grep -c '\.msg$' ):$( LC_ALL=C head -1 "$rigSessDir/chat.inbox"/*.msg 2> /dev/null )" "1:keeper-rig -> keeper-addr:"
rigPass inject-1
rigAssert "a pass takes it: recorded as the console's, from and to as left" "$( rigNth 1 ):$( rigBody 1 ):$( rigIndex 1 | LC_ALL=C awk '{ print $3 ; }' )" "keeper-rig -> keeper-addr::RIG-CONSOLE-BODY:console"
rigAssert "posted to the session thread, and stamped"                  "$( rigCalls chat.postMessage ):$( LC_ALL=C grep -c -F -e RIG-CONSOLE-BODY -e "\"thread_ts\":\"$rigRoot\"" "$rigDir/post.1" ):$( rigIndex 1 | LC_ALL=C awk '{ print $1 " " $2 ; }' )" "1:1:1760000000.000101 CRIGSES01:$rigRoot"
rigAssert "and the inbox is empty"                                     "$( ls "$rigSessDir/chat.inbox" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" 0
printf 'RIG-NOBODY-BODY' | { cd "$rigDir/ws" && env MDAT_COMMS_READER=off "PATH=$rigPath" "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" bash "$rigTool" --intern-session-comms --inject --session-id "$rigSession" --from nobody-here ; } > /dev/null 2> /dev/null
rigPass inject-2
rigAssert "one from nobody the team knows is kept aside, with the reason" "$( ls "$rigSessDir/chat.inbox" | LC_ALL=C tr '\n' ' ' | LC_ALL=C sed 's/[0-9TZ]*\.[A-Za-z0-9]*\.msg/N.msg/' ):$( LC_ALL=C head -1 "$rigSessDir/chat.inbox"/*.refused | LC_ALL=C cut -c1-2 ):$( rigCalls chat.postMessage )" "N.msg.refused :# :1"
rigAssert "and records nothing: the thread's root, which a pass reads, is the only block beside the console's" "$( rigBlocks )" 2
## A person at a console acts as user-<account> (F6.10, F11.6): no member and no skill folder, and sent all the same, as the team bot with the account as its sender.
printf 'RIG-PERSON-BODY' | { cd "$rigDir/ws" && env MDAT_COMMS_READER=off "PATH=$rigPath" "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" bash "$rigTool" --intern-session-comms --inject --session-id "$rigSession" --from user-rig-acct --to keeper-addr ; } > /dev/null 2> /dev/null
rigPass inject-3
rigAssert "one from the account at a console, user-<account>, is sent: recorded from that account to its addressee, posted to the thread, the account its sender, and the inbox empty" \
	"$( LC_ALL=C grep -c -x '[0-9T:Z-]* user-rig-acct -> keeper-addr:' "$rigSessDir/session.chat" ):$( rigCalls chat.postMessage ):$( LC_ALL=C grep -c -F '"sender":"user-rig-acct"' "$rigDir/post.2" ):$( ls "$rigSessDir/chat.inbox" | LC_ALL=C grep -c -v '\.refused$' )" "1:2:1:0"
rigOp inject-none --inject --session-id "no-such-session" --from keeper-rig < /dev/null
rigAssert "a session that has no folder is refused, with a line saying so" "$( [ "$rigRc" != 0 ] && printf failed ):$( LC_ALL=C grep -c 'no-such-session' "$rigDir/inject-none.err" )" "failed:1"
rigScene inject-start
printf 'RIG-AUTO-BODY' | rigOp inject-start-1 --inject --session-id "$rigSession" --from keeper-rig
rigWaited=0
while [ "$rigWaited" -lt 40 ] && [ "$( rigBlocks )" != "1" ] ; do sleep 0.5 ; rigWaited=$(( rigWaited + 1 )) ; done
rigDaemon4="$( cat "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null | LC_ALL=C awk '{ print $1 ; }' )"
[ -z "$rigDaemon4" ] || { rigProcNote "$rigDaemon4" ; rigStarted="$rigStarted $rigDaemon4" ; }
rigAssert "an inject starts the reader where none lives, which sends the message" "$( LC_ALL=C grep -c -E 'the reader: (started|alive) ' "$rigDir/inject-start-1.err" ):$( rigBlocks ):$( rigBody 1 )" "1:1:RIG-AUTO-BODY"
rigProcSignal TERM "${rigDaemon4:-0}"

echo "-- 4. the budget and the cadence --"
rigScene budget
mkdir -p "$rigDir/ws/.local/agents/comms"
for rigAtOne in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 ; do printf '%s\n' "$(( rigNow - rigAtOne ))" ; done > "$rigDir/ws/.local/agents/comms/calls"
rigPass budget-1
rigAssert "twenty reads in the last minute: no twenty-first"           "$( rigCalls conversations.replies )" 0
rigAssert "and the pass ends well"                                     "$rigRc" 0
sed -i.bak '1d' "$rigDir/ws/.local/agents/comms/calls" 2> /dev/null || { tail -n +2 "$rigDir/ws/.local/agents/comms/calls" > "$rigDir/calls.next" && mv -f "$rigDir/calls.next" "$rigDir/ws/.local/agents/comms/calls" ; }
rigPass budget-2
rigAssert "nineteen: one more"                                         "$( rigCalls conversations.replies ):$( LC_ALL=C wc -l < "$rigDir/ws/.local/agents/comms/calls" | LC_ALL=C tr -d ' ' )" "1:20"
for rigAtOne in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 ; do printf '%s\n' "$(( rigNow - 100 - rigAtOne ))" ; done > "$rigDir/ws/.local/agents/comms/calls"
rigPass budget-3
rigAssert "reads of more than a minute ago are not counted, and are dropped" "$( rigCalls conversations.replies ):$( LC_ALL=C wc -l < "$rigDir/ws/.local/agents/comms/calls" | LC_ALL=C tr -d ' ' )" "2:1"
rigScene cadence
rigNowNow="$( date +%s )"
rigDue(){ ## looked line (may be empty), then `wait` for a marker touched now, `chat` for a chat file written now, else a quiet session
	mkdir -p "$rigDir/ws/.local/agents/comms/looked"
	rm -f "$rigDir/ws/.local/agents/comms/looked/$rigSession" "$rigSessDir/session.chat.waiting" "$rigSessDir/session.chat"
	[ -z "$1" ] || printf '%s\n' "$1" > "$rigDir/ws/.local/agents/comms/looked/$rigSession"
	case "${2:-}" in wait) : > "$rigSessDir/session.chat.waiting" ;; chat) : > "$rigSessDir/session.chat" ;; esac
	rigFn "AgentsToolsSessionCommsDue '$rigSession' $( date +%s ) && printf due || printf wait"
}
rigAssert "a session never looked at is due"                           "$( rigDue "" )" due
rigAssert "a quiet one looked at 6 seconds ago, a gap of 30, is not"   "$( rigDue "$(( $( date +%s ) - 6 )) 30" )" wait
rigAssert "one looked at 31 seconds ago is"                            "$( rigDue "$(( $( date +%s ) - 31 )) 30" )" due
rigAssert "a wait is blocked on it: due after 3 seconds"               "$( rigDue "$(( $( date +%s ) - 6 )) 30" wait )" due
rigAssert "not before"                                                 "$( rigDue "$(( $( date +%s ) - 1 )) 30" wait )" wait
rigAssert "it spoke in the last minute: due after 3 seconds"           "$( rigDue "$(( $( date +%s ) - 6 )) 120" chat )" due
rigAssert "the last look is what the wait stands down for"             "$( printf '%s\n' "$(( rigNowNow - 7 )) 30" > "$rigDir/ws/.local/agents/comms/looked/$rigSession" ; MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c ". '$rigHere/session/AgentsTools.SessionChat.include' ; AgentsToolsSessionChatReaderLooked '$rigSession'" )" "$(( rigNowNow - 7 ))"
rigScene order
mkdir -p "$rigDir/ws/.local/agents/comms/looked"
printf '%s 30\n' "$(( $( date +%s ) - 5 ))" > "$rigDir/ws/.local/agents/comms/looked/rig-a"
printf '%s 30\n' "$(( $( date +%s ) - 100 ))" > "$rigDir/ws/.local/agents/comms/looked/rig-c"
rigAssert "a pass reaches the session looked at longest ago first, and one never read before all, so the budget goes round" "$( printf 'rig-a CT1:1.1\nrig-b CT2:2.2\nrig-c CT3:3.3\n' | rigFn 'AgentsToolsSessionCommsOrder' | LC_ALL=C awk '{ printf "%s=%s ", $1, $2 ; }' )" "rig-b=CT2:2.2 rig-c=CT3:3.3 rig-a=CT1:1.1 "
rigScene gaps
rigLive
rigGap(){ ## the gap kept for the scene's session
	LC_ALL=C awk '{ print $2 ; }' "$rigDir/ws/.local/agents/comms/looked/$rigSession" 2> /dev/null
}
rigPass gaps-0
rigAssert "a pass that brought something in: back to 3"                "$( rigGap )" 3
touch -t "$( rigStamp $(( rigNow - 3000 )) )" "$rigChat"
rigPass gaps-1
rigAssert "a quiet pass just after: still 3, the quiet only begun"     "$( rigGap )" 3
rigQuiet(){ ## seconds quiet -- the looked line with its quiet-since that long ago
	printf '%s 3 %s\n' "$(( $( date +%s ) - 4 ))" "$(( $( date +%s ) - $1 ))" > "$rigDir/ws/.local/agents/comms/looked/$rigSession"
}
rigQuiet 200
rigPass gaps-2
rigAssert "quiet 200 seconds: backed off linearly, to about 22"        "$( rigGapNow="$( rigGap )" ; [ "${rigGapNow:-0}" -ge 21 ] && [ "${rigGapNow:-0}" -le 24 ] && printf ok || printf '%s' "$rigGapNow" )" ok
rigQuiet 1000
rigPass gaps-n
rigAssert "quiet past ten minutes: 60, and no more"                    "$( rigGap )" 60
: > "$rigSessDir/session.chat.waiting"
rigPass gaps-3
rigAssert "a wait blocked on it brings it back to 3"                   "$( rigGap )" 3

echo "-- 5. the process --"
rigScene proc
rigLive
rigOpEnv="MDAT_COMMS_READER=off"
rigOp proc-off --start < /dev/null
rigOpEnv=""
rigAssert "never started where MDAT_COMMS_READER is off"                "$( LC_ALL=C head -1 "$rigDir/proc-off.out" ):$( [ -e "$rigDir/ws/.local/agents/comms/lock" ] && printf lock )" "off:"
rigThreadData "$( rigMsg "$rigRoot" URIGBOT01 RIG-ROOT "$rigRoot" "$rigBotMeta" )"
rigOp proc-start --start < /dev/null
rigDaemon="$( LC_ALL=C sed -n 's/^started \([0-9][0-9]*\)$/\1/p' "$rigDir/proc-start.out" | head -1 )"
rigAssert "a start says it started a process"                          "$( [ -n "$rigDaemon" ] && printf started )" started
[ -z "$rigDaemon" ] || { rigProcNote "$rigDaemon" ; rigStarted="$rigStarted $rigDaemon" ; }
rigWaited=0
while [ "$rigWaited" -lt 20 ] && [ ! -e "$rigDir/ws/.local/agents/comms/lock" ] ; do sleep 0.5 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "the lock names it: its pid, and when it began"              "$( cat "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null | LC_ALL=C awk '{ print $1 ; }' ):$( cat "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null | LC_ALL=C awk 'NF == 2 { print "two" ; }' )" "${rigDaemon:-none}:two"
rigAssert "it shows in the process list as its operation, a process of its own" "$( LC_ALL=C ps -ww -o args= -p "${rigDaemon:-0}" 2> /dev/null | LC_ALL=C grep -c -F -e '--intern-session-comms --run' )" 1
rigAssert "it is no run of any session, by the rule that tells a run"   "$( cd "$rigDir/ws" && MDLT_ORIGIN="$MDLT_ORIGIN" bash -c ". '$rigHere/team-data/AgentsTools.Registries.include' ; . '$rigHere/run/AgentsTools.RunProcesses.include' ; . '$rigHere/run/AgentsTools.RunState.include' ; . '$rigHere/run/AgentsTools.RunLeft.include' ; . '$rigHere/run/AgentsTools.RunRecords.include' ; ps -ww -o pid=,args= -p ${rigDaemon:-0} | AgentsToolsRunWords | wc -l | tr -d ' '" )" 0
rigOp proc-again --start < /dev/null
rigAssert "a second start is told it lives, and starts nothing"        "$( LC_ALL=C head -1 "$rigDir/proc-again.out" )" "alive ${rigDaemon:-none}"
rigWaited=0
## Polled for the block, not the file: the import makes the chat file empty before it writes the block into it (AgentsToolsSessionChatImportDirect).
while [ "$rigWaited" -lt 40 ] && [ "$( rigBlocks )" != "1" ] ; do sleep 0.5 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "it reads the thread by itself: the root is in the file, as history" "$( rigBlocks ):$( rigIndex 1 | LC_ALL=C awk '{ print $3 ; }' )" "1:history"
rigThreadData "$( rigMsg "$rigRoot" URIGBOT01 RIG-ROOT "$rigRoot" "$rigBotMeta" )" "$( rigMsg "$(( $( date +%s ) - 1 )).000001" URIGHUM1 RIG-WHILE-IT-RUNS "$rigRoot" )"
: > "$rigSessDir/session.chat.waiting"
rigWaited=0
while [ "$rigWaited" -lt 40 ] && [ "$( rigBlocks )" != "2" ] ; do sleep 0.5 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "and what the thread says while it runs"                     "$( rigBlocks ):$( rigBody 2 )" "2:RIG-WHILE-IT-RUNS"
rigAssert "its log says it started"                                    "$( LC_ALL=C grep -c 'the communications reader' "$rigDir/ws/.local/agents/comms/log" 2> /dev/null | LC_ALL=C awk '{ print ( $1 > 0 ) ? "yes" : "no" ; }' )" yes
rigProcSignal TERM "${rigDaemon:-0}"
rigWaited=0
while [ "$rigWaited" -lt 30 ] && [ -e "$rigDir/ws/.local/agents/comms/lock" ] ; do sleep 0.5 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "TERM ends it in order: its lock is given back"              "$( [ -e "$rigDir/ws/.local/agents/comms/lock" ] && printf held || printf given )" given
rigAssert "and the process is gone"                                    "$( rigProcStill "${rigDaemon:-0}" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" 0
ln -s "999999 Mon_Jan__1_00:00:00_2001" "$rigDir/ws/.local/agents/comms/lock"
rigOp proc-take --start < /dev/null
rigDaemon2="$( LC_ALL=C sed -n 's/^started \([0-9][0-9]*\)$/\1/p' "$rigDir/proc-take.out" | head -1 )"
[ -z "$rigDaemon2" ] || { rigProcNote "$rigDaemon2" ; rigStarted="$rigStarted $rigDaemon2" ; }
rigWaited=0
while [ "$rigWaited" -lt 20 ] && [ "$( cat "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null | LC_ALL=C awk '{ print $1 ; }' )" != "${rigDaemon2:-none}" ] ; do sleep 0.5 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "a lock whose holder is gone is taken over"                  "$( cat "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null | LC_ALL=C awk '{ print $1 ; }' )" "${rigDaemon2:-none}"
rigProcSignal TERM "${rigDaemon2:-0}"
## A reader that ends on a change of its code starts again at once, with the lock given up and taken by the new one (MDAT_COMMS_CODE_EXTRA names a file of the rig
## that stands for its code: one newer than the lock ends it, as the includes do).
rigScene recode
rigLive
rigThreadData "$( rigMsg "$rigRoot" URIGBOT01 RIG-ROOT "$rigRoot" "$rigBotMeta" )"
rigCodeFile="$rigDir/code.stand-in"
## THE CODE TEST RUNS EVERY PASS, so the reader meets its own changed code sooner.
## THIS ARM IS A GUARD, NOT THE FIX'S PROOF. Measured: it passes on a tree with the `restart` purpose removed as well as on the one with
## it, because the first call of a scene clears `.starting` and the reader asks after that. The proof of the restart fix is
## AgentsCommsSessionCommsRestartProbeCheck, which calls the start itself on a fresh marker and reads its answer.
rigOpEnv="MDAT_COMMS_CODE_EXTRA=$rigCodeFile MDAT_COMMS_CODE_TEST_SECONDS=0"
rigOp recode-start --start < /dev/null
rigOpEnv=""
rigDaemon3="$( LC_ALL=C sed -n 's/^started \([0-9][0-9]*\)$/\1/p' "$rigDir/recode-start.out" | head -1 )"
[ -z "$rigDaemon3" ] || { rigProcNote "$rigDaemon3" ; rigStarted="$rigStarted $rigDaemon3" ; }
rigWaited=0
while [ "$rigWaited" -lt 20 ] && [ "$( cat "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null | LC_ALL=C awk '{ print $1 ; }' )" != "${rigDaemon3:-none}" ] ; do sleep 0.5 ; rigWaited=$(( rigWaited + 1 )) ; done
sleep 1
: > "$rigCodeFile"
## THE RESTART IS POLLED FOR, NOT WAITED AT FOR A FIXED TIME. The reader tests its own code every 30 loops, and one loop in this scene costs
## about 10 s: the rig's sleep returns at once and its console waits still take a second. A measured run detected the change 308 s after it,
## and started the replacement one second later, so an 80 s bound could never be met here. The deadline is 400 s: that detection, and a margin.
rigDeadline=$(( $( date +%s ) + 400 ))
while [ "$( date +%s )" -lt "$rigDeadline" ] ; do
	rigNow3="$( cat "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null | LC_ALL=C awk '{ print $1 ; }' )"
	[ -z "$rigNow3" ] || [ "$rigNow3" = "${rigDaemon3:-none}" ] || break
	sleep 0.5
done
rigDaemon4="$( cat "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null | LC_ALL=C awk '{ print $1 ; }' )"
[ -z "$rigDaemon4" ] || { rigProcNote "$rigDaemon4" ; rigStarted="$rigStarted $rigDaemon4" ; }
rigAssert "a reader that ends on a change of its code is replaced at once: the lock names a new process" "$( { [ -n "$rigDaemon4" ] && [ "$rigDaemon4" != "${rigDaemon3:-none}" ] ; } && printf new || printf same )" new
rigAssert "the old process is gone, the new one lives" "$( rigProcStill "${rigDaemon3:-0}" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' ):$( rigProcStill "${rigDaemon4:-0}" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" "0:1"
rigAssert "its log says why the first ended" "$( LC_ALL=C grep -c 'ends: its code changed' "$rigDir/ws/.local/agents/comms/log" 2> /dev/null )" 1
rigProcSignal TERM "${rigDaemon4:-0}"
rigScene idle
rigOpEnv="MDAT_COMMS_IDLE_SECONDS=3"
rigOp idle-start --start < /dev/null
rigOpEnv=""
rigDaemon3="$( LC_ALL=C sed -n 's/^started \([0-9][0-9]*\)$/\1/p' "$rigDir/idle-start.out" | head -1 )"
[ -z "$rigDaemon3" ] || { rigProcNote "$rigDaemon3" ; rigStarted="$rigStarted $rigDaemon3" ; }
rigWaited=0
while [ "$rigWaited" -lt 40 ] && [ -n "$( rigProcStill "${rigDaemon3:-0}" )" ] ; do sleep 0.5 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "with no live session for the time set, it ends by itself, and gives its lock back" "$( rigProcStill "${rigDaemon3:-0}" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' ):$( [ -e "$rigDir/ws/.local/agents/comms/lock" ] && printf held || printf given )" "0:given"
rigAssert "and says why in its log"                                    "$( LC_ALL=C grep -c 'no live session' "$rigDir/ws/.local/agents/comms/log" 2> /dev/null )" 1
rigOp mode-none < /dev/null
rigAssert "no mode: a usage, and a failure"                            "$( [ "$rigRc" != 0 ] && printf failed ):$( LC_ALL=C grep -c -F -e '--run' "$rigDir/mode-none.err" | LC_ALL=C awk '{ print ( $1 > 0 ) ? "usage" : "none" ; }' )" "failed:usage"

echo "-- 5b. a pass that reads nothing starts nothing --"
## The instrument: a DEBUG trap that writes a line for each command run in a subshell, and shims first on PATH that write a line for each
## program they stand for, then run it. Its control below shows it counting both.
rigShims="$rigTmp/shims" ; mkdir -p "$rigShims"
for rigShim in awk cat wc tr mkdir mv sed date rm sort head tail grep ls stat find touch mktemp ; do
	rigShimReal="$( rigRealToolPath "$rigShim" )" || continue
	printf '#!/bin/sh\nprintf "X %s\\n" >> "$RIG_FORKS"\nexec "%s" "$@"\n' "$rigShim" "$rigShimReal" > "$rigShims/$rigShim" ; chmod +x "$rigShims/$rigShim"
done
rigCounted(){ ## body of shell code, run with the comms functions defined and the instrument on -- its answer, then the lines the instrument wrote
	local rigCountedSaid
	: > "$rigTmp/forks"
	rigCountedSaid="$( cd "$rigDir/ws" && env -i HOME="$rigTmp" PATH="$rigShims:/usr/bin:/bin" MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_FORKS="$rigTmp/forks" bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionComms.include" > /dev/null 2>&1 || exit 9
		type AgentsToolsSessionChatDir > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Paths.include" > /dev/null 2>&1 || exit 9
		agentsCommsBeat15="$MMDAPP/.local/agents/comms/beat/b15" ; agentsCommsBeat60="$MMDAPP/.local/agents/comms/beat/b60"
		set -T ; trap "[ \"\$BASH_SUBSHELL\" = 0 ] || printf \"S\n\" >> \"\$RIG_FORKS\"" DEBUG
		'"$1"'
		trap - DEBUG' 2> /dev/null )"
	printf '%s %s' "$rigCountedSaid" "$( LC_ALL=C grep -c . "$rigTmp/forks" )"
}
rigScene pass
mkdir -p "$rigDir/ws/.local/agents/comms/looked" "$rigDir/ws/.local/agents/comms/beat"
rigNow5="$( date +%s )"
: > "$rigDir/ws/.local/agents/comms/beat/b15" ; : > "$rigDir/ws/.local/agents/comms/beat/b60"
touch -t "$( rigStamp $(( rigNow5 - 30 )) )" "$rigDir/ws/.local/agents/comms/beat/b15" "$rigDir/ws/.local/agents/comms/beat/b60"
: > "$rigSessDir/session.chat.waiting"
rigAssert "control: the instrument counts a subshell and a program" "$( rigCounted 'x="$( echo hi )" ; date > /dev/null ; echo counted' )" "counted 2"
printf '%s 60\n' "$(( rigNow5 - 10 ))" > "$rigDir/ws/.local/agents/comms/looked/$rigSession"
rigAssert "a quiet session asked whether it is active: due, as a wait marks it, and no subshell, no program" \
	"$( rigCounted "AgentsToolsSessionCommsDue $rigSession $rigNow5 && echo due || echo quiet" )" "due 0"
rm -f "$rigSessDir/session.chat.waiting"
rigAssert "the same session with no wait: not due, and no subshell, no program" \
	"$( rigCounted "AgentsToolsSessionCommsDue $rigSession $rigNow5 && echo due || echo quiet" )" "quiet 0"
agentsRigFull=$(( rigNow5 + 600 )) ; : > "$rigDir/ws/.local/agents/comms/calls"
for rigI in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 ; do printf '%s\n' "$agentsRigFull" >> "$rigDir/ws/.local/agents/comms/calls" ; done
rigAssert "the budget at its end: refused, and no subshell, no program, and the file as it was" \
	"$( rigCounted "AgentsToolsSessionCommsBudgetTake $rigNow5 && echo taken || echo full" ) $( LC_ALL=C grep -c . "$rigDir/ws/.local/agents/comms/calls" )" "full 0 20"
: > "$rigDir/ws/.local/agents/comms/calls"
rigAssert "control: under the budget a read is taken and counted" \
	"$( rigCounted "AgentsToolsSessionCommsBudgetTake $rigNow5 && echo taken || echo full" | LC_ALL=C awk '{ print $1 ; }' ) $( cat "$rigDir/ws/.local/agents/comms/calls" )" "taken $rigNow5"
## No run started: the session's own record is closed through the store's writer, which moves the store's stamp; the listing keeps a stamp of a second gone.
printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: rig\nworkspace: rigws\nowner: keeper-rig\nstatus: spawn-succeeded\nstarted-at: 2026-10-19 09:00 +0300\n---\n\n# Spawn session: %s\n' "$rigSession" "$rigSession" "$rigSession" \
	| rigOwnerWs="$rigDir/ws" rigOwnerSpawnPut "$rigDir/ws/.local/agents/spawned/trk/$rigSession.spawn.md" || rigRefuse "the record of $rigSession could not be closed"
sleep 1.1
rigAssert "the activity pass with no run started: a pass after the one that listed starts nothing" \
	"$( rigCounted "AgentsToolsCommsActivityPass $rigNow5 ; : > \"\$RIG_FORKS\" ; AgentsToolsCommsActivityPass $(( rigNow5 + 20 )) ; echo listed-once" )" "listed-once 0"

echo "-- 6. the wait stands down --"
## One pass, --wait-timeout 0: its probe runs in line and ends with the call, so the log holds every read the wait made.
rigWaitOp(){ ## output basename -- a wait of keeper-exec on the session, one pass, with the reader's last look as the scene left it
	( cd "$rigDir/ws" && env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_WAIT_POLL_SECONDS -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_CONVERSATION_THREADS -u MDAT_TEAM_MEMBER -u MDAT_SPAWN_AGENT \
		"PATH=$rigPath" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigDir/ws" "MDAT_DATA_ROOT=$rigDir/data" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" "MDAT_SESSION_ID=$rigSession" \
		"MDAT_SPAWN_LAUNCH_MARKER=$rigSessDir/launch" MDAT_WAIT_POLL_SECONDS=1 MDAT_WAIT_SETTLE_SECONDS=1 MDAT_WAIT_REMIND=off \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 60 -- bash "$rigTool" --wait-for-input --team-member keeper-exec --wait-default --wait-session-id "$rigSession" --wait-timeout 0 --wait-source "file:$rigDir/none" ) > "$rigDir/$1.out" 2> "$rigDir/$1.err"
}
rigScene wait-fresh
mkdir -p "$rigDir/ws/.local/agents/comms/looked"
printf '%s 30\n' "$(( $(date +%s) - 1 ))" > "$rigDir/ws/.local/agents/comms/looked/$rigSession"
rigWaitOp wait-fresh
rigAssert "the reader looked a second ago: the wait reads no thread"    "$( rigCalls conversations.replies )" 0
rigAssert "and says it is blocked on the session, for the reader to see" "$( [ -f "$rigSessDir/session.chat.waiting" ] && printf marker )" marker
rigScene wait-late
mkdir -p "$rigDir/ws/.local/agents/comms/looked"
printf '%s 30\n' "$(( $(date +%s) - 100 ))" > "$rigDir/ws/.local/agents/comms/looked/$rigSession"
rigWaitOp wait-late
rigAssert "the reader looked 100 seconds ago: the wait reads the thread itself" "$( rigCalls conversations.replies )" 1
rigScene wait-none
rigWaitOp wait-none
rigAssert "the reader never looked: the wait reads the thread itself"   "$( rigCalls conversations.replies )" 1

echo "-- 7. the floor waits for a post that is not yet --"
rigScene floor
rigChatBlock 1 200 keeper-old all 1760000000.000101 "CRIGSES01:$rigRoot" slack ONE
rigChatBlock 2 100 keeper-old all - - own TWO
rigChatBlock 3 50 keeper-old all 1760000000.000103 "CRIGSES01:$rigRoot" slack THREE
rigPointerSet read:keeper-exec 0
rigAssert "a pending block of another member stops the floor before it"  "$( rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' )" "1 newest=1 "
MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c ". '$rigHere/session/AgentsTools.SessionChat.include' ; AgentsToolsSessionChatStamp '$rigSession' 2 1760000000.000102 'CRIGSES01:$rigRoot'"
rigPointerSet read:keeper-exec 1
rigAssert "once it has a ts, the floor goes on through it"              "$( rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' )" "2 newest=3 "
rigScene floor-old
rigChatBlock 1 200 keeper-old all 1760000000.000101 "CRIGSES01:$rigRoot" slack ONE
rigChatBlock 2 1000 keeper-old all - - own TWO
rigChatBlock 3 50 keeper-old all 1760000000.000103 "CRIGSES01:$rigRoot" slack THREE
rigPointerSet read:keeper-exec 0
rigAssert "one that has waited more than five minutes is read past"      "$( rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' ):$( rigFloorHolds keeper-exec TWO )" "2 newest=3 :0"
rigScene floor-own
rigChatBlock 1 200 keeper-old all 1760000000.000101 "CRIGSES01:$rigRoot" slack ONE
rigChatBlock 2 100 keeper-exec all - - own TWO
rigChatBlock 3 50 keeper-old all 1760000000.000103 "CRIGSES01:$rigRoot" slack THREE
rigPointerSet read:keeper-exec 0
rigAssert "a pending block of the reader's own is no stop"               "$( rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' )" "2 newest=3 "
rigScene floor-dead
rigChatBlock 1 200 keeper-old all 1760000000.000101 "CRIGSES01:$rigRoot" slack ONE
rigChatBlock 2 100 keeper-old all - refused own TWO
rigChatBlock 3 50 keeper-old all - unknown own THREE
rigPointerSet read:keeper-exec 0
rigAssert "a post given up is no stop, and is not delivered"             "$( rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' )" "1 newest=3 "

echo "-- 7b. the Slack copy is queued: the chat file first, Slack when the writer reaches it --"
## The comms reader lives (a lock that names a live stand-in), and the send is the SendMessage tool's: MDAT_SEND_ASYNC=true.
rigSendAsync(){ ## body, thread
	printf '%s' "$1" | ( cd "$rigDir/ws" && env -u MDAT_DATA_ROOT -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_THREAD -u CLAUDE_CODE_SESSION_ID -u MDAT_TEAM_MEMBER -u MDAT_SPAWN_AGENT \
		"PATH=$rigTmp/bin-fast:$rigPath" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" "MDAT_SESSION_ID=$rigSession" "MDAT_SEND_ASYNC=true" \
		bash "$rigTool" --slack-send-message --team-member keeper-rig "$2" --from-stdin ) > "$rigDir/send.out" 2> "$rigDir/send.err"
	rigRc=$?
}
rigCommsLock(){ mkdir -p "$rigDir/ws/.local/agents/comms" && ln -sf "$rigStandPid rig" "$rigDir/ws/.local/agents/comms/lock" ; }
rigScene queued
rigLive
rigCommsLock
printf 'curl:7\ncurl:7\ncurl:7\ncurl:7\ncurl:7\n' > "$rigDir/post-script"
rigSendAsync "Q-ONE" "$rigThread"
rigAssert "a send into the session's own thread returns queued, and no Slack call was made, though Slack would not answer" "$rigRc:$( LC_ALL=C grep -c '"queued":true' "$rigDir/send.out" ):$( rigCalls chat.postMessage )" "0:1:0"
rigAssert "its block has the thread from the start and no ts yet" "$( rigIndex 1 )" "- CRIGSES01:$rigRoot own"
rigSendAsync "Q-TWO" "$rigThread"
rigPointerSet read:keeper-exec 0
rigAssert "another member's floor has both at once, in the order sent, with Slack down" "$( rigFloor keeper-exec | LC_ALL=C tr '\n' ' ' ):$( rigFloorHolds keeper-exec Q-ONE )$( rigFloorHolds keeper-exec Q-TWO )" "2 newest=2 :11"
rigPush queued-out
rigAssert "an outage at the push keeps both in the outbox, and the floor still has both" "$( [ -s "$rigOutbox" ] || [ -s "${rigOutbox%/*}/outbox.pushing.txt" ] && printf kept || printf gone ):$( rigPointerSet read:keeper-two 0 ; rigFloor keeper-two | LC_ALL=C tr '\n' ' ' )" "kept:2 newest=2 "
printf '' > "$rigDir/post-script"
rm -f "${rigOutbox%/*}/.push.txt" 2> /dev/null || :
rigPush queued-ok
rigAssert "when Slack answers, the copy arrives in the order sent: block 1 has the earlier ts" "$( rigResolved "$rigSession" | LC_ALL=C awk -F'\t' '$1 == 1 { a = $2 ; } $1 == 2 { b = $2 ; } END { print ( a != "-" && b != "-" && a < b ) ? "in-order" : "a=" a " b=" b ; }' )" "in-order"
rigScene queued-x
rigLive
rigCommsLock
rigOtherThread="CRIGSES01:$(( rigNow - 300 )).000009"
rigOtherDir="$rigDir/ws/.local/agents/sessions/rig-other"
mkdir -p "$rigOtherDir"
printf '%s\n' "$rigOtherThread" > "$rigOtherDir/session.thread"
## A thread's session is found in the spawned-sessions registry (AgentsToolsSessionChatThreadSessions): its record through the store's writer, the registry by its own rebuild.
printf -- '---\nsession-id: rig-other\nspawn-id: rig-other\nhost: rig\nworkspace: rigws\nowner: keeper-addr\nstatus: spawn-started\nsession-thread: %s\nstarted-at: 2026-10-19 09:00 +0300\n---\n\n# Spawn session: rig-other\n' "$rigOtherThread" \
	| rigOwnerWs="$rigDir/ws" rigOwnerSpawnPut rig-other || rigRefuse "the record of rig-other could not be written"
rigRebuildLib="$( LC_ALL=C grep -l '^AgentsToolsRegistrySpawnedSessionsRebuild()' "$rigHere"/*/*.include 2> /dev/null )"
[ -f "$rigRebuildLib" ] || rigRefuse "no include of the package defines AgentsToolsRegistrySpawnedSessionsRebuild"
( cd "$rigDir/ws" && env MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" AGENTS_REGISTRY_HOUSEKEEPING=1 bash -c '. "$1" && AgentsToolsRegistrySpawnedSessionsRebuild' rig "$rigRebuildLib" ) \
	|| rigRefuse "the spawned-sessions registry of the rig could not be rebuilt"
printf '' > "$rigDir/post-script"
rigSendAsync "QX-ONE" "$rigOtherThread"
rigAssert "a send into another session's thread is queued too, no Slack call made" "$rigRc:$( LC_ALL=C grep -c '"queued":true' "$rigDir/send.out" ):$( rigCalls chat.postMessage )" "0:1:0"
rigAssert "the other session's file holds it at once, from the start in its own thread, no ts" "$( LC_ALL=C awk -F'\t' '$1 == 1 { print $2 " " $3 " " $4 ; }' "$rigOtherDir/session.chat.index" )" "- $rigOtherThread delivered"
rigAssert "the sender's block has the thread already, and the copies' rows are kept for the writer" "$( rigIndex 1 ):$( ls "$rigSessDir/chat.copies" 2> /dev/null | LC_ALL=C tr '\n' ' ' )" "- $rigOtherThread own:1 "
rigPush queued-x-ok
rigAssert "after the writer's post the copy has the ts too, and the rows are gone" "$( rigResolved rig-other | LC_ALL=C awk -F'\t' '$1 == 1 { print ( $2 != "-" ) ? "has-ts" : "no-ts" ; }' ):$( ls "$rigSessDir/chat.copies" 2> /dev/null | LC_ALL=C awk '/./ { copyCount++ ; } END { print copyCount + 0 ; }' )" "has-ts:0"

echo "-- 8. the places --"
rigProxy="$rigHere/spawn/AgentsTools.InternOpAgentSpawnProxy.include"
rigAssert "the spawner starts the reader once, beside the control thread" "$( LC_ALL=C grep -v '^[[:space:]]*#' "$rigProxy" | LC_ALL=C grep -c '"\$( AgentsToolsSessionCommsStart' )" 1
## The runner's run is its part, runner/AgentsRunExecute.sh, which AgentsRunTests.sh execs.
rigAssert "the runner keeps it out of the checks it runs"                "$( LC_ALL=C awk '/^[[:space:]]*export MDAT_COMMS_READER=off$/ { exportCount++ ; } END { print exportCount + 0 ; }' "$rigTest/runner/AgentsRunExecute.sh" )" 1
rigAssert "a rig's fixture that ends threads ends this one too"          "$( LC_ALL=C grep -c -F -e "'*/comms/log'" "$rigFixtures/rig-control-threads.include.sh" )" 1
## THE SERVICE THREADS START CHEAP: the arm stands in the dispatcher's first case, which a start reaches before the front table.
rigAssert "the arm is in the dispatcher, in its cheap start"             "$( LC_ALL=C awk '/^DistroAgentsTools\(\)\{/ { inFn = 1 ; next ; } inFn && /^[[:space:]]*esac$/ { exit ; } inFn && index( $0, "--intern-session-comms)" ) { armCount++ ; } END { print armCount + 0 ; }' "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION COMMS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_COMMS: OK (%d assertions, offline)\n' "$rigPassCount"
