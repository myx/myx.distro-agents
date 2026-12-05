#!/usr/bin/env bash
## Behavioural check on the review prompt: what a handback posts when its item's `review-by`
## names a person, and how his answer is read as the review verdict
## (AgentsTools.ReviewFlow.include, AgentsEscalationVerdict.awk, the escalation read,
## sh-lib/templates/review-prompt.post.format.md). Covers: the post, filled from its own
## template and sent as the team bot; its record, its click answers and its place in the Wait
## of the session that handed back; no prompt for a reviewer that is a session, a routine or
## a member; each verdict by click and by reply, applied through the review flow and signed
## human-owner; a return clicked with no text, taken once the text is written; a comment
## coming back as RETURNED with the review left open, and the answer after it taken; two
## verdicts clicked naming none; the prompt of a review settled another way closed and
## marked; an answer under the prompt of a review no longer open; and the whole of it through
## the served SubagentHandback and Wait of the member.
## Offline: a Slack-shaped fake curl is first on PATH, and a ps beside it lists the rig's own
## runs only, the stand-in children under their own pids; a fake DistroAgentsConsole.sh stands
## in for the CLI; every scenario has its own board, sandboxes and workspace under this
## check's temp tree, guarded on every call. Never the live team data or .local/agents.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigItems="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh"
rigLib="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigHarness="$rigLib/harness/AgentsUniversalHarness.sh"
## The name of the address field, read where it is held, so a rename is one line there.
rigReportsTo="$( LC_ALL=C sed -n 's/^agentsRunRouteField="\(.*\)"$/\1/p' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSandbox.include" )"
rigFixture="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/review-prompt.curl.stub.sh"
rigTemplate="$rigLib/templates/review-prompt.post.format.md"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
[ -f "$rigHarness" ] || rigRefuse "harness not found: $rigHarness"
[ -f "$rigFixture" ] || rigRefuse "the fake curl fixture is missing: $rigFixture"
## A process this rig starts and signals later is noted with when it began, and is signalled only while its pid is still that process.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1

## A return of a review starts an ended run again, with the session's control thread, which outlives this check: the rig ends it.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
rigTmp="$( rigTempDir AgentsReviewPromptCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigLivePids=""
trap 'rigProcSignalWithChildren TERM $rigLivePids ; chmod -R u+w "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigFixture" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "could not install the fake curl"
## THE RIG'S OWN PROCESS LIST. A spawn is found running by a process list read from the host
## (ps -A). A rig that read the real one would take whatever command line of this host holds
## one of its ids for a run of its own, and another copy of this check for its own. So the ps
## first on PATH answers the whole-host listing from the rig's own list, beside it, one
## `<pid> <command line>` line a process, and hands every other call to the real ps. Each line
## is a stand-in process of this rig under its own pid, and is listed only while that process
## lives: one that is stopped is gone from the list, as it would be from the host's.
rigRealTool ps "$rigTmp/bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
cat > "$rigTmp/bin/ps" <<'RIGPS'
#!/bin/sh
case " $* " in
	*" -A "*)
		while read -r rigPsPid rigPsLine ; do
			kill -0 "$rigPsPid" 2> /dev/null || continue
			case "$*" in
				*pid=*) printf '%s %s\n' "$rigPsPid" "$rigPsLine" ;;
				*) printf '%s\n' "$rigPsLine" ;;
			esac
		done < "${0%/*}/../ps.list"
		exit 0
	;;
esac
exec "${0%/*}/ps.real" "$@"
RIGPS
chmod +x "$rigTmp/bin/ps"
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"
## The account at the console this check runs as, and the name an answer from it stands as
## (F6.10): `user-<account>` in the small letters, digits and hyphens a member name takes.
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
rigConsole="user-$( printf '%s' "$rigAcct" | LC_ALL=C tr 'A-Z' 'a-z' | LC_ALL=C tr -c 'a-z0-9\n' '-' | LC_ALL=C sed -e 's/--*/-/g' -e 's/^-//' -e 's/-$//' )"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHas(){ ## file, text -> yes | no
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	case "$( cat "$1" )" in *"$2"*) printf 'yes' ;; *) printf 'no' ;; esac
}

