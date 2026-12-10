#!/usr/bin/env bash
## Behavioural check on the comms reader's queue report and its restart rate.
## Held: a queued block Slack refuses is reported to its sender, on its stamp line and in one block of the sending session's chat file; two starts of the reader within one minute start one process; a pull of a direct conversation the user identity cannot reach resolves under the bot identity, and the source stays one folder.
## Each arm carries its control. Offline: a Slack-shaped fake curl first on PATH, every workspace a folder of this rig's own, and every process this check starts is ended by it.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigFixtures="$rigPackage/sh-test/check-fixtures"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
for rigCommsInclude in "$rigHere"/*/AgentsTools.SessionComms.include ; do break ; done
for rigCacheInclude in "$rigHere"/*/AgentsTools.CommsCache.include ; do break ; done
for rigChatInclude in "$rigHere"/*/AgentsTools.SessionChat.include ; do break ; done
for rigIngestInclude in "$rigHere"/*/AgentsTools.CommsIngestPass.include ; do break ; done
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the team tooling is not at the origin: $rigTool"
[ -f "$rigCommsInclude" ] || rigRefuse "the comms reader is not at the origin: $rigCommsInclude"
[ -f "$rigCacheInclude" ] || rigRefuse "the comms cache is not at the origin: $rigCacheInclude"
. "$rigFixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing"
. "$rigFixtures/rig-temp.include.sh" || exit 1
## And every thread a scene of this rig starts, by its log or its lock, ended before the rig goes.
. "$rigFixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends threads is missing"
rigTmp="$( rigTempDir AgentsSessionCommsQueueReportCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigStarted=""
trap 'rigProcSignalWithChildren KILL $rigStarted ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$rigTmp/bin" "$rigTmp/bin-fast" "$rigTmp/skills/keeper-rig"
printf 'keeper-rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.basic.md"
cp "$rigFixtures/session-comms.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing"
chmod +x "$rigTmp/bin/curl"
printf '#!/bin/sh\nexit 0\n' > "$rigTmp/bin-fast/sleep"
chmod +x "$rigTmp/bin-fast/sleep"
rigPath="$rigTmp/bin:$PATH"
[ "$( PATH="$rigPath" command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on its PATH, so this check would issue real requests"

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
rigStamp(){ ## epoch -- a touch -t stamp of it, BSD or GNU date
	date -r "$1" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$1" +%Y%m%d%H%M.%S
}
rigScene(){ ## scenario name -- a workspace with one live session: its folder, thread, record, launch marker and settings
	rigNow="$( date +%s )"
	rigDir="$rigTmp/$1"
	rigSession="rig-qr-$1"
	rm -rf "$rigDir"
	rigSessDir="$rigDir/ws/.local/agents/sessions/$rigSession"
	mkdir -p "$rigDir/ws/.local/.agents" "$rigDir/ws/.local/temp" "$rigDir/ws/.local/agents/comms" \
		"$rigDir/ws/.local/agents/spawned/trk" "$rigDir/data" "$rigSessDir/control"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=DRIGOWN01\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigDir/ws/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-RIG\n' > "$rigDir/ws/.local/.agents/keeper-rig.agent.env"
	## The root of a session's own thread is the tooling's own post: a person's root would make the send a reply that the contact gate refuses.
	rigRoot="$(( rigNow - 400 )).000001"
	rigThread="CRIGSES01:$rigRoot"
	printf '%s\n' "$rigThread" > "$rigSessDir/session.thread"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: rig\nworkspace: rigws\nowner: keeper-rig\nstatus: spawn-started\nstarted-at: 2026-11-05 09:00 +0200\n---\n\n# Spawn session: %s\n' "$rigSession" "$rigSession" "$rigSession" > "$rigDir/ws/.local/agents/spawned/trk/$rigSession.spawn.md"
	: > "$rigSessDir/launch"
	touch -t "$( rigStamp $(( rigNow - 300 )) )" "$rigSessDir/launch"
	printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","bot_id":"BRIGTEAM01","text":"RIG-ROOT","thread_ts":"%s"}],"has_more":false}\n' "$rigRoot" "$rigRoot" > "$rigDir/replies.CRIGSES01.$rigRoot.json"
	: > "$rigDir/api.log"
	: > "$rigDir/posts"
	rigChat="$rigSessDir/session.chat"
	## The control thread of the scene's session lives: a stand-in process, named in the pid file the reader watches.
	sleep 600 > /dev/null 2>&1 < /dev/null &
	rigStandPid=$!
	rigProcNote "$rigStandPid" ; rigStarted="$rigStarted $rigStandPid"
	disown "$rigStandPid" 2> /dev/null || :
	rigProcBegan "$rigStandPid" > "$rigSessDir/control/pid"
}
## What the chat file says to one member about one block: `<blocks addressed to it> <of those that name the block and say it was not posted>`.
rigReportedTo(){ ## member, block number
	[ -f "$rigChat" ] || { printf '0 0' ; return 0 ; }
	LC_ALL=C awk -v wantMember="$1" -v wantBlock="$2" '
		function blockFailed(bodyText) {
			return ( bodyText ~ /refused/ || bodyText ~ /not posted/ || bodyText ~ /could not be posted/ || bodyText ~ /did not post/ || bodyText ~ /failed/ ) ? 1 : 0
		}
		/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ {
			if ( heldBlock && blockFailed(bodyLines) && ( bodyLines ~ ("(^|[^0-9])" wantBlock "([^0-9]|$)") ) ) { saidCount++ ; }
			headLine = $0 ; sub(/^[^ ]* /, "", headLine) ; sub(/:$/, "", headLine)
			toList = headLine ; sub(/^.* -> /, "", toList)
			heldBlock = ( index("," toList ",", "," wantMember ",") > 0 ) ? 1 : 0
			bodyLines = ""
			if ( heldBlock ) { seenCount++ ; }
			next
		}
		heldBlock { bodyLines = bodyLines "\n" $0 ; }
		END {
			if ( heldBlock && blockFailed(bodyLines) && ( bodyLines ~ ("(^|[^0-9])" wantBlock "([^0-9]|$)") ) ) { saidCount++ ; }
			printf "%d %d", seenCount + 0, saidCount + 0
		}' "$rigChat"
}

echo "-- a queued block Slack refuses is reported to its sender --"
rigScene queue
## The reader of the scene is live, as a symlink lock naming the stand-in states: the SendMessage tool queues the post.
ln -sf "$rigStandPid rig" "$rigDir/ws/.local/agents/comms/lock"
printf 'error:is_archived\n' > "$rigDir/post-script"
## One send of keeper-rig into the session thread, queued for the reader as the SendMessage tool queues it.
printf '%s' RIG-QUEUED-ONE | ( cd "$rigDir/ws" && env -u MDAT_DATA_ROOT -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_THREAD -u CLAUDE_CODE_SESSION_ID -u MDAT_TEAM_MEMBER -u MDAT_SPAWN_AGENT \
	"PATH=$rigTmp/bin-fast:$rigPath" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" \
	"MDAT_SESSION_ID=$rigSession" "MDAT_SEND_ASYNC=true" bash "$rigTool" --slack-send-message --team-member keeper-rig "$rigThread" --from-stdin ) > "$rigDir/send.out" 2> "$rigDir/send.err"
rigRc=$?
rigAssert "a send into the session's own thread, the reader live, is queued: recorded now, no Slack call" \
	"$rigRc:$( LC_ALL=C grep -c '"queued":true' "$rigDir/send.out" ):$( LC_ALL=C awk '$2 == "chat.postMessage" { callCount++ ; } END { print callCount + 0 ; }' "$rigDir/api.log" )" "0:1:0"
rigAssert "its block is in the chat file" "$( LC_ALL=C awk '/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { blockCount++ ; } END { print blockCount + 0 ; }' "$rigChat" 2> /dev/null )" 1
rigAssert "control: no block is addressed to the sender yet, and none says a post failed" "$( rigReportedTo keeper-rig 1 )" "0 0"
## One push of every channel's cache outbox, as the reader makes it.
( cd "$rigDir/ws" && env -u MDAT_DATA_ROOT -u MDAT_SESSION_THREAD -u MDAT_SPAWN_SESSION_ID -u CLAUDE_CODE_SESSION_ID \
	"PATH=$rigPath" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" \
	bash -c ". \"$rigCommsInclude\" || exit 9 ; . \"$rigCacheInclude\" || exit 9 ; AgentsToolsCommsCachePushAll \"\$( date +%s )\"" ) > "$rigDir/queue.out" 2> "$rigDir/queue.err"
rigRc=$?
rigAssert "the push reaches Slack for it" "$( LC_ALL=C awk '$2 == "chat.postMessage" { callCount++ ; } END { print callCount + 0 ; }' "$rigDir/api.log" )" 1
rigAssert "control: the refusal path ran -- the block's stamp line, the mark its index line resolves to, is refused" \
	"$( LC_ALL=C awk -F'\t' '$1 == 1 { lastMark = $3 ; } END { print ( lastMark == "" ? "no-line" : lastMark ) ; }' "$rigChat.stamps" 2> /dev/null ):$( MMDAPP="$rigDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c ". \"$rigChatInclude\" || exit 9 ; AgentsToolsSessionChatResolve \"$rigChat.index\" \"$rigChat.stamps\"" 2> /dev/null | LC_ALL=C awk -F'\t' '$1 == 1 { print $3 ; }' )" "refused:refused"
rigAssert "and one block reaches the sender's chat file, addressed to the sender, naming the block, saying it was not posted" \
	"$( rigReportedTo keeper-rig 1 )" "1 1"

echo "-- two starts of the reader within one minute start one process --"
rigScene starts
rigStart(){ ## output basename -- one start of the reader in the scene's workspace, the reader mode left to the operation
	( cd "$rigDir/ws" && env -u MDAT_DATA_ROOT -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_SPAWN_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u MDAT_COMMS_READER \
		"PATH=$rigPath" "RIG_SCENARIO=$rigDir" "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" \
		bash "$rigTool" --intern-session-comms --start ) > "$rigDir/$1.out" 2> "$rigDir/$1.err"
	rigRc=$?
}
## A lock whose note names a process that is gone: what every live start line of the log reports meeting.
printf '999999 Mon_Jan__1_00:00:00_2001\n' > "$rigDir/ws/.local/agents/comms/lock"
rigStart first
rigDaemon="$( LC_ALL=C sed -n 's/^started \([0-9][0-9]*\)$/\1/p' "$rigDir/first.out" | LC_ALL=C head -1 )"
[ -z "$rigDaemon" ] || { rigProcNote "$rigDaemon" ; rigStarted="$rigStarted $rigDaemon" ; }
rigWaited=0
while [ "$rigWaited" -lt 40 ] && [ "$( LC_ALL=C awk '{ print $1 ; }' < "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null )" != "${rigDaemon:-none}" ] ; do sleep 0.5 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "control: the first start does make one process, which takes the lock and is named by it" \
	"$( LC_ALL=C grep -c 'a start of the communications reader is made' "$rigDir/ws/.local/agents/comms/log" 2> /dev/null ):$( [ -n "$rigDaemon" ] && [ "$( LC_ALL=C awk '{ print $1 ; }' < "$rigDir/ws/.local/agents/comms/lock" 2> /dev/null )" = "$rigDaemon" ] && printf named || printf unnamed ):$( rigProcStill "${rigDaemon:-0}" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" "1:named:1"
## A pause, well inside the minute this arm is about.
sleep 8
rigScndFrom="$( date +%s )"
printf '999999 Mon_Jan__1_00:00:00_2001\n' > "$rigDir/ws/.local/agents/comms/lock"
rigStart second
rigAssert "the two starts are inside one minute of each other" \
	"$( [ $(( $( date +%s ) - rigScndFrom )) -ge 60 ] || printf within )" "within"
rigAssert "the second start, inside that minute, starts no second process" "$( LC_ALL=C grep -c 'a start of the communications reader is made' "$rigDir/ws/.local/agents/comms/log" 2> /dev/null )" "1"
rigAssert "and its answer is no started process" \
	"$( LC_ALL=C head -1 "$rigDir/second.out" | LC_ALL=C grep -c '^started ' )" "0"
rigAssert "and it ended well" "$rigRc" 0

echo "-- a pull of a direct conversation the user identity cannot reach resolves, and is not tried again --"
rigScene dm
## A fake curl logging `<method> <identity> <channel>`, so the identity of a call is read from the call: the direct conversation answers the bot and refuses the user.
mkdir -p "$rigDir/bin"
cat > "$rigDir/bin/curl" <<- 'FAKE'
	#!/usr/bin/env bash
	set -u
	dmHeader="$( cat )"
	dmMethod="" dmChannel="" dmPrev="" dmBody=""
	for dmArg in "$@" ; do
		case "$dmArg" in
			https://slack.com/api/*) dmMethod="${dmArg#https://slack.com/api/}" ; dmMethod="${dmMethod%%\?*}" ;;
			channel@*) dmChannel="$( cat "${dmArg#channel@}" 2> /dev/null )" ;;
			channel=*) dmChannel="${dmArg#channel=}" ;;
		esac
		[ "$dmPrev" != "--data-binary" ] || dmBody="${dmArg#@}"
		dmPrev="$dmArg"
	done
	[ -n "${RIG_DM_SCENARIO:-}" ] || { printf '{"ok":false,"error":"rig_no_scenario"}\n' ; exit 0 ; }
	dmToken="${dmHeader#Authorization: Bearer }"
	dmWho=user ; case "$dmToken" in rig-bot-*) dmWho=bot ;; esac
	printf '%s %s %s\n' "$dmMethod" "$dmWho" "${dmChannel:--}" >> "$RIG_DM_SCENARIO/dm-calls"
	case "$dmMethod" in
		auth.test) printf '{"ok":true,"url":"https://rig.invalid/","user_id":"URIGUSER01"}\n' ;;
		conversations.info) printf '{"ok":true,"channel":{"id":"%s","is_im":true,"is_mpim":false}}\n' "${dmChannel:-DRIGDM0001}" ;;
		conversations.history|conversations.replies)
			case "$dmWho" in
				bot) printf '{"ok":true,"has_more":false,"messages":[{"type":"message","user":"URIGOWNER","text":"RIG-DM-ONE","ts":"1795400000.000100"}]}\n' ;;
				*) printf '{"ok":false,"error":"channel_not_found"}\n' ;;
			esac
		;;
		*) printf '{"ok":false,"error":"rig_unhandled"}\n' ;;
	esac