## One scenario: its own workspace, board and Slack. The member that hands back is
## keeper-myx, with a Slack account of its own, so a post of the team bot can be told from one
## of the member.
rigName="" ; rigDir="" ; rigWs="" ; rigData="" ; rigSpawn="" ; rigItem=""
rigStart(){ ## scenario name
	local startMember
	rigName="$1" ; rigDir="$rigTmp/$1" ; rigWs="$rigDir/ws" ; rigData="$rigDir/data"
	rigSpawn="rig-child-$1" ; rigItem="dispatch-20261012T0100Z-$1"
	rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigDir" rigOwnerSkills="$rigDir/data/skills"
	rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-KEEPER\n' > "$rigWs/.local/.agents/keeper-myx.agent.env"
	for startMember in magic-coordinator keeper-myx magic-tester human-owner ; do
		mkdir -p "$rigWs/.local/agents/members/$startMember"
		printf -- '---\nname: %s\ndescription: rig member\n---\n' "$startMember" > "$rigWs/.local/agents/members/$startMember/SKILL.md"
		printf 'rig\n' > "$rigWs/.local/agents/members/$startMember/$startMember.basic.md"
	done
	printf '#!/bin/sh\n## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)\ncat >> "$RIG_TMP/console-in.$MDAT_SPAWN_SESSION_ID"\necho rig-child-output\nexit 0\n' > "$rigWs/DistroAgentsConsole.sh"
	chmod +x "$rigWs/DistroAgentsConsole.sh"
	: > "$rigDir/curl.log"
}
## One command in the scenario, guarded to its own trees, the fake curl first on PATH. Extra
## environment as NAME=value words in rigEnv. Output into <result>, rc into <result>.rc.
rigEnv=()
rigRun(){ ## result file, command...
	local runOut="$1" ; shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigDir" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigDir" RIG_CURL_LOG="$rigDir/curl.log" "${rigEnv[@]+"${rigEnv[@]}"}" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec "$@"
		' rig "$@" > "$runOut" 2>&1
	printf '%s' "$?" > "$runOut.rc"
}
rigOp(){ ## result file, DistroAgentsTools.fn.sh args...
	local opOut="$1" ; shift
	rigRun "$opOut" bash "$rigFn" "$@"
}
## As the session that handed back: its member and its spawn id.
rigAsChild(){ ## result file, DistroAgentsTools.fn.sh args...
	rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID="$rigSpawn" )
	rigOp "$@"
	rigEnv=()
}
rigTool(){ ## result file, tool name, arguments JSON -- one served harness tool call of that session
	printf '%s\n' "$3" > "$rigDir/tool.args"
	rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID="$rigSpawn" )
	rigRun "$1" bash -c 'exec bash "$0" --intern-tool "$1" < "$2"' "$rigHarness" "$2" "$rigDir/tool.args"
	rigEnv=()
}
## The scenario's work: a task, the dispatch that tracks it in running with its reviewer, the
## spawn record of the session that works it, and a stand-in process, so that session is live.
rigWork(){ ## review-by value (empty: none), the address its run reports to (empty: none recorded)
	printf -- '---\ntype: task\nowner: keeper-myx\n---\n\n# Rework the rig widget\n\nThe widget drops its last line. Make it keep it.\n' | rigOwnerBoardPut running "task-20261012T0000Z-$rigName.md"
	printf -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-started\nspawn-id: %s\ntracks: task-20261012T0000Z-%s\n%s---\n\n# rig dispatch\n' \
		"$rigSpawn" "$rigName" "${1:+review-by: $1
}" | rigOwnerBoardPut running "$rigItem.md"
	mkdir -p "$rigWs/.local/agents/spawned/$rigSpawn" "$rigWs/.local/agents/sessions/$rigSpawn"
	printf -- '---\nsession-id: 5e55104a-rig-%s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: %s\nhost: %s\nowner: keeper-myx\nstatus: spawn-started\nsession-thread: CSES00001:1700000000.000100\nspawns: %s\ndescription: rework the rig widget\n%s---\n' \
		"$rigName" "$rigSpawn" "$rigSpawn" "$rigHost" "$rigItem" "${2:+$rigReportsTo: $2
}" > "$rigWs/.local/agents/spawned/$rigSpawn/$rigSpawn.spawn.md"
	## The one-line thread pointer the spawn proxy writes beside the record: the run's own thread, where its handback goes.
	printf '%s\n' "CSES00001:1700000000.000100" > "$rigWs/.local/agents/spawned/$rigSpawn/session.thread"
	: > "$rigDir/transcript.log"
	printf '%s\n' "$rigDir/transcript.log" > "$rigWs/.local/agents/sessions/$rigSpawn/transcript"
	bash -c 'sleep 600 ; :' "$rigSpawn" > /dev/null 2>&1 < /dev/null &
	rigLivePids="$rigLivePids $!" ; rigProcNote "$!"
	printf '%s rig-run --session-id %s\n' "$!" "$rigSpawn" >> "$rigTmp/ps.list"
	disown "$!" 2> /dev/null || :
}
## The handback as the tooling takes it once it is delivered: the review flow's own entry.
rigHandback(){ ## outcome line
	rigAsChild "$rigDir/handback" --intern-op-review-handback keeper-myx --session-id "$rigSpawn" --message "$1"
}
rigLoc(){ ## -- the board state holding the scenario's item, or not-found
	local stateDir
	for stateDir in "$rigData"/board/*/ ; do
		[ -f "$stateDir$rigItem.md" ] && { basename "$stateDir" ; return 0 ; }
	done
	printf 'not-found'
}
rigItemFile(){ printf '%s' "$rigData/board/$( rigLoc )/$rigItem.md" ; }
rigDecisions(){ ## pattern -- matching Decisions lines of the item
	LC_ALL=C grep -c -E "^- [0-9TZ:-]+ $1" "$( rigItemFile )" 2> /dev/null || :
}
rigPosts(){ cat "$rigDir/posts" 2> /dev/null || printf '0' ; }
## The pending-reply records of the scenario, oldest first, and the n-th of them. A closed one
## is kept in pending/closed/ (retention, T9) and belongs to the record of the review as the open
## ones do: a prompt that was answered, or settled another way, is read from there after it closes.
rigRecords(){
	local recordFile
	for recordFile in $( ls -tr "$rigWs/.local/agents/pending"/*.md "$rigWs/.local/agents/pending/closed"/*.md 2> /dev/null ) ; do printf '%s\n' "$recordFile" ; done
}
rigRecordCount(){ rigRecords | LC_ALL=C awk 'END { print NR + 0 ; }' ; }
rigRecord(){ ## n (default: the newest)
	if [ -n "${1:-}" ] ; then rigRecords | LC_ALL=C sed -n "${1}p" ; else rigRecords | tail -1 ; fi
}
rigId(){ local idFile ; idFile="$( rigRecord "${1:-}" )" ; idFile="${idFile##*/}" ; printf '%s' "${idFile%.md}" ; }
rigField(){ ## field, record n (default: the newest)
	LC_ALL=C awk -v key="$1" '$0 == "---" { if ( ++dashes == 2 ) { exit ; } next ; } dashes == 1 && index( $0, key ": " ) == 1 { print substr( $0, length( key ) + 3 ) ; found = 1 ; exit ; } END { if ( ! found ) { print "none" ; } ; }' "$( rigRecord "${2:-}" )" 2> /dev/null || printf 'no-record'
}
## The prompt as it was posted: the body its record keeps.
rigPromptBody(){ LC_ALL=C awk 'seenBody { print ; next ; } $0 == "# Question asked" { seenBody = 1 ; getline ; }' "$( rigRecord "${1:-}" )" 2> /dev/null ; }
## The prompt's own thread as Slack returns it: the prompt with the reactions a scenario puts
## on it, then the replies. The tooling's own three emoji, placed by the bot, are always there.
rigSeeded='{"name":"+1","count":1,"users":["URIGBOT01"]},{"name":"leftwards_arrow_with_hook","count":1,"users":["URIGBOT01"]},{"name":"x","count":1,"users":["URIGBOT01"]}'
rigClick(){ ## emoji name, user
	printf ',{"name":"%s","count":1,"users":["%s"]}' "$1" "$2"
}
rigReply(){ ## ts suffix (after the prompt's), user, text as a JSON string body
	printf ',{"ts":"1700000001.%s","user":"%s","text":"%s","thread_ts":"%s"}' "$1" "$2" "$3" "$( rigField question-ts )"
}
rigThread(){ ## clicks (rigClick words, may be empty), replies (rigReply words, may be empty)
	local threadTs
	threadTs="$( rigField question-ts )"
	printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"the prompt","reactions":[%s%s]}%s],"has_more":false}\n' \
		"$threadTs" "$rigSeeded" "$1" "$2" > "$rigDir/replies.$threadTs.json"
}
## The read of the prompt's answer, as the Wait of the session that handed back makes it.
rigRead(){ ## record n (default: the newest)
	rigAsChild "$rigDir/read" --intern-op-escalation-read keeper-myx "$( rigId "${1:-}" )"
}
rigReadLine(){ ## prefix -- the first line of the read with it
	LC_ALL=C grep -m1 "^$1" "$rigDir/read" 2> /dev/null || printf 'no-such-line'
}
## The emoji placed on, or taken off, the prompt: their names in the order asked for.
rigReacted(){ ## reactions|reactions.removed
	LC_ALL=C awk -v want="$( rigField question-ts )" '$1 == want { out = out ( out == "" ? "" : " " ) $2 ; } END { print out ; }' "$rigDir/$1" 2> /dev/null
}
rigFill(){ ## want -- the template filled straight, the slots from the caller's environment
	ASKP_WANT="$1" ASKP_FORM=verdict LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsToolingTemplateFill.awk" -f "$rigLib/questions/AgentsAskPostFill.awk" "$rigTemplate" 2>&1
}

echo "-- 0. the template: the post, the post that takes no answer any more, the emoji --"
rigHow=$'**✅ How to answer**\n- click 👍 to accept, ↩️ to return it for corrections, or ❌ to reject it\n- or reply `accept`, `return` or `reject`\n- the word first; a comment after a comma, or on the next lines\n- a return or a reject needs what to change: write it in that reply, or in a reply beside your click'
rigAssert "the post, whole" \
	"$( ASKP_F_member=keeper-myx ASKP_F_task=$'The task\n`task-a` · `dispatch-b`' ASKP_F_outcome='rig work done' ASKP_F_session='`5e55104a` · `C1:1.2`' rigFill post )" \
	$'# 🔎 Review\n\nkeeper-myx handed back, and its work waits for your verdict.\n\n**🗂 Task**\nThe task\n`task-a` · `dispatch-b`\n\n**📦 Outcome**\nrig work done\n\n**🧵 Session**\n`5e55104a` · `C1:1.2`\n\n'"$rigHow"
rigAssert "a field with no value leaves its heading out" \
	"$( ASKP_F_member=keeper-myx ASKP_F_outcome='rig work done' rigFill post | LC_ALL=C grep -c -e 'Task' -e 'Session' )" 0
rigAssert "with no member nothing is filled" \
	"$( ASKP_F_outcome='rig work done' rigFill post )" "AgentsAskPostFill.awk: the slot {{member}} is required and has no value"
rigAssert "a post that takes no answer any more: the same text without How to answer" \
	"$( ASKP_F_member=keeper-myx ASKP_F_outcome='rig work done' rigFill closed )" \
	$'# 🔎 Review\n\nkeeper-myx handed back, and its work waits for your verdict.\n\n**📦 Outcome**\nrig work done'
rigAssert "its click answers, and none of them the mark of an answered question" \
	"$( rigFill reactions | LC_ALL=C tr '\n' ' ' )" "+1 leftwards_arrow_with_hook x "

echo "-- 1. a served SubagentHandback, its reviewer the human-owner: one review prompt, as the team bot --"
rigStart handback
rigWork human-owner
printf 'SLACK_WORKSPACE_DOMAIN=rig.slack.example\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigTool "$rigDir/tool" SubagentHandback '{"outcome":"rig work done"}'
rigAssert "the handback is posted, by the member"          "$( LC_ALL=C grep -c '^SENT_MESSAGE_TS=' "$rigDir/tool" ):$( cat "$rigDir/post.1.token" 2> /dev/null )" "1:rig-user-token-KEEPER"
rigAssert "the item moved running -> review"               "$( rigLoc )" review
rigAssert "one more post: the review prompt, by the team bot" "$( rigPosts ):$( cat "$rigDir/post.2.token" 2> /dev/null )" "2:rig-bot-token-TEAM"
rigAssert "to the human-owner, addressed to him"           "$( LC_ALL=C grep -c '"channel": *"URIGOWNER"' "$rigDir/post.2" 2> /dev/null ):$( rigHas "$rigDir/post.2" '<@URIGOWNER>' )" "1:yes"
rigAssert "the prompt, whole: who, the task in words, the outcome, the session and its thread, how to answer" "$( rigPromptBody )" \
	$'# 🔎 Review\n\nkeeper-myx handed back, and its work waits for your verdict.\n\n**🗂 Task**\nRework the rig widget\n`task-20261012T0000Z-handback` · `dispatch-20261012T0100Z-handback`\nThe widget drops its last line. Make it keep it.\n\n**📦 Outcome**\nrig work done\n\n**🧵 Session**\nrework the rig widget · `5e55104a` · [thread](https://rig.slack.example/archives/CSES00001/p1700000000000100)\n\n'"$rigHow"