FAKE
chmod +x "$rigDir/bin/curl"
[ "$( PATH="$rigDir/bin:$PATH" command -v curl )" = "$rigDir/bin/curl" ] || rigRefuse "the direct-conversation arm's fake curl is not first on its PATH, so it would issue real requests"
rigDm="D0RIGDM0001"
rigDmEntry="slack-URIGUSER01-$rigDm"
rigDmDir="$rigDir/ws/.local/cache/comms/slack/$rigDmEntry"
mkdir -p "$rigDmDir" "$rigDir/ws/.local/cache/comms/.interest"
: > "$rigDir/dm-calls"
## The channel's cached recipe: how it is pulled, its target, its member, and `false` (the user identity); its ingest ran since the cache last moved.
printf '%s %s %s\n## target=%s channel=%s\nslack-conversation %s keeper-rig false 1795300000.000001\n' \
	"$(( rigNow - 3600 ))" 1795300000.000001 1795300000.000001 "$rigDm" "$rigDm" "$rigDm" > "$rigDmDir/.state.txt"
: > "$rigDmDir/.ingest.txt"
## Read lately by a reader that wants it now: the mark, and the want that makes the pull due whatever its own schedule says.
printf '%s 15\n' "$(( rigNow - 60 ))" > "$rigDir/ws/.local/cache/comms/.interest/$rigDmEntry"
: > "$rigDmDir/.want"
rigPull(){ ## output basename -- one pull of the watched channels
	( cd "$rigDir/ws" && env -u MDAT_DATA_ROOT -u MDAT_COMMS_CACHE_ONLY -u MDAT_COMMS_CACHE_PULLER -u MDAT_COMMS_CACHE_WAIT_SECONDS -u MDAT_SLACK_THREAD_CACHE_SECONDS \
		"PATH=$rigDir/bin:$PATH" "RIG_DM_SCENARIO=$rigDir" "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SKILLSET_ROOT=$rigTmp/skills" \
		bash -c ". \"$rigCacheInclude\" || exit 9 ; AgentsToolsCommsCachePullWatched \"\$( date +%s )\" 0" ) > "$rigDir/$1.out" 2> "$rigDir/$1.err"
	rigRc=$?
}
rigPull dm-1
rigAssert "control: the pull reaches the conversation at all -- it ends well, and calls it as $( LC_ALL=C awk '{ printf "%s=%s ", $1, $2 ; }' "$rigDir/dm-calls" 2> /dev/null )" \
	"$( [ "$rigRc" = 0 ] && printf ok || printf 'rc=%s' "$rigRc" ):$( LC_ALL=C awk '$1 == "conversations.history" { hitCount++ ; } END { print ( hitCount > 0 ) ? "reached" : "unreached" ; }' "$rigDir/dm-calls" 2> /dev/null )" "ok:reached"