rigAssert "its record: a review, asked of the human-owner by the member that handed back" \
	"$( rigRecordCount ):$( rigField kind ):$( rigField address-to ):$( rigField owner ):$( rigField session-id ):$( rigField item ):$( rigField ask-identity ):$( rigField status )" \
	"1:review:human-owner:keeper-myx:$rigSpawn:$rigItem:bot:reply-pending"
rigAssert "which names its thread, who may answer and who asked" \
	"$( rigField channel ):$( rigField question-ts ):$( rigField thread-ts ):$( rigField addressees ):$( rigField asking-accounts | LC_ALL=C tr -d ' ' )" \
	"CRIG00001:1700000001.000201:1700000001.000201:URIGOWNER:URIGBOT01"
rigAssert "its click answers are placed under it"          "$( rigReacted reactions )" "+1 leftwards_arrow_with_hook x"
rigAssert "it is in the Wait of the session that handed back" \
	"$( LC_ALL=C sed -n 's/^sources: //p' "$rigWs/.local/agents/sessions/$rigSpawn/wait/state" 2> /dev/null | LC_ALL=C grep -c -F "ask:$( rigId )" )" 1
rigAssert "the handback is on the item's Decisions as before" "$( rigDecisions 'keeper-myx handback: handback: rig work done' )" 1
rigHandback "handed back again"
rigAssert "a handback on an item already in review asks nothing more" "$( rigLoc ):$( rigPosts ):$( rigRecordCount )" "review:2:1"

echo "-- 2. a reviewer that is a session, a routine or a member, or none named while its run reports to a member: no prompt --"
for rigReviewer in rig-par-session grooming.routine magic-tester '' ; do
	rigStart "none-${rigReviewer:-empty}"
	rigWork "$rigReviewer" magic-tester
	rigHandback "rig work done"
	rigAssert "review-by ${rigReviewer:-(none, its run reports to a member)}: into review, nothing posted, nothing recorded" "$( rigLoc ):$( rigPosts ):$( rigRecordCount )" "review:0:0"
done
echo "-- 2b. none named, and its run reports to the human-owner, or to a person at a console: he is asked; none at all: no review --"
for rigReports in human-owner user-rig ; do
	rigStart "reports-$rigReports"
	rigWork "" "$rigReports"
	rigHandback "rig work done"
	rigAssert "no review-by, its run reporting to $rigReports: into review, and the prompt posted once" "$( rigLoc ):$( rigPosts ):$( rigRecordCount )" "review:1:1"
done
for rigNone in "none:" ":none" ; do
	rigStart "review-none-${rigNone%%:*}-${rigNone#*:}"
	rigWork "${rigNone%%:*}" "${rigNone#*:}"
	rigHandback "rig work done"
	rigAssert "review-by ${rigNone%%:*}, its run reporting to ${rigNone#*:}: no review, so nothing moves, nothing is posted" "$( rigLoc ):$( rigPosts ):$( rigRecordCount )" "running:0:0"
done

echo "-- 3. accept by click: only his own click, and then the review flow's own accept --"
rigStart click-accept
rigWork human-owner
rigHandback "rig work done"
rigAssert "the prompt is posted and recorded"              "$( rigPosts ):$( rigField kind )" "1:review"
rigThread "" ""
rigRead
rigAssert "the emoji the tooling placed are no answer"     "$( rigLoc ):$( rigField status )" "review:reply-pending"
rigThread "$( rigClick +1 URIGOTHER )" ""
rigRead
rigAssert "nor is a click by somebody else"                "$( rigLoc ):$( rigField status )" "review:reply-pending"
rigThread "$( rigClick +1 URIGOWNER )" ""
rigRead
rigAssert "his 👍 is read as accept"                       "$( rigReadLine 'ESCALATION: ' ):$( rigReadLine 'VERDICT: ' ):$( rigReadLine 'ANSWERED-BY: ' )" "ESCALATION: $( rigId ) answered:VERDICT: accept:ANSWERED-BY: URIGOWNER"
rigAssert "the item is processed"                          "$( rigLoc )" processed
rigAssert "Decisions: accepted, signed human-owner"        "$( rigDecisions 'human-owner verdict: accepted' )" 1
rigAssert "the transcript has its VERDICT line"            "$( LC_ALL=C grep -c " VERDICT item=$rigItem kind=verdict by=human-owner " "$rigDir/transcript.log" )" 1
## A run is dismissed by the tooling's own state, never by a message (S6.25): the mark is in its own store, and nothing is posted for it.
rigAssert "DISMISSED is kept in the run's own store, and nothing is posted for it" "$( rigPosts ):$( [ -s "$rigWs/.local/agents/sessions/$rigSpawn/dismissed" ] && printf yes || printf no )" "2:yes"
rigAssert "and the second post is the one confirmation reply under the prompt: the verdict read, and who gave it" "$( LC_ALL=C grep -c -F 'Read: `accept` by human-owner. It is given as the verdict of this review.' "$rigDir/post.2" 2> /dev/null )" 1
rigAssert "the record closes with the verdict and who gave it" "$( rigField status ):$( rigField verdict ):$( rigField answered-by )" "reply-received:accept:URIGOWNER"
rigRead
rigAssert "a second read reports the same, and applies nothing again" "$( rigReadLine 'VERDICT: ' ):$( rigPosts ):$( rigDecisions 'human-owner verdict: accepted' )" "VERDICT: accept:2:1"

echo "-- 4. return by click: taken at once, with the fixed text when he wrote none; then the next handback asks again --"
rigStart click-return
rigWork human-owner
rigHandback "rig work done"
rigThread "$( rigClick leftwards_arrow_with_hook URIGOWNER )" ""
rigRead
rigAssert "a return clicked with no text is taken at once, with the fixed text" "$( rigLoc ):$( rigField status ):$( rigReadLine 'VERDICT: ' ):$( rigDecisions 'human-owner verdict: returned: returned, no text given' )" "running:reply-received:VERDICT: return:1"
rigAssert "the fixed text is in the item, under the returned heading signed human-owner" \
	"$( LC_ALL=C grep -c -E '^## Review: returned \([0-9TZ:-]+, human-owner\)$' "$( rigItemFile )" ):$( LC_ALL=C grep -c -x 'returned, no text given' "$( rigItemFile )" )" "1:1"
rigAssert "Decisions: returned, signed human-owner"        "$( rigDecisions 'human-owner verdict: returned: returned, no text given' )" 1
rigAssert "no post says the click is held: the prompt, the return to the member and the one confirmation are all" "$( rigPosts ):$( LC_ALL=C grep -l -F 'is not applied' "$rigDir"/post.* 2> /dev/null | wc -l | tr -d ' ' )" "3:0"
rigAssert "the record is closed, so no reminder follows it"  "$( rigField status ):$( rigField verdict )" "reply-received:return"
rigHandback "fixed"
rigAssert "the next handback is in review again, with a prompt of its own" "$( rigLoc ):$( rigRecordCount ):$( rigField status 1 ):$( rigField status 2 ):$( rigHas "$( rigRecord 2 )" $'**📦 Outcome**\nfixed' )" "review:2:reply-received:reply-pending:yes"
rigStart click-return-text
rigWork human-owner
rigHandback "rig work done"
rigThread "$( rigClick leftwards_arrow_with_hook URIGOWNER )" "$( rigReply 000250 URIGOWNER 'fix the rig widget' )"
rigRead
rigAssert "with his reply beside the click, the reply is the text" "$( rigReadLine 'VERDICT: ' ):$( rigReadLine 'VERDICT-TEXT: ' ):$( rigLoc )" "VERDICT: return:VERDICT-TEXT: fix the rig widget:running"
rigAssert "Decisions: returned, with his text"             "$( rigDecisions 'human-owner verdict: returned: fix the rig widget' )" 1

echo "-- 5. reject by click, his text beside it --"
rigStart click-reject
rigWork human-owner
rigHandback "rig work done"
rigThread "$( rigClick x URIGOWNER )" "$( rigReply 000250 URIGOWNER 'wrong approach' )$( rigReply 000260 URIGOWNER 'start over' )"
rigRead
rigAssert "his ❌ with his replies is a reject"             "$( rigReadLine 'VERDICT: ' )" "VERDICT: reject"
rigAssert "the item is pending, marked rejected"           "$( rigLoc ):$( LC_ALL=C grep -c -x 'status: review-rejected' "$( rigItemFile )" )" "pending:1"
rigAssert "both replies are its text, as one line"         "$( LC_ALL=C grep -c -x 'wrong approach / start over' "$( rigItemFile )" )" 1
rigAssert "Decisions: rejected, signed human-owner"        "$( rigDecisions 'human-owner verdict: rejected: wrong approach / start over' )" 1
rigAssert "the session is dismissed, by the mark in its own store" "$( [ -s "$rigWs/.local/agents/sessions/$rigSpawn/dismissed" ] && printf yes || printf no )" yes

echo "-- 6. each verdict by reply: the first word, the text after it --"
rigStart reply-accept
rigWork human-owner
rigHandback "rig work done"
rigThread "" "$( rigReply 000250 URIGOWNER 'accept: good work' )"
rigRead
rigAssert "accept, with a word on it"                      "$( rigReadLine 'VERDICT: ' ):$( rigLoc ):$( rigDecisions 'human-owner verdict: accepted: good work' )" "VERDICT: accept:processed:1"
rigStart reply-return
rigWork human-owner
rigHandback "rig work done"
rigThread "" "$( rigReply 000250 URIGOWNER 'Return: fix the widget\nand the gadget' )"
rigRead
rigAssert "return, in any case and with a colon"           "$( rigReadLine 'VERDICT: ' ):$( rigLoc )" "VERDICT: return:running"
rigAssert "its text is the rest of the reply, every line of it" "$( LC_ALL=C grep -c -x 'fix the widget / and the gadget' "$( rigItemFile )" ):$( rigReadLine 'VERDICT-TEXT: ' )" "1:VERDICT-TEXT: fix the widget / and the gadget"
rigStart reply-reject
rigWork human-owner
rigHandback "rig work done"
rigThread "" "$( rigReply 000250 URIGOWNER 'reject: start over' )"
rigRead
rigAssert "reject"                                         "$( rigReadLine 'VERDICT: ' ):$( rigLoc ):$( rigDecisions 'human-owner verdict: rejected: start over' )" "VERDICT: reject:pending:1"
rigStart reply-return-bare
rigWork human-owner
rigHandback "rig work done"
rigThread "" "$( rigReply 000250 URIGOWNER 'return' )"
rigRead
rigAssert "a return with nothing after the word is taken at once, with the fixed text" "$( rigLoc ):$( rigField status ):$( rigReadLine 'VERDICT: ' ):$( rigDecisions 'human-owner verdict: returned: returned, no text given' )" "running:reply-received:VERDICT: return:1"