rigAssert "the direct conversation's message is served from the cache after the pull" "$( LC_ALL=C grep -c -F -e RIG-DM-ONE "$rigDmDir"/*/messages.txt 2> /dev/null | LC_ALL=C awk -F: '{ hitCount += $NF ; } END { print hitCount + 0 ; }' )" "1"
rigAssert "the user's read was refused and the bot's answered it: $( LC_ALL=C awk '{ printf "%s=%s ", $1, $2 ; }' "$rigDir/dm-calls" 2> /dev/null )" \
	"$( LC_ALL=C awk '$1 == "conversations.history" && $2 == "user" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigDir/dm-calls" 2> /dev/null ):$( LC_ALL=C awk '$1 == "conversations.history" && $2 == "bot" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigDir/dm-calls" 2> /dev/null )" "1:1"
rigAssert "the recipe keeps its one folder, false: $( LC_ALL=C tail -n 1 "$rigDmDir/.state.txt" 2> /dev/null )" \
	"$( printf '%s\n' "$( LC_ALL=C tail -n 1 "$rigDmDir/.state.txt" 2> /dev/null )" | LC_ALL=C awk '{ print $4 ; }' )" "false"
## And the source stays the pass's: the list its next pass builds over this same store holds the folder.
( cd "$rigDir/ws" && env "MMDAPP=$rigDir/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" bash -c ". \"$rigIngestInclude\" || exit 9 ; AgentsCommsIngestPassSources \"$rigDir/ingest.list\" \"$rigDir/ws/.local/cache/comms/slack\"" ) > /dev/null 2>&1
rigAssert "and the ingest pass still lists that direct conversation" "$( LC_ALL=C grep -c -F "$rigDmEntry" "$rigDir/ingest.list" 2> /dev/null )" 1
rigAssert "and no second folder of that conversation was made" \
	"$( find "$rigDir/ws/.local/cache/comms/slack" -mindepth 1 -maxdepth 1 -name "*$rigDm" | LC_ALL=C grep -c . )" 1
: > "$rigDir/dm-calls"
## The channel aged past the reader's TTL, so the identity a later pull chooses can be measured.
printf '%s %s %s\n' "$(( rigNow - 3600 ))" 1795300000.000001 1795300000.000001 > "$rigDir/state.head"
{ cat "$rigDir/state.head" ; LC_ALL=C tail -n +2 "$rigDmDir/.state.txt" ; } > "$rigDir/state.next" && mv -f "$rigDir/state.next" "$rigDmDir/.state.txt"
## The sweep is kept out of the measurement: refreshing the ingest marker makes its read not due, so only the pull's own call is counted.
: > "$rigDmDir/.ingest.txt"
: > "$rigDmDir/.want"
rigPull dm-2
rigAssert "control: the second pull reaches the conversation too, and calls it as $( LC_ALL=C awk '{ printf "%s=%s ", $1, $2 ; }' "$rigDir/dm-calls" 2> /dev/null )" \
	"$( LC_ALL=C awk '$1 == "conversations.history" { hitCount++ ; } END { print ( hitCount > 0 ) ? "reached" : "unreached" ; }' "$rigDir/dm-calls" 2> /dev/null )" "reached"
rigAssert "and still answers it under the bot: $( LC_ALL=C awk '{ printf "%s=%s ", $1, $2 ; }' "$rigDir/dm-calls" 2> /dev/null )" "$( LC_ALL=C awk '$1 == "conversations.history" && $2 == "bot" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigDir/dm-calls" 2> /dev/null )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ COMMS QUEUE REPORT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'COMMS_QUEUE_REPORT: OK (%d assertions, offline)\n' "$rigPassCount"