echo "-- 7. a comment: back to the member as RETURNED, the review open; the answer after it is the verdict --"
rigStart comment
rigWork human-owner
rigHandback "rig work done"
rigThread "" "$( rigReply 000250 URIGOWNER 'what is this about?' )"
rigRead
rigAssert "a reply that names no verdict comes back as RETURNED" "$( rigReadLine 'ESCALATION: ' ):$( rigReadLine 'VERDICT: ' )" "ESCALATION: $( rigId ) open:VERDICT: RETURNED"
rigAssert "the review stays open, and nothing is decided"  "$( rigLoc ):$( rigField status ):$( rigDecisions '[a-z-]+ verdict: ' )" "review:reply-pending:0"
rigAssert "an affirmation in words is a comment too"       "$( rigThread "" "$( rigReply 000250 URIGOWNER 'ok, looks fine' )" ; rigRead ; rigLoc ):$( rigReadLine 'VERDICT: ' )" "review:VERDICT: RETURNED"
rigThread "$( rigClick +1 URIGOWNER )" "$( rigReply 000250 URIGOWNER 'what is this about?' )"
rigRead
rigAssert "his click after the comment is the verdict"     "$( rigReadLine 'VERDICT: ' ):$( rigLoc ):$( rigField status )" "VERDICT: accept:processed:reply-received"

echo "-- 8. two verdicts clicked by him name none --"
rigStart two-clicks
rigWork human-owner
rigHandback "rig work done"
rigThread "$( rigClick +1 URIGOWNER )$( rigClick x URIGOWNER )" "$( rigReply 000250 URIGOWNER 'hm' )"
rigRead
rigAssert "nothing is applied"                             "$( rigLoc ):$( rigField status ):$( rigReadLine 'VERDICT: ' )" "review:reply-pending:VERDICT: RETURNED"

echo "-- 9. a review settled another way: the prompt is closed, marked, and takes no answer --"
rigStart settled
rigWork human-owner
rigHandback "rig work done"
## An accept needs the item's two reads on record; the handback above put it in review.
rigOp "$rigDir/read-conventions" bash "$rigItems" --record-review-read --team-member magic-coordinator "$rigItem.md" --read conventions
rigOp "$rigDir/read-code" bash "$rigItems" --record-review-read --team-member magic-coordinator "$rigItem.md" --read code
rigOp "$rigDir/typed" --accept-review --team-member magic-coordinator "$rigItem" --summary "last resort" --claim-checked "rig: the item was read"
rigAssert "the coordinator's typed verdict is applied"     "$( cat "$rigDir/typed.rc" ):$( rigLoc )" "0:processed"
rigAssert "the prompt's record is withdrawn, by whom and why" "$( rigField status ):$( rigField withdrawn-by ):$( rigField withdraw-reason )" "withdrawn:magic-coordinator:$rigItem was accepted by magic-coordinator"
rigAssert "its click answers are taken off, and it is marked" "$( rigReacted reactions.removed ):$( rigReacted reactions | LC_ALL=C awk '{ print $NF ; }' )" "+1 leftwards_arrow_with_hook x:no_entry_sign"
rigAssert "its post is edited to the same text without How to answer" \
	"$( LC_ALL=C grep -c -F 'handed back, and its work waits for your verdict' "$rigDir/edit.$( rigField question-ts )" 2> /dev/null ):$( LC_ALL=C grep -c -F 'How to answer' "$rigDir/edit.$( rigField question-ts )" 2> /dev/null )" "1:0"
rigAssert "its thread is told"                             "$( LC_ALL=C grep -l -F "This review is settled another way: $rigItem was accepted by magic-coordinator. The prompt above takes no answer any more." "$rigDir"/post.[0-9] 2> /dev/null | LC_ALL=C awk 'END { print NR + 0 ; }' )" 1
rigAssert "the item's Decisions hold the one verdict"      "$( rigDecisions '[a-z-]+ verdict: ' ):$( rigDecisions '[a-z-]+ dismissed: withdrawn' )" "1:0"
rigThread "$( rigClick x URIGOWNER )" "$( rigReply 000950 URIGOWNER 'too late' )"
rigRead
rigAssert "a click under it afterwards changes nothing"    "$( rigReadLine 'ESCALATION: ' ):$( rigLoc )" "ESCALATION: $( rigId ) closed withdrawn:processed"
rigStart settled-return
rigWork human-owner
rigHandback "rig work done"
rigOp "$rigDir/typed" --return-review --team-member magic-coordinator "$rigItem" --message "one more pass"
rigAssert "a typed return closes the prompt too"           "$( rigLoc ):$( rigField status ):$( rigField withdraw-reason )" "running:withdrawn:$rigItem was returned by magic-coordinator"
rigStart settled-reject
rigWork human-owner
rigHandback "rig work done"
rigOp "$rigDir/typed" --reject-review --team-member human-owner "$rigItem" --message "not this way"
rigAssert "and so does his own typed reject, at the console" "$( rigLoc ):$( rigField status ):$( rigField withdraw-reason )" "pending:withdrawn:$rigItem was rejected by human-owner"
rigStart settled-archived
rigWork human-owner
rigHandback "rig work done"
rigOp "$rigDir/typed" --intern-op-review-end magic-coordinator "$rigItem" --reason archived --no-dismiss
rigAssert "an item archived closes its prompt"             "$( rigField status ):$( rigField withdraw-reason )" "withdrawn:$rigItem was archived by magic-coordinator"
rigStart settled-stopped
rigWork human-owner
rigHandback "rig work done"
rigOp "$rigDir/typed" --intern-op-review-end magic-coordinator "$rigItem" --reason taskstop --no-dismiss
rigAssert "a session only stopped leaves its review, and its prompt, open" "$( rigLoc ):$( rigField status )" "review:reply-pending"

echo "-- 10. an answer under the prompt of a review that is no longer open --"
rigStart stale
rigWork human-owner
rigHandback "rig work done"
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
mv "$rigData/board/review/$rigItem.md" "$rigData/board/processed/$rigItem.md"
rigThread "$( rigClick +1 URIGOWNER )" ""
rigRead
rigAssert "it is not applied, and the member is told why"  "$( rigReadLine 'VERDICT: ' ):$( rigReadLine 'VERDICT-REASON: ' )" \
	"VERDICT: RETURNED:VERDICT-REASON: human-owner answered accept under the review prompt of $rigItem, but that review is no longer open: the item is in processed. Nothing is applied, and the prompt is closed"
rigAssert "the prompt is closed"                           "$( rigField status ):$( rigDecisions '[a-z-]+ verdict: ' )" "withdrawn:0"

echo "-- 11. the whole of it by the member's own tools: SubagentHandback, then Wait --"
rigStart served
rigWork human-owner
rigTool "$rigDir/tool" SubagentHandback '{"outcome":"rig work done"}'
rigAssert "the prompt is posted"                           "$( rigPosts ):$( rigField kind )" "2:review"
rigThread "" "$( rigReply 000250 URIGOWNER 'is the last line kept now?' )"
rigTool "$rigDir/wait1" Wait '{"timeout":30}'
rigAssert "his comment arrives on the member's Wait as RETURNED" "$( LC_ALL=C grep -c -x -e 'ASK-RESULT: RECEIVED' -e 'VERDICT: RETURNED' "$rigDir/wait1" ):$( rigHas "$rigDir/wait1" 'is the last line kept now?' )" "2:yes"
rigAssert "with what it is and the way on"                 "$( rigHas "$rigDir/wait1" 'This is the review prompt of your handback.' ):$( rigHas "$rigDir/wait1" "SendMessage to=CRIG00001:$( rigField question-ts )" )" "yes:yes"
rigAssert "the review stays open, and the prompt in its Wait" "$( rigLoc ):$( rigField status ):$( LC_ALL=C sed -n 's/^sources: //p' "$rigWs/.local/agents/sessions/$rigSpawn/wait/state" 2> /dev/null | LC_ALL=C grep -c -F "ask:$( rigId )" )" "review:reply-pending:1"
rigThread "$( rigClick +1 URIGOWNER )" "$( rigReply 000250 URIGOWNER 'is the last line kept now?' )"
rigTool "$rigDir/wait2" Wait '{"mode":"continue","timeout":30}'
rigAssert "his click arrives on the next Wait as the verdict" "$( LC_ALL=C grep -c -x -e 'ASK-RESULT: RECEIVED' -e 'VERDICT: accept' "$rigDir/wait2" )" 2
rigAssert "applied: the item is processed, signed human-owner" "$( rigLoc ):$( rigDecisions 'human-owner verdict: accepted' )" "processed:1"
rigAssert "and DISMISSED is kept in the run's own store for its next Wait, with no post" "$( [ -s "$rigWs/.local/agents/sessions/$rigSpawn/dismissed" ] && printf yes || printf no ):$( LC_ALL=C grep -l -F 'DISMISSED' "$rigDir"/post.[0-9] 2> /dev/null | LC_ALL=C awk 'END { print NR + 0 ; }' )" "yes:0"

echo "-- 12. the owner's own verdict from the console: the account mapped to him answers his review --"
## THE SAME PERSON, THE OTHER WAY IN. The account at the console that is the human-owner
## (HUMAN_OWNER_CONSOLE_ACCOUNT, the setting the authority gate already reads) types the verdict
## at the console instead of clicking it in the prompt's thread. His word is his own there, so it
## is applied as the click is; any other console account is refused it, and the review stays open.
rigStart console-accept
rigWork human-owner
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "${rigConsole#user-}" >> "$rigWs/.local/.agents/magic-team.agent.env"
rigHandback "rig work done"
rigPendId="$( rigId )"
rigOp "$rigDir/read" --manager-pending-reply-read --id "$rigPendId"
rigAssert "the read says beforehand that only his own verdicts are taken, each of them" \
	"$( LC_ALL=C awk -F'\t' '$1 == "answer" { printf "%s=%s ", $3, $4 ; }' "$rigDir/read" )" "accept=settles return=settles reject=settles "
rigOp "$rigDir/answer" --manager-pending-reply-answer --id "$rigPendId" --answer accept
rigAssert "his accept, typed at the console, is applied"     "$( cat "$rigDir/answer.rc" ):$( rigLoc ):$( rigField status ):$( rigField verdict ):$( rigField answered-by )" \
	"0:processed:reply-received:accept:$rigConsole"
rigAssert "and the review flow takes it as his, signed human-owner" "$( rigDecisions 'human-owner verdict: accepted' )" 1

rigStart console-reject
rigWork human-owner
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "${rigConsole#user-}" >> "$rigWs/.local/.agents/magic-team.agent.env"
rigHandback "rig work done"
rigPendId="$( rigId )"
## A reject with nothing to change is taken at once with the fixed text, as a reply or a click is.
rigOp "$rigDir/bare" --manager-pending-reply-answer --id "$rigPendId" --reject
rigAssert "a reject with nothing to change is taken at once, with the fixed text" \
	"$( cat "$rigDir/bare.rc" ):$( rigLoc ):$( rigField status ):$( rigDecisions 'human-owner verdict: rejected: rejected, no text given' )" "0:pending:reply-received:1"
rigStart console-reject-text
rigWork human-owner
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "${rigConsole#user-}" >> "$rigWs/.local/.agents/magic-team.agent.env"
rigHandback "rig work done"
rigPendId="$( rigId )"
rigOp "$rigDir/answer" --manager-pending-reply-answer --id "$rigPendId" --reject --text "wrong approach"
rigAssert "his reject, typed at the console with what to change, is applied" \
	"$( cat "$rigDir/answer.rc" ):$( rigLoc ):$( rigField status ):$( rigField verdict ):$( rigField answered-by )" \
	"0:pending:reply-received:reject:$rigConsole"
rigAssert "the item is pending, marked rejected, and the verdict signed human-owner" \
	"$( LC_ALL=C grep -c -x 'status: review-rejected' "$( rigItemFile )" ):$( rigDecisions 'human-owner verdict: rejected: wrong approach' )" "1:1"

rigStart console-not-owner
rigWork human-owner
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=rig-owner-elsewhere\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigHandback "rig work done"
rigPendId="$( rigId )"
rigOp "$rigDir/read" --manager-pending-reply-read --id "$rigPendId"
rigAssert "the read says it is not taken from a console account that is not his" \
	"$( LC_ALL=C awk -F'\t' '$1 == "answer" { printf "%s=%s ", $3, $4 ; }' "$rigDir/read" )" "accept=not-taken return=not-taken reject=not-taken "
rigOp "$rigDir/answer" --manager-pending-reply-answer --id "$rigPendId" --answer accept
rigAssert "an answer from any other account is never just a refusal: it goes to the human-owner as a confirmation, and the review stays open meanwhile" \
	"$( cat "$rigDir/answer.rc" ):$( LC_ALL=C grep -c -F "is the human-owner's own" "$rigDir/answer" ):$( rigField status ):$( rigField verdict ):$( LC_ALL=C grep -c -F 'PENDING ' "$rigDir/answer" )" "0:0:reply-pending:none:1"
rigPostsWith(){ ## text -- how many posts of the scenario hold it
	LC_ALL=C grep -l -F -- "$1" "$rigDir"/post.* 2> /dev/null | wc -l | tr -d ' '
}
rigConfirmPost="$( LC_ALL=C grep -l -F 'the accept of the review of' "$rigDir"/post.* 2> /dev/null | head -1 )"
rigAssert "the confirmation is its own message to the human-owner, naming the console account, the verdict and the item" \
	"$( rigPostsWith 'the accept of the review of' ):$( rigHas "$rigConfirmPost" "$rigItem" ):$( rigHas "$rigConfirmPost" 'user-' ):$( rigHas "$rigConfirmPost" '"channel":"URIGOWNER"' )" "1:yes:yes:yes"
## HIS NO LEAVES IT OPEN, HIS YES GIVES IT: the confirmation is a request in the questions store; his reply in its thread is read by the sweep (--intern-op-pending-reply-collect).
rigReqId="$( LC_ALL=C sed -n 's/^PENDING \([^ ]*\) .*/\1/p' "$rigDir/answer" | head -1 )"
rigReqTs="$( LC_ALL=C awk '/^question-ts: / { print $2 ; exit ; }' "$rigWs/.local/questions/$rigReqId.md" 2> /dev/null )"
[ -n "$rigReqId" ] && [ -n "$rigReqTs" ] || rigRefuse "the confirmation of the console verdict was not recorded as a request, so his answer could not be measured"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"confirm?"},{"ts":"1700000700.000003","user":"URIGOWNER","text":"yes, go on","thread_ts":"%s"}],"has_more":false}\n' "$rigReqTs" "$rigReqTs" > "$rigDir/replies.$rigReqTs.json"
rigOp "$rigDir/sweep" --intern-op-pending-reply-collect --ended --context rig-console-verdict
rigAssert "his yes, with a comment: the verdict the console typed is given, as his, and the review is accepted" "$( rigField status ):$( rigField verdict ):$( rigLoc )" "reply-received:accept:processed"

rigStart console-not-owner-no
rigWork human-owner
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=rig-owner-elsewhere\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigHandback "rig work done"
rigPendId="$( rigId )"
rigOp "$rigDir/answer" --manager-pending-reply-answer --id "$rigPendId" --answer accept
rigReqId="$( LC_ALL=C sed -n 's/^PENDING \([^ ]*\) .*/\1/p' "$rigDir/answer" | head -1 )"
rigReqTs="$( LC_ALL=C awk '/^question-ts: / { print $2 ; exit ; }' "$rigWs/.local/questions/$rigReqId.md" 2> /dev/null )"
[ -n "$rigReqId" ] && [ -n "$rigReqTs" ] || rigRefuse "the second confirmation was not recorded as a request"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"confirm?"},{"ts":"1700000700.000003","user":"URIGOWNER","text":"no","thread_ts":"%s"}],"has_more":false}\n' "$rigReqTs" "$rigReqTs" > "$rigDir/replies.$rigReqTs.json"
rigOp "$rigDir/sweep" --intern-op-pending-reply-collect --ended --context rig-console-verdict
rigAssert "his no: the console's verdict is not given, and the review stays open" "$( rigField status ):$( rigField verdict ):$( rigLoc ):$( rigField status 1 )" "reply-pending:none:review:reply-pending"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ REVIEW PROMPT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'REVIEW_PROMPT: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
