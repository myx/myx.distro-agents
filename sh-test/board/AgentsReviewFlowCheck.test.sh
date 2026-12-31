#!/usr/bin/env bash
## Behavioural check on the review flow (AgentsTools.ReviewFlow.decl.include): the ways into review, its limit, the verdicts, a routine as
## reviewer and the endings the tooling orders. Offline: a fake curl, a ps of the rig's own runs and a fake console in a temp tree.
## Guards: sh-lib/board/AgentsTools.ReviewFlow.decl.include
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
export RIG_HOLD="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-hold.py"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || rigRefuse "dispatcher not found at the origin: $MDLT_ORIGIN"
ls "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh > /dev/null 2>&1 || rigRefuse "harness not found at the origin: $MDLT_ORIGIN"
## A process the rig signals later is noted with when it began, and signalled only while its pid is still that process.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
## A scan or a main-loop iteration starts control threads, ended before the tree is removed.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set, so the rig has no workspace temp folder}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsReviewFlowCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigLivePids=""
trap 'rigProcSignalWithChildren TERM $rigLivePids || : ; rigProcSignalKept TERM "$rigTmp/stand-in.notes" || : ; rigControlThreadsEnd "$rigTmp" || : ; rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigWs="$rigTmp/ws"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills"
rigOwnerBoardReady
mkdir -p \
	"$rigWs/.local/.agents" "$rigTmp/bin"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "could not install the fake curl"
## The rig's ps answers the whole-host listing from the rig's own list of its live stand-ins; ppid reads go to the real ps.
rigRealTool ps "$rigTmp/bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/review-flow-check.ps.stub.sh" "$rigTmp/bin/ps" && chmod +x "$rigTmp/bin/ps" || rigRefuse "could not install the fake ps"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_NORMAL=claude-native\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=claude-native\n' > "$rigWs/.local/.agents/preset-claude-native.agent.env"
for rigMember in magic-coordinator keeper-myx magic-tester ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/review-flow-check.console.stub.sh" "$rigWs/DistroAgentsConsole.sh" && chmod +x "$rigWs/DistroAgentsConsole.sh" || rigRefuse "could not install the fake console"
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One command in the rig, guarded to its own trees; extra NAME=value words in rigEnv; output into <result>, rc into <result>.rc.
rigEnv=()
rigRun(){ ## result file, command...
	local runOut="$1" runRc=0 ; shift
	: > "$rigTmp/calls" ; : > "$rigTmp/bodies"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigTmp" "${rigEnv[@]+"${rigEnv[@]}"}" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec "$@"
		' rig "$@" > "$runOut" 2>&1 || runRc=$?
	printf '%s' "$runRc" > "$runOut.rc"
}
rigOp(){ ## result file, DistroAgentsTools.fn.sh args...
	local opOut="$1" ; shift
	rigRun "$opOut" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@"
}
rigTool(){ ## result file, tool name, arguments JSON -- one served harness tool call
	printf '%s\n' "$3" > "$rigTmp/tool.args"
	rigRun "$1" bash -c 'exec bash "$0" --intern-tool "$1" < "$2"' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh "$2" "$rigTmp/tool.args"
}
rigItem(){ ## state, item stem, spawn-id or empty, extra frontmatter lines (may be empty) -- reviewed by magic-coordinator where those lines name no reviewer
	local itemReviewer="review-by: magic-coordinator
"
	case "${4:-}" in *review-by:*) itemReviewer="" ;; esac
	## An item written straight into review carries the stamp every move into review writes, set before its reads, so they fall inside its cycle.
	local itemCycle=""
	[ "$1" != review ] || case "${4:-}" in *review-since-epoch:*) ;; *) itemCycle="review-since-epoch: 1700000000
" ;; esac
	## An accept needs the item's reads on record, so every item here carries them.
	printf -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-started\n%s%s%s%s---\n\n# rig dispatch\n\n## Decisions\n<!-- decisions-of: %s -->\n\n- 2026-01-01T00:00Z magic-coordinator review: conventions: magic-librarian:rig-conventions\n- 2026-01-01T00:00Z magic-coordinator review: code: magic-tester:rig-code\n' "${3:+spawn-id: $3
}" "$itemReviewer" "$itemCycle" "${4:-}" "${2%.md}" | rigOwnerBoardPut "$1" "$2.md"
}
rigRecord(){ ## spawn-id, status, session-thread or empty, item stem or empty, folder (default: spawn-id), extra lines; rigRecordParent, rigRecordOwner, rigRecordHost override
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: %s\ntracking-name: %s\nhost: %s\nowner: %s\nstatus: %s\n%s%s%s---\n' \
		"$1" "$1" "${rigRecordParent:-none}" "${5:-$1}" "${rigRecordHost:-$rigHost}" "${rigRecordOwner:-keeper-myx}" "$2" "${3:+session-thread: $3
}" "${4:+spawns: $4
}" "${6:-}" | rigOwnerStore AgentsSpawnRecordWrite "$1" "${5:-$1}" || rigRefuse "no spawn record: $1"
}
## Stand-ins are noted in a file of their own: the live list is cleared between sections, and the trap must still reach them.
rigLive(){ ## spawn-id -- a stand-in process, in the rig's process list under its own pid, running as the spawn id
	bash -c 'sleep 300 ; :' "$1" > /dev/null 2>&1 < /dev/null &
	## The run is ended by pid alone, which leaves its sleep behind: the sleep is noted too, so the trap reaches it.
	for rigStandTry in 1 2 3 4 5 6 7 8 9 10 ; do
		rigStandKid="$( PATH="$rigProcPath" ps -A -o pid=,ppid=,comm= | PATH="$rigProcPath" awk -v standPid="$!" '$2 == standPid && $3 ~ /sleep$/ { print $1 ; }' )"
		[ -z "$rigStandKid" ] || break
		sleep 0.1
	done
	rigLivePids="$rigLivePids $! $rigStandKid" ; rigProcNote "$!" $rigStandKid ; rigProcNoteFile "$rigTmp/stand-in.notes" "$!" $rigStandKid
	printf '%s rig-run --session-id %s\n' "$!" "$1" >> "$rigTmp/ps.list"
	disown "$!" 2> /dev/null || :
}
rigTranscript(){ ## spawn-id -- the transcript pointer every writer resolves
	( rigOwnerStoreFns && . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionTranscriptLife.decl.include && AgentsToolsSessionTranscriptLifeStart "$1" "$rigData" "tr-$1.log" keeper-myx )
	[ -s "$rigData/tr-$1.log" ] || rigRefuse "no transcript was opened for $1"
}
rigLoc(){ ## item stem -- the board state holding it, or not-found
	local stateDir
	for stateDir in "$rigData"/board/*/ ; do
		[ ! -f "$stateDir$1.md" ] || { stateDir="${stateDir%/}" ; printf '%s\n' "${stateDir##*/}" ; return 0 ; }
	done
	printf 'not-found'
}
rigDecisions(){ ## item path, pattern -- matching Decisions lines
	LC_ALL=C grep -c -E "^- [0-9TZ:-]+ [a-z-]+ $2" "$1" 2> /dev/null || :
}
rigPosts(){ grep -c '^chat.postMessage ' "$rigTmp/calls" 2> /dev/null || : ; }
## Whether a session's chat holds a text, 1 or 0: a message to its thread is recorded there first.
rigChatHolds(){ ## session id, text
	[ -f "$rigWs/.local/agents/sessions/$1/session.chat" ] && grep -q -F -- "$2" "$rigWs/.local/agents/sessions/$1/session.chat" && printf 1 || printf 0
}
rigWaitFor(){ ## seconds, test command...
	local waitLeft="$1" ; shift
	while ! "$@" && [ "$waitLeft" -gt 0 ] ; do sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
}

printf '%s ' "$( date +%s )" ; echo "-- 1. a served PostHandback: running -> review, Decisions handback, transcript REVIEW --"
rigRecord rig-par-1 spawn-started CPAR00001:1700000000.000100 "" rig-par-1
## The parent runs: the session it founded has its executor there to take the handback.
rigLive rig-par-1
rigRecordParent=rig-par-1 rigRecord rig-child-1 spawn-started "" dispatch-20261008T1200Z-hb rig-child-1 'parent-session-id: rig-par-1
'
rigItem running dispatch-20261008T1200Z-hb rig-child-1
rigTranscript rig-child-1
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-child-1 )
rigTool "$rigTmp/h1" PostHandback '{"outcome":"rig work done","task":"rig"}'
rigEnv=()
rigAssert "the handback is posted"                         "$( grep -c '^SENT_MESSAGE_TS=' "$rigTmp/h1" )" 1
rigAssert "control: a post is seen in the rig's call log"    "$( [ "$( rigPosts )" -gt 0 ] && printf seen || printf none )" seen
rigAssert "into the parent session thread"                 "$( grep -c '"channel": *"CPAR00001"' "$rigTmp/bodies" )" 1
rigAssert "the item moved running -> review"               "$( rigLoc dispatch-20261008T1200Z-hb )" review
rigAssert "its review-reason is handback"                  "$( grep -c -x 'review-reason: handback' "$rigData/board/review/dispatch-20261008T1200Z-hb.md" )" 1
rigAssert "one Decisions handback line"                    "$( rigDecisions "$rigData/board/review/dispatch-20261008T1200Z-hb.md" 'handback: handback: rig work done' )" 1
rigAssert "one transcript REVIEW line"                     "$( grep -c ' REVIEW item=dispatch-20261008T1200Z-hb kind=handback ' "$rigData/tr-rig-child-1.log" )" 1

printf '%s ' "$( date +%s )" ; echo "-- 1p. a printback handback, with no message ts, still moves its review item --"
rigRecord rig-par-pb spawn-started "" rig-par-pb
rigOwnerSessionFolder rig-par-pb
printf 'none\n' > "$rigWs/.local/agents/sessions/rig-par-pb/root-session.kind"
rigLive rig-par-pb
rigRecordParent=rig-par-pb rigRecord rig-child-pb spawn-started "" dispatch-20261008T1200Z-hp rig-child-pb 'parent-session-id: rig-par-pb
'
rigRecordParent=
rigOwnerSessionFolder rig-child-pb
printf 'none\n' > "$rigWs/.local/agents/sessions/rig-child-pb/root-session.kind"
rigItem running dispatch-20261008T1200Z-hp rig-child-pb
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-child-pb )
rigTool "$rigTmp/h1p" PostHandback '{"outcome":"printback work done","task":"rig"}'
rigEnv=()
rigAssert "the handback is sent on the printback channel"     "$( grep -c -F "Sent to printback:rig-par-pb" "$rigTmp/h1p" )" 1
rigAssert "the printback handback is served"                "$( grep -c '^ERROR' "$rigTmp/h1p" )" 0
rigAssert "the item moved running -> review"               "$( rigLoc dispatch-20261008T1200Z-hp )" review
rigAssert "Decisions records the handback"                 "$( rigDecisions "$rigData/board/review/dispatch-20261008T1200Z-hp.md" 'handback: handback: printback work done' )" 1
rigAssert "no Slack post is made for the printback handback" "$( rigPosts )" 0

printf '%s ' "$( date +%s )" ; echo "-- 1b. a handback delivered to an inbox (no Slack DM) moves the item too; a failed delivery moves nothing --"
rigRecord rig-child-ib spawn-started "" dispatch-20261008T1200Z-ib rig-child-ib
rigItem running dispatch-20261008T1200Z-ib rig-child-ib
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-child-ib )
rigTool "$rigTmp/h1b" PostHandback '{"outcome":"inbox work done"}'
rigEnv=()
## A HANDBACK GOES WHERE ITS RUN REPORTS TO, set by the tooling: the handback takes no to.
rigAssert "the handback goes to the inbox of the member the run reports to" "$( grep -c '^Sent to the inbox of magic-coordinator as inquiry-' "$rigTmp/h1b" ):$( set -- "$rigData/inboxes/magic-coordinator/incoming"/inquiry-*.md ; [ -e "$1" ] || shift ; echo "$#" )" 1:1
rigAssert "the item moved running -> review"               "$( rigLoc dispatch-20261008T1200Z-ib )" review
rigAssert "one Decisions handback line"                    "$( rigDecisions "$rigData/board/review/dispatch-20261008T1200Z-ib.md" 'handback: handback: inbox work done' )" 1
rigRecord rig-child-nf spawn-started "" dispatch-20261008T1200Z-nf rig-child-nf
rigItem running dispatch-20261008T1200Z-nf rig-child-nf
## The inbox refused: a file where its folder goes. The folder 1b delivered into is set aside meanwhile, and put back after.
rigRefusedInbox="$rigData/inboxes/magic-coordinator"
{ [ ! -d "$rigRefusedInbox" ] || mv "$rigRefusedInbox" "$rigRefusedInbox.kept" ; } && : > "$rigRefusedInbox"
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-child-nf )
rigTool "$rigTmp/h1c" PostHandback '{"outcome":"never delivered"}'
rigEnv=()
rm -f "$rigRefusedInbox"
[ ! -d "$rigRefusedInbox.kept" ] || mv "$rigRefusedInbox.kept" "$rigRefusedInbox"
rigAssert "a refused inbox delivers nothing"               "$( grep -c '^ERROR: magic-coordinator has no Slack DM channel, and its inbox refused the hand-off' "$rigTmp/h1c" )" 1
rigAssert "and moves nothing"                              "$( rigLoc dispatch-20261008T1200Z-nf ):$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-nf.md" 'handback:' )" running:0
## A run that reports into its parent's session thread (as in 1), whose Slack send fails.
rigRecordParent=rig-par-1 rigRecord rig-child-sf spawn-started "" dispatch-20261008T1200Z-sf rig-child-sf 'parent-session-id: rig-par-1
'
rigItem running dispatch-20261008T1200Z-sf rig-child-sf
printf '7\n7\n7\n7\n7\n7\n' > "$rigTmp/post-exits"
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-child-sf )
rigTool "$rigTmp/h1d" PostHandback '{"outcome":"never posted"}'
rigEnv=()
rm -f "$rigTmp/post-exits"
rigAssert "a failed Slack send moves nothing"              "$( LC_ALL=C grep -c '^The send failed (rc=[0-9]*) and nothing was posted\.' "$rigTmp/h1d" ):$( LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/board/AgentsReviewFlowSendFailedAfter.awk" "$rigTmp/h1d" ):$( rigLoc dispatch-20261008T1200Z-sf ):$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-sf.md" 'handback:' )" 1:ERROR::running:0

printf '%s ' "$( date +%s )" ; echo "-- 1c. a rejected verify is re-armed to its build routine --"
rigItem review dispatch-20261008T1200Z-rejv "" 'handler-routine: magic-coordinator.verify.routine.md
'
printf 'the verify failed\nfix it' | rigOp "$rigTmp/v4b" --reject-review --team-member magic-coordinator dispatch-20261008T1200Z-rejv --from-stdin
rigAssert "the op succeeds"                                "$( < "$rigTmp/v4b.rc" )" 0
rigAssert "the item is pending"                            "$( rigLoc dispatch-20261008T1200Z-rejv )" pending
rigAssert "its verify handler is gone, so the build routine runs next" "$( grep -c -x 'handler-routine: magic-coordinator.verify.routine.md' "$rigData/board/pending/dispatch-20261008T1200Z-rejv.md" )" 0

printf '%s ' "$( date +%s )" ; echo "-- 2. a review request (a member or the human): running -> review with its reason --"
rigItem running dispatch-20261008T1200Z-rq ""
rigOp "$rigTmp/q0" --request-review --team-member magic-tester dispatch-20261008T1200Z-rq --reason "not mine"
rigAssert "a member that is neither owner nor spawner is refused" "$( < "$rigTmp/q0.rc" ):$( rigLoc dispatch-20261008T1200Z-rq ):$( grep -c 'neither the owner of' "$rigTmp/q0" )" 1:running:1
rigEnv=( MDAT_SPAWN_AGENT=magic-tester )
rigOp "$rigTmp/q0s" --request-review --team-member keeper-myx dispatch-20261008T1200Z-rq --reason "as the owner"
rigEnv=()
rigAssert "a session naming the owner is refused"          "$( < "$rigTmp/q0s.rc" ):$( rigLoc dispatch-20261008T1200Z-rq ):$( grep -c 'this session acts as magic-tester' "$rigTmp/q0s" )" 1:running:1
rigOp "$rigTmp/q1" --request-review --team-member keeper-myx dispatch-20261008T1200Z-rq --reason "looks finished"
rigAssert "the op succeeds"                                "$( < "$rigTmp/q1.rc" )" 0
rigAssert "the item is in review"                          "$( rigLoc dispatch-20261008T1200Z-rq )" review
rigAssert "the reason is review-requested"                 "$( grep -c -x 'review-reason: review-requested' "$rigData/board/review/dispatch-20261008T1200Z-rq.md" )" 1
rigAssert "Decisions names who asked and why"              "$( rigDecisions "$rigData/board/review/dispatch-20261008T1200Z-rq.md" 'review: review-requested: by keeper-myx: looks finished' )" 1
rigItem running dispatch-20261008T1200Z-rqp rig-child-rqp
rigRecordParent=rig-par-rq rigRecord rig-child-rqp spawn-succeeded "" dispatch-20261008T1200Z-rqp
rigRecordOwner=magic-tester rigRecord rig-par-rq spawn-succeeded "" ""
rigEnv=( MDAT_SPAWN_AGENT=magic-tester MDAT_SPAWN_SESSION_ID=rig-par-rq )
rigOp "$rigTmp/q1p" --request-review --team-member magic-tester dispatch-20261008T1200Z-rqp --reason "my child is done"
rigEnv=()
rigAssert "the session that spawned it asks too"           "$( < "$rigTmp/q1p.rc" ):$( rigLoc dispatch-20261008T1200Z-rqp )" 0:review
rigOp "$rigTmp/q2" --request-review --team-member keeper-myx dispatch-20261008T1200Z-rq --reason "again"
rigAssert "a second request moves nothing out of review"   "$( grep -c 'is in review; only a running item, or the handback of a blocked item, enters review' "$rigTmp/q2" ):$( rigLoc dispatch-20261008T1200Z-rq )" 1:review

printf '%s ' "$( date +%s )" ; echo "-- 3. the close fix: only a running item moves; review, processed and pending stay --"
for rigState in review processed pending ; do
	rigItem "$rigState" "dispatch-20261008T1200Z-close-$rigState" ""
	rigRun "$rigTmp/c-$rigState" bash -c '. "$1" ; . "$2" ; . "$3" ; AgentsToolsSpawnProxyClose "$4" "" 0 rig.log succeeded running review' \
		rig "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SpawnProxyClose.decl.include "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.BareName.decl.include "dispatch-20261008T1200Z-close-$rigState.md"
	rigAssert "an item in $rigState stays in $rigState"    "$( rigLoc "dispatch-20261008T1200Z-close-$rigState" )" "$rigState"
done
rigAssert "the review item gets its Result in place"       "$( grep -c '^## Result' "$rigData/board/review/dispatch-20261008T1200Z-close-review.md" )" 1
rigAssert "the processed item is left untouched"           "$( grep -c '^## Result' "$rigData/board/processed/dispatch-20261008T1200Z-close-processed.md" )" 0
rigItem running dispatch-20261008T1200Z-close-running ""
rigRun "$rigTmp/c-running" bash -c '. "$1" ; . "$2" ; . "$3" ; AgentsToolsSpawnProxyClose "$4" "" 0 rig.log succeeded running review' \
	rig "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SpawnProxyClose.decl.include "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.BareName.decl.include dispatch-20261008T1200Z-close-running.md
rigAssert "a running one moves to review"                  "$( rigLoc dispatch-20261008T1200Z-close-running )" review
rigAssert "as ended-without-handback, in Decisions"        "$( rigDecisions "$rigData/board/review/dispatch-20261008T1200Z-close-running.md" 'review: ended-without-handback' )" 1

printf '%s ' "$( date +%s )" ; echo "-- 4. a child ended with no handback (async spawn): running -> review, ended-without-handback --"
rigEnv=( MDAT_SPAWN_SESSION_ID=rig-par-1 )
rigRun "$rigTmp/p4" bash -c 'printf "rig brief" | bash "$0" --intern-op-agent-spawn-proxy keeper-myx --dispatch-doc:create' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigEnv=()
rigItem4="$( sed -n '/^DISPATCH_ITEM=/{s///p;q;}' "$rigTmp/p4" )" ; rigItem4="${rigItem4%.md}"
rigAssert "the spawn starts"                               "$( grep -c '^STATUS=started$' "$rigTmp/p4" )" 1
## What is asserted below, not only the move: its Decisions and transcript lines land after it.
rigSettled4(){
	local settledSpawn
	[ -f "$rigData/board/review/$rigItem4.md" ] || return 1
	[ "$( rigDecisions "$rigData/board/review/$rigItem4.md" 'review: ended-without-handback' )" -ge 1 ] 2> /dev/null || return 1
	settledSpawn="$( sed -n '/^spawn-id: /{s///p;q;}' "$rigData/board/review/$rigItem4.md" )"
	[ -n "$settledSpawn" ] && LC_ALL=C grep -q " REVIEW item=$rigItem4 kind=review " "$rigData"/audit/*/session-*"${settledSpawn:0:8}"*.log 2> /dev/null
}
rigWaitFor 40 rigSettled4
rigAssert "its item lands in review once the child ends"   "$( rigLoc "$rigItem4" )" review
rigAssert "review-reason ended-without-handback"           "$( grep -c -x 'review-reason: ended-without-handback' "$rigData/board/review/$rigItem4.md" )" 1
rigAssert "Decisions records it"                           "$( rigDecisions "$rigData/board/review/$rigItem4.md" 'review: ended-without-handback' )" 1
rigSpawn4="$( sed -n '/^spawn-id: /{s///p;q;}' "$rigData/board/review/$rigItem4.md" )"
rigAssert "and its transcript does"                        "$( LC_ALL=C grep -h -c " REVIEW item=$rigItem4 kind=review " "$rigData"/audit/*/session-*"${rigSpawn4:0:8}"*.log 2> /dev/null | sed -n 1p )" 1
rigAssert "its record names the parent's own thread"       "$( grep -h -c -x 'parent-thread: CPAR00001:1700000000.000100' "$rigWs/.local/agents/spawned"/*/"$rigSpawn4.spawn.md" )" 1

printf '%s ' "$( date +%s )" ; echo "-- 5. a --wait pass ended, its parent with no thread: review as wait-pass-ended, and where its handback goes --"
rigRecord rig-par-nothread spawn-started "" "" rig-par-nothread
rigRecordOwner=magic-coordinator rigRecord rig-coord-1 spawn-started CCOORD001:1700000000.000200 "" rig-coord-1
rigEnv=( MDAT_SPAWN_SESSION_ID=rig-par-nothread )
rigRun "$rigTmp/p5" bash -c 'printf "rig brief" | bash "$0" --intern-op-agent-spawn-proxy keeper-myx --dispatch-doc:create --wait' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigEnv=()
rigItem5="$( sed -n '/^DISPATCH_ITEM=/{s///p;q;}' "$rigTmp/p5" )" ; rigItem5="${rigItem5%.md}"
rigAssert "the item is in review"                          "$( rigLoc "$rigItem5" )" review
rigAssert "review-reason wait-pass-ended"                  "$( grep -c -x 'review-reason: wait-pass-ended' "$rigData/board/review/$rigItem5.md" )" 1
## The child's spawn opened its parent's session thread, so the handback goes there and to no other session.
rigThread5="" ; IFS= read -r rigThread5 2> /dev/null < "$rigWs/.local/agents/sessions/rig-par-nothread/session.thread" || :
rigAssert "the child's parent-thread is the session thread its spawn opened for its parent's session" \
	"$( [ -n "$rigThread5" ] && printf opened || printf none ):$( grep -h -c -x "parent-thread: ${rigThread5:-none}" "$rigWs/.local/agents/spawned"/*/"$( sed -n '/^spawn-id: /{s///p;q;}' "$rigData/board/review/$rigItem5.md" ).spawn.md" )" "opened:1"
## Only a parent session with no thread leaves the handback to magic-coordinator: this child starts its own session.
rigRecord rig-par-nothread-b spawn-started "" "" rig-par-nothread-b
rigEnv=( MDAT_SPAWN_SESSION_ID=rig-par-nothread-b )
rigRun "$rigTmp/p5b" bash -c 'printf "rig brief" | bash "$0" --intern-op-agent-spawn-proxy keeper-myx --dispatch-doc:create --wait --session-new' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigEnv=()
rigAssert "a child in a session of its own, its parent's session with no thread: the parent-thread is magic-coordinator's" \
	"$( [ -e "$rigWs/.local/agents/sessions/rig-par-nothread-b/session.thread" ] && printf opened || printf none ):$( grep -h -c -x 'parent-thread: CCOORD001:1700000000.000200' "$rigWs/.local/agents/spawned"/*/"$( sed -n '/^spawn-id: /{s///p;q;}' "$rigData/board/review/$( sed -n '/^DISPATCH_ITEM=/{s/^[^=]*=//;s/\.md$//;p;q;}' "$rigTmp/p5b" ).md" 2> /dev/null ).spawn.md" 2> /dev/null )" "none:1"
## The child's handback to session-parent now has somewhere to go.
rigItem running dispatch-20261008T1200Z-fb rig-child-fb
rigLive rig-par-nothread
rigRecordParent=rig-par-nothread rigRecord rig-child-fb spawn-started "" dispatch-20261008T1200Z-fb rig-child-fb 'parent-thread: CCOORD001:1700000000.000200
parent-session-id: rig-par-nothread
'
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-child-fb )
rigTool "$rigTmp/h5" PostHandback '{"outcome":"fallback done"}'
rigEnv=()
## The parent session has a thread by now, and the handback goes there, not to the parent-thread the spawn kept.
rigFbThread="" ; IFS= read -r rigFbThread 2> /dev/null < "$rigWs/.local/agents/sessions/rig-par-nothread/session.thread" || :
rigAssert "the handback posts, no thread error, in the thread its parent session has"            "$( grep -c 'has no recorded thread' "$rigTmp/h5" ):$( [ -n "$rigFbThread" ] && LC_ALL=C grep -c "\"channel\": *\"${rigFbThread%%:*}\"" "$rigTmp/bodies" )" 0:1
rigAssert "and its item enters review"                     "$( rigLoc dispatch-20261008T1200Z-fb )" review

printf '%s ' "$( date +%s )" ; echo "-- 6. review-limit expiry: a served Wait at REVIEW_WAIT_LIMIT ends the session, recorded once --"
printf 'REVIEW_WAIT_LIMIT=1\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
sed 's/^review-since-epoch: .*/review-since-epoch: 1000/' "$rigData/board/review/dispatch-20261008T1200Z-hb.md" | rigOwnerBoardPut review dispatch-20261008T1200Z-hb.md
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-child-1 )
rigTool "$rigTmp/w1" Wait '{}'
## Each rig call empties the call log, so the dismissing Wait is counted before the next one.
rigPostsFirst="$( rigPosts )"
rigTool "$rigTmp/w2" Wait '{}'
rigEnv=()
rigAssert "the Wait returns DISMISSED"                     "$( grep -c -x 'WAIT-RESULT: DISMISSED' "$rigTmp/w1" )" 1
rigAssert "naming review-wait-expired"                     "$( grep -c 'WAIT-DISMISSED-BY: tooling (review-wait-expired' "$rigTmp/w1" )" 1
rigAssert "no Slack post was made by either Wait"          "$rigPostsFirst:$( rigPosts )" 0:0
rigAssert "the item stays in review"                       "$( rigLoc dispatch-20261008T1200Z-hb )" review
rigAssert "one Decisions line, for two Waits"              "$( rigDecisions "$rigData/board/review/dispatch-20261008T1200Z-hb.md" 'dismissed: review-wait-expired' )" 1
rigAssert "a transcript ENDING line"                       "$( grep -c ' ENDING item=dispatch-20261008T1200Z-hb kind=dismissed ' "$rigData/tr-rig-child-1.log" )" 1
LC_ALL=C sed -i.bak '/^REVIEW_WAIT_LIMIT=/d' "$rigWs/.local/.agents/magic-team.agent.env" && rm -f "$rigWs/.local/.agents/magic-team.agent.env.bak"
rigRun "$rigTmp/w3" bash -c '. "$1" ; . "$2" ; AgentsToolsReviewFlowReviewWaitLeft rig-child-fb' rig "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.ReviewFlow.decl.include
rigAssert "under the default limit, time is left"       "$( LC_ALL=C grep -c -E '^3[56][0-9]{2}$' "$rigTmp/w3" )" 1

printf '%s ' "$( date +%s )" ; echo "-- 7. accept: -> processed, the child dismissed by the tooling's mark and its session chat, Decisions and transcript --"
rigLive rig-live-acc-$$
rigRecord rig-live-acc-$$ spawn-started CACC00001:1700000000.000300 dispatch-20261008T1200Z-acc
rigItem review dispatch-20261008T1200Z-acc rig-live-acc-$$
rigTranscript rig-live-acc-$$
sleep 1
rigOp "$rigTmp/v1" --accept-review --team-member magic-coordinator dispatch-20261008T1200Z-acc --summary "good work" --claim-checked "rig: the item was read"
rigAssert "the op succeeds"                                "$( < "$rigTmp/v1.rc" )" 0
rigAssert "the item is processed"                          "$( rigLoc dispatch-20261008T1200Z-acc )" processed
rigAssert "the child's dismissal is kept as the tooling's own mark, naming the member that dismissed it" "$( sed -n '1s/^magic-coordinator.*/1/p' "$rigWs/.local/agents/sessions/rig-live-acc-$$/dismissed" 2> /dev/null )" 1
rigAssert "and as a block in the child's session chat, addressed to it" "$( grep -c 'DISMISSED' "$rigWs/.local/agents/sessions/rig-live-acc-$$/session.chat" 2> /dev/null || : )" 1
rigAssert "and the thread carries none: a dismissal posts nothing" "$( rigPosts ):$( grep -c '"channel": *"CACC00001"' "$rigTmp/bodies" 2> /dev/null || : )" 0:0
rigAssert "Decisions: verdict accepted"                    "$( rigDecisions "$rigData/board/processed/dispatch-20261008T1200Z-acc.md" 'verdict: accepted: good work' )" 1
rigAssert "transcript: VERDICT"                            "$( LC_ALL=C grep -c " VERDICT item=dispatch-20261008T1200Z-acc kind=verdict " "$rigData/tr-rig-live-acc-$$.log" )" 1

printf '%s ' "$( date +%s )" ; echo "-- 8. return to a live child: -> running, the corrections delivered in its thread --"
rigLive rig-live-ret-$$
rigRecord rig-live-ret-$$ spawn-started CRET00001:1700000000.000400 dispatch-20261008T1200Z-ret
rigItem review dispatch-20261008T1200Z-ret rig-live-ret-$$ 'review-since-epoch: 1000
'
rigTranscript rig-live-ret-$$
sleep 1
rigOp "$rigTmp/v2" --return-review --team-member magic-coordinator dispatch-20261008T1200Z-ret --message "fix the rig widget"
rigAssert "the op succeeds"                                "$( < "$rigTmp/v2.rc" )" 0
rigAssert "the item is running again"                      "$( rigLoc dispatch-20261008T1200Z-ret )" running
rigAssert "review-since-epoch is cleared"                  "$( grep -c '^review-since-epoch:' "$rigData/board/running/dispatch-20261008T1200Z-ret.md" )" 0
rigAssert "the corrections are in the body"                "$( grep -c -x 'fix the rig widget' "$rigData/board/running/dispatch-20261008T1200Z-ret.md" )" 1
rigAssert "delivered in the child's thread, to the child"  "$( grep -c 'RETURN: delivered to keeper-myx in CRET00001' "$rigTmp/v2" ):$( grep -c 'RETURNED for corrections' "$rigTmp/bodies" )" 1:1
rigAssert "Decisions: verdict returned"                    "$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-ret.md" 'verdict: returned: fix the rig widget' )" 1
rigAssert "transcript: VERDICT"                            "$( LC_ALL=C grep -c " VERDICT item=dispatch-20261008T1200Z-ret " "$rigData/tr-rig-live-ret-$$.log" )" 1
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-live-ret-$$ )
rigTool "$rigTmp/v2h" PostHandback '{"outcome":"fixed"}'
rigEnv=()
rigAssert "its next handback goes to review again"         "$( rigLoc dispatch-20261008T1200Z-ret )" review

printf '%s ' "$( date +%s )" ; echo "-- 9. return to an ended session: the same session restarted, with corrections and Decisions --"
## The run it replaces was brought into its caller's own session, rig-par-rst, whose thread is recorded for it.
rigRecord rig-ended-ret spawn-succeeded CEND00001:1700000000.000500 dispatch-20261008T1200Z-rst trk-rig-rst 'start-context: inline
parent-session-id: rig-par-rst
parent-member: magic-tester
'
( rigOwnerSessionThreadSet "rig-par-rst" CPRS00001:1700000000.000550 ) || rigRefuse "the session thread could not be recorded"
rigItem review dispatch-20261008T1200Z-rst rig-ended-ret
rigOp "$rigTmp/v3" --return-review --team-member magic-coordinator dispatch-20261008T1200Z-rst --message "redo the rig step"
rigAssert "the op succeeds"                                "$( < "$rigTmp/v3.rc" )" 0
rigAssert "it says it restarted the session"               "$( grep -c '^RETURN: restarted keeper-myx on dispatch-20261008T1200Z-rst' "$rigTmp/v3" )" 1
## A restart keeps the session, so the new run is written to the session's own record, <session id>.spawn.md.
rigNewRecord="$rigWs/.local/agents/spawned/trk-rig-rst/rig-ended-ret.spawn.md"
rigAssert "a new spawn joined the same sandbox"            "$( [ "$( sed -n 's/^spawn-id: //p' "$rigNewRecord" )" != rig-ended-ret ] && grep -c -x 'spawned-by: dispatch-20261008T1200Z-rst' "$rigNewRecord" )" 1
rigAssert "it carries the start context and the parent session of the run it replaces" \
	"$( awk '/^(start-context|parent-session-id): / { printf "%s ", $2 ; }' "$rigNewRecord" )" "inline rig-par-rst "
rigAssert "it names the run it replaces, whose seat in the session it takes over" "$( sed -n 's/^restarted-from: //p' "$rigNewRecord" )" rig-ended-ret
## The restarted run is known by its session's id: its console, its item and its handbacks carry that id, and the record's spawn-id is its own.
rigNewSpawn="$( sed -n 's/^session-id: //p' "$rigNewRecord" )"
rigWaitFor 20 test -s "$rigTmp/console-in.$rigNewSpawn"
rigAssert "its brief carries the corrections"              "$( grep -c -x 'redo the rig step' "$rigTmp/console-in.$rigNewSpawn" )" 1
rigAssert "and the item's Decisions first"                 "$( grep -c '^### Decisions (from dispatch-20261008T1200Z-rst)' "$rigTmp/console-in.$rigNewSpawn" )" 1
rigAssert "the item names the new spawn"                   "$( LC_ALL=C grep -h -c -x "spawn-id: $rigNewSpawn" "$rigData"/board/*/dispatch-20261008T1200Z-rst.md )" 1
rigWaitFor 40 test -f "$rigData/board/review/dispatch-20261008T1200Z-rst.md"
rigAssert "it ends with no handback, so back to review"    "$( rigLoc dispatch-20261008T1200Z-rst )" review
: > "$rigTmp/calls" ; : > "$rigTmp/bodies"
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID="$rigNewSpawn" )
rigTool "$rigTmp/v3h" PostHandback '{"outcome":"redone"}'
rigEnv=()
## Only the handback is counted: the replaced run's end notice may land in the same thread.
rigAssert "its handback reaches the thread of the session that started the run it replaces" \
	"$( grep -c 'no recorded parent session' "$rigTmp/v3h" ):$( awk '/"channel": *"CPRS00001"/ && index( $0, "redone" ) { hitCount++ ; } END { printf "%d", hitCount ; }' "$rigTmp/bodies" )" 0:1

printf '%s ' "$( date +%s )" ; echo "-- 9a. a run whose own record names no thread is restarted into the thread its session records --"
## The run founded its session alone, so the thread is on the session's record; a restart joins it under the same session id.
rigRecord rig-par-nth spawn-succeeded "" dispatch-20261008T1200Z-nth trk-rig-nth 'start-context: inline
'
( rigOwnerSessionThreadSet rig-par-nth CTHR00001:1700000000.000580 ) || rigRefuse "the session's thread could not be recorded"
rigItem review dispatch-20261008T1200Z-nth rig-par-nth
rigNthBefore="$( sed -n 's/^spawn-id: //p' "$rigWs/.local/agents/spawned/trk-rig-nth/rig-par-nth.spawn.md" )"
rigOp "$rigTmp/v3nth" --return-review --team-member magic-coordinator dispatch-20261008T1200Z-nth --message "redo the rig step"
rigAssert "the op succeeds"                                "$( < "$rigTmp/v3nth.rc" )" 0
## A restart keeps the session, so it writes the session's own record: the spawn id inside names the new run.
rigAssert "the restart writes the session's own record, a new run id on the same session" \
	"$( sed -n 's/^session-id: //p' "$rigWs/.local/agents/spawned/trk-rig-nth/rig-par-nth.spawn.md" ):$( [ "$( sed -n 's/^spawn-id: //p' "$rigWs/.local/agents/spawned/trk-rig-nth/rig-par-nth.spawn.md" )" != "$rigNthBefore" ] && printf new-run || printf same-run )" "rig-par-nth:new-run"
rigAssert "and carries the thread the session records, not one of its own" \
	"$( grep -c -x 'session-thread: CTHR00001:1700000000.000580' "$rigWs/.local/agents/spawned/trk-rig-nth/rig-par-nth.spawn.md" )" 1
rigAssert "so no thread is opened for it in the team channel" "$( grep -c '"channel": *"CRIG00001"' "$rigTmp/bodies" )" 0

## The field a run's route is kept under is declared by the module that reads it, AgentsTools.RunRoute.decl.include.
rigReportsTo="$( sed -n 's/^agentsRunRouteField="\(.*\)"$/\1/p' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.RunRoute.decl.include )"
[ -n "$rigReportsTo" ] || rigRefuse "the package names no field for where a run reports to (agentsRunRouteField)"
printf '%s ' "$( date +%s )" ; echo "-- 9d. return to an ended run that had no parent session, made from inside another session: it has none again --"
rigRecord rig-ended-np spawn-succeeded CENP00001:1700000000.000570 dispatch-20261008T1200Z-np trk-rig-np 'start-context: spawned
'
rigItem review dispatch-20261008T1200Z-np rig-ended-np
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator MDAT_SPAWN_SESSION_ID=rig-reviewer-np MDAT_SESSION_ID=rig-reviewer-np-session )
rigOp "$rigTmp/v3np" --return-review --team-member magic-coordinator dispatch-20261008T1200Z-np --message "redo it once more"
rigEnv=()
rigNewRecord="$rigWs/.local/agents/spawned/trk-rig-np/rig-ended-np.spawn.md"
rigAssert "restarted with no parent session and no address, whoever returned it" \
	"$( < "$rigTmp/v3np.rc" ):$( [ "$( sed -n 's/^spawn-id: //p' "$rigNewRecord" )" != rig-ended-np ] && grep -c -e '^parent-session-id: ' -e "^$rigReportsTo: " "$rigNewRecord" )" "0:0"
rigWaitFor 40 test -f "$rigData/board/review/dispatch-20261008T1200Z-np.md"
rigWaitFor 20 sh -c '! grep -q "^status: spawn-started" "$0"' "$rigNewRecord"

printf '%s ' "$( date +%s )" ; echo "-- 9c. a matter with no recorded address falls to a live magic-coordinator of the session, never back to that coordinator --"
rigRunRecord(){ ## spawn-id, member, session-id
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: %s\nhost: %s\nowner: %s\nstatus: spawn-started\nsession-thread: CSES9C001:1700000000.000900\n---\n' "$3" "$1" "$1" "$rigHost" "$2" | rigOwnerStore AgentsSpawnRecordWrite "$1" "$1" || rigRefuse "no spawn record: $1"
}
rigLive rig-coord-9c-$$ ; rigRunRecord rig-coord-9c-$$ magic-coordinator rig-sess-9c-$$
rigLive rig-help-9c-$$ ; rigRunRecord rig-help-9c-$$ keeper-myx rig-sess-9c-$$
## The human-owner's identity record, which an ask of him is addressed by.
mkdir -p "$rigWs/.local/agents/members/human-owner" && printf -- '---\nname: human-owner\nstatus: reference-only\n---\n' > "$rigWs/.local/agents/members/human-owner/SKILL.md"
( rigOwnerSessionThreadSet "rig-sess-9c-$$" CSES9C001:1700000000.000900 ) || rigRefuse "the session thread could not be recorded"
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-help-9c-$$ MDAT_SESSION_ID=rig-sess-9c-$$ MDAT_SESSION_THREAD=CSES9C001:1700000000.000900 )
rigTool "$rigTmp/q9c" AskQuestion '{"question":"Which way first?","wait":false}'
rigEnv=()
## Only the question is counted: the end notice of the restarted run before may land here too.
rigAssert "a member's question with no target goes to the session's live magic-coordinator, in the session thread" \
	"$( grep -c '^ASK-RESULT: POSTED' "$rigTmp/q9c" ):$( awk '/"channel": *"CSES9C001"/ && index( $0, "Which way first?" ) { hitCount++ ; } END { printf "%d", hitCount ; }' "$rigTmp/bodies" ):$( awk '/"channel": *"URIGOWNER"/ && index( $0, "Which way first?" ) { hitCount++ ; } END { printf "%d", hitCount ; }' "$rigTmp/bodies" )" "1:1:0"
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator MDAT_SPAWN_SESSION_ID=rig-coord-9c-$$ MDAT_SESSION_ID=rig-sess-9c-$$ MDAT_SESSION_THREAD=CSES9C001:1700000000.000900 )
rigTool "$rigTmp/q9c2" AskQuestion '{"level":"scope","question":"Which way first?","wait":false}'
rigEnv=()
rigAssert "the coordinator's own question with no recorded address: up to the human-owner, never back to itself" \
	"$( grep -c '^ASK-RESULT: POSTED' "$rigTmp/q9c2" ):$( grep -c '"channel": *"URIGOWNER"' "$rigTmp/bodies" ):$( grep -c '"channel": *"CSES9C001"' "$rigTmp/bodies" )" "1:1:0"

printf '%s ' "$( date +%s )" ; echo "-- 9e. where no address is recorded: the initiator, where it runs in the session; else its executor; else a live magic-coordinator; else the human-owner --"
rigRun9e(){ ## spawn-id, member, session-id, status, more lines
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: %s\nhost: %s\nowner: %s\nstatus: %s\nsession-thread: CSES9E001:1700000000.000910\n%s---\n' "$3" "$1" "$1" "$rigHost" "$2" "$4" "${5:-}" | rigOwnerStore AgentsSpawnRecordWrite "$1" "$1" || rigRefuse "no spawn record: $1"
}
rigAsk9e(){ ## result file -- the child's question with no target, wait:false
	rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-kid-9e-$$ MDAT_SESSION_ID=rig-sess-9e-$$ MDAT_SESSION_THREAD=CSES9E001:1700000000.000910 )
	rigTool "$1" AskQuestion "{\"level\":\"scope\",\"question\":\"Which way first, for ${1##*/}?\",\"wait\":false}"
	rigEnv=()
}
rigAskedOf9e(){ ## result file -- where it was asked and of whom: the session thread and its addressee, or the human-owner
	if grep -q '"channel": *"URIGOWNER"' "$rigTmp/bodies" ; then printf 'human-owner' ; return 0 ; fi
	grep -q '"channel": *"CSES9E001"' "$rigTmp/bodies" || { printf 'nowhere' ; return 0 ; }
	for rigWho in magic-tester magic-architect magic-coordinator ; do grep -q -F -- "_${rigWho}_" "$rigTmp/bodies" && { printf 'session:%s' "$rigWho" ; return 0 ; } ; done
	printf 'session:nobody'
}
## The session: founded by magic-architect, its executor; the child brought in by magic-tester, its initiator.
for rigWho in magic-architect human-owner ; do
	[ -d "$rigWs/.local/agents/members/$rigWho" ] || { mkdir -p "$rigWs/.local/agents/members/$rigWho" && printf -- '---\nname: %s\n---\n' "$rigWho" > "$rigWs/.local/agents/members/$rigWho/SKILL.md" ; }
done
rigRun9e rig-sess-9e-$$ magic-architect rig-sess-9e-$$ spawn-started
rigRun9e rig-init-9e-$$ magic-tester rig-sess-9e-$$ spawn-started
rigRun9e rig-kid-9e-$$ keeper-myx rig-sess-9e-$$ spawn-started 'parent-session-id: rig-sess-9e-'"$$"'
parent-member: magic-tester
'
( rigOwnerSessionThreadSet "rig-sess-9e-$$" CSES9E001:1700000000.000910 ) || rigRefuse "the session thread could not be recorded"
rigLive rig-sess-9e-$$ ; rigLive rig-init-9e-$$
rigAsk9e "$rigTmp/q9e1"
rigAssert "the initiator runs there: asked in the session thread, of it" "$( rigAskedOf9e )" "session:magic-tester"
## The initiator's run has ended, the executor's still runs.
LC_ALL=C sed -i.bak "/ rig-init-9e-$$\$/d" "$rigTmp/ps.list" && rm -f "$rigTmp/ps.list.bak"
rigAsk9e "$rigTmp/q9e2"
rigAssert "the initiator is gone: its session's executor takes it" "$( rigAskedOf9e )" "session:magic-architect"
## Neither runs; a magic-coordinator does, in that session.
LC_ALL=C sed -i.bak "/ rig-sess-9e-$$\$/d" "$rigTmp/ps.list" && rm -f "$rigTmp/ps.list.bak"
rigRun9e rig-coord-9e-$$ magic-coordinator rig-sess-9e-$$ spawn-started ; rigLive rig-coord-9e-$$
rigAsk9e "$rigTmp/q9e3"
rigAssert "neither runs: the live magic-coordinator of the session takes it" "$( rigAskedOf9e )" "session:magic-coordinator"
## Nobody runs there.
LC_ALL=C sed -i.bak "/ rig-coord-9e-$$\$/d" "$rigTmp/ps.list" && rm -f "$rigTmp/ps.list.bak"
rigAsk9e "$rigTmp/q9e4"
rigAssert "nobody runs there: the human-owner" "$( rigAskedOf9e )" "human-owner"

printf '%s ' "$( date +%s )" ; echo "-- 9f. a run that reports to no one: its handback is its report, in its own thread, moves nothing to review, and ends it --"
rigRecord rig-none-9f-$$ spawn-started CNON9F001:1700000000.000920 dispatch-20261008T1200Z-9f "" "$rigReportsTo: none
"
## Its item names no reviewer.
printf -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-started\nspawn-id: rig-none-9f-%s\n---\n\n# rig dispatch\n' "$$" | rigOwnerBoardPut running dispatch-20261008T1200Z-9f.md
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-none-9f-$$ MDAT_SESSION_THREAD=CNON9F001:1700000000.000920 )
rigTool "$rigTmp/h9f" PostHandback '{"outcome":"the daily is done"}'
rigEnv=()
rigAssert "posted in its own session thread, as its report" "$( grep -c '"channel": *"CNON9F001"' "$rigTmp/bodies" ):$( grep -c '"channel": *"URIGOWNER"' "$rigTmp/bodies" )" "1:0"
rigAssert "its item stays where it was: nothing moved to review" "$( rigLoc dispatch-20261008T1200Z-9f )" running
rigAssert "and the run is ended on it: marked as one whose report is given" \
	"$( [ -f "$rigWs/.local/agents/sessions/rig-none-9f-$$/dismissed" ] && [ -f "$rigWs/.local/agents/sessions/rig-none-9f-$$/dismissed.handback" ] && printf ended ):$( grep -c 'end your run now' "$rigTmp/h9f" )" "ended:1"

printf '%s ' "$( date +%s )" ; echo "-- 9g. the item of a run that reports to no one, and names no reviewer, closes straight to processed --"
rigRun "$rigTmp/p9g" bash -c 'printf "rig brief" | bash "$0" --intern-op-agent-spawn-proxy keeper-myx --dispatch-doc:create --wait --reports-to none' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigItem9g="$( sed -n '/^DISPATCH_ITEM=/{s///p;q;}' "$rigTmp/p9g" )" ; rigItem9g="${rigItem9g%.md}"
rigAssert "processed, never in review, with no review in its Decisions" \
	"$( rigLoc "$rigItem9g" ):$( rigDecisions "$rigData/board/processed/$rigItem9g.md" 'review: none' )" "processed:1"
rigRun "$rigTmp/p9g2" bash -c 'printf "rig brief" | bash "$0" --intern-op-agent-spawn-proxy keeper-myx --dispatch-doc:create --wait --reports-to none --review-by magic-coordinator' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigAssert "control: one that names a reviewer goes to review as before" "$( rigLoc "$( sed -n '/^DISPATCH_ITEM=/{s/^[^=]*=//;s/\.md$//;p;q;}' "$rigTmp/p9g2" )" )" review

printf '%s ' "$( date +%s )" ; echo "-- 9h. a run that reports to no one and founded its session ends on its report only once the others of that session have ended --"
rigRecord rig-none-9h-$$ spawn-started CNON9H001:1700000000.000930 "" "" "$rigReportsTo: none
"
printf -- '---\nsession-id: rig-none-9h-%s\nspawn-id: rig-part-9h-%s\nparent-spawn-id: rig-none-9h-%s\nstart-context: joined\ntracking-name: rig-part-9h-%s\nhost: %s\nowner: magic-tester\nstatus: spawn-started\n---\n' \
	"$$" "$$" "$$" "$$" "$rigHost" | rigOwnerStore AgentsSpawnRecordWrite "rig-part-9h-$$" "rig-part-9h-$$"
rigLive rig-part-9h-$$
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-none-9h-$$ MDAT_SESSION_THREAD=CNON9H001:1700000000.000930 )
rigTool "$rigTmp/h9h" PostHandback '{"outcome":"the routine is done"}'
rigAssert "its report is posted, and while a member it brought in runs it is not ended: told to wait" \
	"$( grep -c '"channel": *"CNON9H001"' "$rigTmp/bodies" ):$( [ -f "$rigWs/.local/agents/sessions/rig-none-9h-$$/dismissed" ] && printf ended || printf runs ):$( grep -c 'runs that need you still run' "$rigTmp/h9h" )" "1:runs:1"
LC_ALL=C sed -i.bak "/ rig-part-9h-$$\$/d" "$rigTmp/ps.list" && rm -f "$rigTmp/ps.list.bak"
rigTool "$rigTmp/w9h" Wait '{"sources":"slack:session-current","timeout":2}'
rigEnv=()
rigAssert "once that member has ended, its next Wait is its dismissal, its report given" \
	"$( grep -c -x 'WAIT-RESULT: DISMISSED' "$rigTmp/w9h" ):$( [ -f "$rigWs/.local/agents/sessions/rig-none-9h-$$/dismissed.handback" ] && printf given )" "1:given"

printf '%s ' "$( date +%s )" ; echo "-- 9i. a work duty reports to no one, and still is not ended by its report: two handlings, one session, it waits on --"
rigRecord rig-duty-9i-$$ spawn-started CDUT9I001:1700000000.000940 "" "" "$rigReportsTo: none
routine: magic-team.work-duty.routine.md
"
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-duty-9i-$$ MDAT_SESSION_THREAD=CDUT9I001:1700000000.000940 )
rigTool "$rigTmp/h9i1" PostHandback '{"outcome":"the first input is worked"}'
cp "$rigTmp/bodies" "$rigTmp/h9i1.bodies"
rigTool "$rigTmp/h9i2" PostHandback '{"outcome":"the second input is worked"}'
rigEnv=()
rigAssert "both reports are posted in its one session thread, and neither ends it: no dismissal, no end told" \
	"$( awk '/"channel": *"CDUT9I001"/ { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/h9i1.bodies" "$rigTmp/bodies" ):$( [ -f "$rigWs/.local/agents/sessions/rig-duty-9i-$$/dismissed" ] && printf ended || printf waits ):$( awk '/end your run now/ { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/h9i1" "$rigTmp/h9i2" )" "2:waits:0"
rigAssert "it stays one session: one record, the same session id" "$( set -- "$rigWs/.local/agents/spawned"/*/rig-duty-9i-*.spawn.md ; [ -e "$1" ] || shift ; echo "$#" ):$( sed -n 's/^session-id: //p' "$rigWs/.local/agents/spawned/rig-duty-9i-$$/rig-duty-9i-$$.spawn.md" )" "1:rig-duty-9i-$$"

printf '%s ' "$( date +%s )" ; echo "-- 10. reject: -> pending, the child dismissed, corrections in Decisions for the fresh spawn --"
rigLive rig-live-rej-$$
rigRecord rig-live-rej-$$ spawn-started CREJ00001:1700000000.000600 dispatch-20261008T1200Z-rej
rigItem review dispatch-20261008T1200Z-rej rig-live-rej-$$
rigTranscript rig-live-rej-$$
sleep 1
printf 'wrong approach\nstart over' | rigOp "$rigTmp/v4" --reject-review --team-member magic-coordinator dispatch-20261008T1200Z-rej --from-stdin
rigAssert "the op succeeds"                                "$( < "$rigTmp/v4.rc" )" 0
rigAssert "the item is pending"                            "$( rigLoc dispatch-20261008T1200Z-rej )" pending
rigAssert "status review-rejected"                         "$( grep -c -x 'status: review-rejected' "$rigData/board/pending/dispatch-20261008T1200Z-rej.md" )" 1
## A reject dismisses through the accept's own function, so only the mark's first line, the dismissing member, is matched.
rigAssert "the child's dismissal is kept as the tooling's own mark, naming the member that dismissed it" "$( sed -n '1s/^magic-coordinator.*/1/p' "$rigWs/.local/agents/sessions/rig-live-rej-$$/dismissed" 2> /dev/null )" 1
rigAssert "and as a block in the child's session chat, addressed to it" "$( grep -c 'DISMISSED' "$rigWs/.local/agents/sessions/rig-live-rej-$$/session.chat" 2> /dev/null || : )" 1
rigAssert "and the thread carries none: a dismissal posts nothing" "$( rigPosts ):$( grep -c '"channel": *"CREJ00001"' "$rigTmp/bodies" 2> /dev/null || : )" 0:0
rigAssert "Decisions: verdict rejected, with the text"     "$( rigDecisions "$rigData/board/pending/dispatch-20261008T1200Z-rej.md" 'verdict: rejected: wrong approach start over' )" 1
rigAssert "transcript: VERDICT"                            "$( LC_ALL=C grep -c " VERDICT item=dispatch-20261008T1200Z-rej " "$rigData/tr-rig-live-rej-$$.log" )" 1

printf '%s ' "$( date +%s )" ; echo "-- 11. follow-up, then accept on the same item: the verdicts combine --"
rigItem review dispatch-20261008T1200Z-fu ""
printf -- '---\ntype: task\n---\n\nthe one imperfection left\n' | rigOp "$rigTmp/v5" --follow-up-review --team-member magic-coordinator dispatch-20261008T1200Z-fu task-20261008T1300Z-rig-follow --from-stdin
rigAssert "the op succeeds"                                "$( < "$rigTmp/v5.rc" )" 0
rigAssert "the new item is pending"                        "$( rigLoc task-20261008T1300Z-rig-follow )" pending
rigAssert "it carries follows-up"                          "$( grep -c -x 'follows-up: dispatch-20261008T1200Z-fu' "$rigData/board/pending/task-20261008T1300Z-rig-follow.md" )" 1
rigAssert "the original records the follow-up"             "$( rigDecisions "$rigData/board/review/dispatch-20261008T1200Z-fu.md" 'verdict: follow-up: task-20261008T1300Z-rig-follow' )" 1
rigOp "$rigTmp/v6" --accept-review --team-member magic-coordinator dispatch-20261008T1200Z-fu --claim-checked "rig: the item was read"
rigAssert "and the original is then accepted"              "$( < "$rigTmp/v6.rc" ):$( rigLoc dispatch-20261008T1200Z-fu )" 0:processed

printf '%s ' "$( date +%s )" ; echo "-- 12. a routine as review-by: listed by its own input scan, left alone by advance housekeeping --"
rigItem review dispatch-20261008T1200Z-gr1 "" 'review-by: grooming.routine
'
rigItem review dispatch-20261008T1200Z-gr2 "" 'review-by: magic-team.grooming.routine
'
rigItem review dispatch-20261008T1200Z-adv "" 'review-by: advance.routine
'
touch -t 202001010000 "$rigData"/board/review/dispatch-20261008T1200Z-gr1.md "$rigData"/board/review/dispatch-20261008T1200Z-gr2.md
rigOp "$rigTmp/s1" --intern-op-grooming-input-scan magic-coordinator
rigRun "$rigTmp/s2" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/board-round-scan.rig.sh" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" magic-coordinator
## The advance housekeeping runs when the routine takes its lock, free here, not in its scan.
rigAdvanceLock(){ ## result file -- the advance routine takes its lock, and the console gives it back for the next take
	rigOp "$1" --intern-op-routine-lock-take advance magic-coordinator rig-advance-pass
	[ "$( < "$1.rc" )" = 0 ] || rigRefuse "the advance lock was not taken in the rig: $( tail -2 "$1" | LC_ALL=C tr '\n' ' ' )"
	rigOp "$1.release" --intern-op-routine-lock-release inbox:magic-coordinator:note-20260809T154715Z-advance-state-and-lock.md
	[ "$( < "$1.release.rc" )" = 0 ] || rigRefuse "the advance lock was not given back in the rig: $( tail -2 "$1.release" | LC_ALL=C tr '\n' ' ' )"
}
rigAdvanceLock "$rigTmp/s2l"
rigSectionCount(){ awk -v wantHead="$2" -v wantLine="$3" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/board/AgentsReviewSectionCount.awk" "$1" ; }
rigAssert "grooming lists both of its items"               "$( rigSectionCount "$rigTmp/s1" '## review items addressed to grooming.routine' '^- dispatch-20261008T1200Z-gr[12] ' )" 2
rigAssert "and not advance's"                              "$( rigSectionCount "$rigTmp/s1" '## review items addressed to grooming.routine' 'dispatch-20261008T1200Z-adv' )" 0
rigAssert "advance lists its own"                          "$( rigSectionCount "$rigTmp/s2" '## review items addressed to advance.routine' '^- dispatch-20261008T1200Z-adv ' )" 1
rigAssert "housekeeping keeps a routine reviewer, however old" "$( grep -c -x 'review-by: grooming.routine' "$rigData/board/review/dispatch-20261008T1200Z-gr1.md" )" 1

printf '%s ' "$( date +%s )" ; echo "-- 12b. a root session as review-by: ended only when its store says so, never by the age of the item --"
## A root session has no spawn record: its store and its SessionEnd marker decide; an id with no store goes by age.
rigRootLive="rig-root-live-$$" ; rigRootEnded="rig-root-ended-$$"
( rigOwnerSessionFolder "$rigRootLive" ) || rigRefuse "the open root session got no store"
rigRun "$rigTmp/root-end" bash -c 'printf "{\"session_id\":\"%s\",\"reason\":\"prompt_input_exit\"}" "$2" | bash "$1" end' rig "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/root-session-end.sh "$rigRootEnded"
rigItem review dispatch-20261008T1200Z-rl1 "" "review-by: $rigRootLive
"
rigItem review dispatch-20261008T1200Z-re1 "" "review-by: $rigRootEnded
"
rigItem review dispatch-20261008T1200Z-ns1 "" "review-by: rig-no-store-$$
"
touch -t 202001010000 "$rigData"/board/review/dispatch-20261008T1200Z-rl1.md "$rigData"/board/review/dispatch-20261008T1200Z-ns1.md
rigAdvanceLock "$rigTmp/s12b"
rigAssert "a root session still open keeps its review, however old the item" "$( LC_ALL=C grep -c -x "review-by: $rigRootLive" "$rigData/board/review/dispatch-20261008T1200Z-rl1.md" )" 1
rigAssert "a root session its SessionEnd hook ended hands its review on at once" "$( grep -c -x 'review-by: magic-coordinator' "$rigData/board/review/dispatch-20261008T1200Z-re1.md" )" 1
rigAssert "control: an id with no store at all still goes by age" "$( grep -c -x 'review-by: magic-coordinator' "$rigData/board/review/dispatch-20261008T1200Z-ns1.md" )" 1

printf '%s ' "$( date +%s )" ; echo "-- 13. archive: the child dismissed, archived recorded --"
rigLive rig-live-arc-$$
rigRecord rig-live-arc-$$ spawn-started CARC00001:1700000000.000700 dispatch-20261008T1200Z-arc
rigItem review dispatch-20261008T1200Z-arc rig-live-arc-$$
rigTranscript rig-live-arc-$$
sleep 1
rigOp "$rigTmp/e1" --grooming-to-archived --team-member magic-coordinator dispatch-20261008T1200Z-arc.md --from-state:review --owner-header-value keeper-myx
rigAssert "the move succeeds"                              "$( < "$rigTmp/e1.rc" ):$( rigLoc dispatch-20261008T1200Z-arc )" 0:archived
rigAssert "DISMISSED went to the child: said sent, and recorded in the child session's chat" "$( grep -c '^END-DISMISS (archived): sent DISMISSED' "$rigTmp/e1" ):$( rigChatHolds "rig-live-arc-$$" DISMISSED )" 1:1
rigAssert "Decisions: dismissed archived"                  "$( rigDecisions "$rigData/board/archived/dispatch-20261008T1200Z-arc.md" 'dismissed: archived: sent DISMISSED' )" 1
rigAssert "transcript: ENDING"                             "$( LC_ALL=C grep -c " ENDING item=dispatch-20261008T1200Z-arc " "$rigData/tr-rig-live-arc-$$.log" )" 1

printf '%s ' "$( date +%s )" ; echo "-- 14. trash: the child dismissed and the ending recorded before the item goes --"
rigLive rig-live-tr-$$
rigRecord rig-live-tr-$$ spawn-started CTRA00001:1700000000.000800 dispatch-20261008T1200Z-tra
rigItem review dispatch-20261008T1200Z-tra rig-live-tr-$$
sleep 1
rigOp "$rigTmp/e2" --intern-op-board-trash magic-coordinator review dispatch-20261008T1200Z-tra.md
rigAssert "the trash succeeds"                             "$( < "$rigTmp/e2.rc" ):$( rigLoc dispatch-20261008T1200Z-tra )" 0:not-found
rigAssert "DISMISSED went to the child: recorded in the trashed item's child session chat" "$( rigChatHolds "rig-live-tr-$$" DISMISSED ):$( rigChatHolds "rig-live-tr-$$" magic-coordinator )" 1:1
rigAssert "the trashed copy records the ending"            "$( rigDecisions "$rigData/trash/dispatch-20261008T1200Z-tra.md" 'dismissed: trashed: sent DISMISSED' )" 1

printf '%s ' "$( date +%s )" ; echo "-- 15. shutdown: every live child dismissed, recorded on its item --"
rigProcSignalWithChildren TERM $rigLivePids || :
rigLivePids=""
: > "$rigTmp/ps.list"
sleep 1
rigLive rig-live-sd1-$$
rigLive rig-live-sd2-$$
rigRecord rig-live-sd1-$$ spawn-started CSDA00001:1700000000.000900 dispatch-20261008T1200Z-sd1
rigRecord rig-live-sd2-$$ spawn-started CSDB00001:1700000000.001000 ""
## A third open record whose process is gone, its id only inside another command line: no live child, not dismissed.
rigRecord rig-held-sd3-$$ spawn-started CSDC00001:1700000000.001100 ""
bash -c 'sleep 300 ; :' rig-other > /dev/null 2>&1 < /dev/null &
for rigStandTry in 1 2 3 4 5 6 7 8 9 10 ; do
	rigStandKid="$( PATH="$rigProcPath" ps -A -o pid=,ppid=,comm= | PATH="$rigProcPath" awk -v standPid="$!" '$2 == standPid && $3 ~ /sleep$/ { print $1 ; }' )"
	[ -z "$rigStandKid" ] || break
	sleep 0.1
done
rigLivePids="$rigLivePids $! $rigStandKid" ; rigProcNote "$!" $rigStandKid
printf '%s claude --add-dir %s/rig-held-sd3-%s/input --session-id rig-other-run-%s --agent keeper-myx Readable %s/rig-held-sd3-%s/input, as said by --session-id rig-held-sd3-%s\n' "$!" "$rigWs/.local/agents/spawned" "$$" "$$" "$rigWs/.local/agents/spawned" "$$" "$$" >> "$rigTmp/ps.list"
disown "$!" 2> /dev/null || :
rigItem running dispatch-20261008T1200Z-sd1 rig-live-sd1-$$
sleep 1
rigOp "$rigTmp/e3p" --shutdown-runs --team-member magic-coordinator
rigAssert "the bare form reads out: one plan line a live child, and a count that says none was ended" "$( LC_ALL=C grep -c -E "^SHUTDOWN-PLAN: spawn rig-live-sd[12]-$$: would be ended" "$rigTmp/e3p" ):$( grep -c -E '^SHUTDOWN-PLAN: 2 live spawn\(s\) would be ended, and none was' "$rigTmp/e3p" )" "2:1"
rigAssert "and it ends nothing: no SHUTDOWN line, and no ending recorded on the item" "$( grep -c '^SHUTDOWN: ' "$rigTmp/e3p" ):$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-sd1.md" 'dismissed: shutdown: dismissed by the tooling' )" "0:0"
rigOp "$rigTmp/e3" --shutdown-runs --team-member magic-coordinator --execute
rigAssert "the op succeeds"                                "$( < "$rigTmp/e3.rc" )" 0
rigAssert "both live children were dismissed by the tooling" "$( LC_ALL=C grep -c -E "^SHUTDOWN: spawn rig-live-sd[12]-$$: dismissed by the tooling" "$rigTmp/e3" ):$( grep -c -x 'SHUTDOWN: 2 of 2 live spawn(s) dismissed' "$rigTmp/e3" )" 2:1
rigAssert "a spawn whose id only stands on another process's command line is no live child: nothing is said or sent for it" "$( grep -c -F "rig-held-sd3-$$" "$rigTmp/e3" )" 0
rigAssert "the item records shutdown"                      "$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-sd1.md" 'dismissed: shutdown: dismissed by the tooling' )" 1

printf '%s ' "$( date +%s )" ; echo "-- 16. TaskStop: the process stopped as before, the ending recorded --"
## The runs stopped below name nobody of this rig, so the coordinator is granted authority over each session.
for rigStopSession in rig-live-ts-$$ rig-noword-ts-$$ rig-noword-reused-$$ rig-noitem-ts-$$ rig-noitem-noword-$$ rig-noitem-gone-$$ rig-norecord-ts-$$ \
	rig-join-ts-$$ rig-presplit-ts-$$ rig-found-ts-$$ rig-lost-ts-$$ rig-kids-ts-$$ rig-hung-ts-$$ rig-hung-force-$$ ; do
	rigOp "$rigTmp/grant-refusal" --intern-op-permission-refusal-log magic-coordinator --session-id "$rigStopSession" --tool authority --target human-owner --reason "rig: the coordinator stops this run"
	rigOp "$rigTmp/grant-open" --intern-op-permission-grant-open human-owner --session-id "$rigStopSession" \
		--refusal-id "$( LC_ALL=C awk 'match( $0, /refusal-[0-9a-f-]+/ ) { print substr( $0, RSTART, RLENGTH ) ; exit ; }' "$rigTmp/grant-refusal" )" --kind session
	grep -q '^GRANT: session ' "$rigTmp/grant-open" || rigRefuse "the grant of the authority over $rigStopSession to the coordinator was not written: $( LC_ALL=C grep -m1 ERROR "$rigTmp/grant-open" )"
done
rigProcSignalWithChildren TERM $rigLivePids || :
rigLivePids=""
: > "$rigTmp/ps.list"
rigLive rig-live-ts-$$
rigItem running dispatch-20261008T1200Z-ts rig-live-ts-$$
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4" TaskStop '{"task_id":"dispatch-20261008T1200Z-ts.md"}'
rigEnv=()
rigAssert "the process is stopped"                         "$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4" )" 1
rigAssert "Decisions: dismissed taskstop"                  "$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-ts.md" 'dismissed: taskstop' )" 1
## A run with no session word is named by its record's run-process; a pid another process has since taken is never signalled.
rigStandIn(){ ## variables to fill: the stand-in's pid, its child's pid, when it began (as one word)
	local standLeft=40 standChild="" standStart
	rm -f "$rigTmp/stand.child"
	bash -c 'sleep 300 > /dev/null 2>&1 < /dev/null & echo "$!" > "$1" ; wait' rig-stand "$rigTmp/stand.child" > /dev/null 2>&1 < /dev/null &
	printf -v "$1" '%s' "$!"
	rigLivePids="$rigLivePids $!" ; rigProcNote "$!"
	disown "$!" 2> /dev/null || :
	while [ "$standLeft" -gt 0 ] && [ ! -s "$rigTmp/stand.child" ] ; do sleep 0.25 ; standLeft=$(( standLeft - 1 )) ; done
	IFS= read -r standChild 2> /dev/null < "$rigTmp/stand.child" || :
	rigProcNote $standChild
	standStart="$( LC_ALL=C ps -o lstart= -p "$!" 2> /dev/null | awk 'NF { $1 = $1 ; gsub( / /, "_" ) ; print ; exit ; }' )"
	[ -n "$standChild" ] && [ -n "$standStart" ] || rigRefuse "the stand-in console did not start, so nothing below would be measured"
	printf -v "$2" '%s' "$standChild" ; printf -v "$3" '%s' "$standStart"
}
rigAlive(){ ## pid... -- how many of them are still running
	local aliveCount=0 alivePid
	for alivePid in "$@" ; do ! kill -0 "$alivePid" 2> /dev/null || aliveCount=$(( aliveCount + 1 )) ; done
	printf '%s' "$aliveCount"
}
rigStandIn rigStandPid rigStandChild rigStandStart
rigRecord rig-noword-ts-$$ spawn-started "" dispatch-20261008T1200Z-nwts "" "run-process: $rigStandPid $rigStandStart
"
rigItem running dispatch-20261008T1200Z-nwts rig-noword-ts-$$
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4n" TaskStop '{"task_id":"dispatch-20261008T1200Z-nwts.md"}'
rigEnv=()
rigAssert "control: no line of the rig's process list runs as that spawn, or holds its id" "$( grep -c -F -- "rig-noword-ts-$$" "$rigTmp/ps.list" )" 0
rigAssert "a run with no session word is stopped: the process its record names, and what it started" \
	"$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4n" ):$( rigAlive "$rigStandPid" "$rigStandChild" )" 1:0
rigAssert "and its item records the ending"                "$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-nwts.md" 'dismissed: taskstop' )" 1
rigAssert "its result says what is true of such a run: the process it was started as is no longer running, and nothing of a session id on a process list" \
	"$( grep -c -F 'TERM was sent to pid(s) ' "$rigTmp/e4n" ):$( grep -c -F 'and the process this run was started as, which its spawn record names, is no longer running.' "$rigTmp/e4n" ):$( grep -c -F 'carries that session id' "$rigTmp/e4n" )" 1:1:0
rigAssert "control: a run with a session word is told as before" \
	"$( grep -c -F 'and the process list no longer carries that session id.' "$rigTmp/e4" ):$( grep -c -F 'the process this run was started as' "$rigTmp/e4" )" 1:0
rigStandIn rigStandPid rigStandChild rigStandStart
rigRecord rig-noword-reused-$$ spawn-started "" dispatch-20261008T1200Z-nwru "" "run-process: $rigStandPid Mon_Jan__1_00:00:00_2001
"
rigItem running dispatch-20261008T1200Z-nwru rig-noword-reused-$$
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4r" TaskStop '{"task_id":"dispatch-20261008T1200Z-nwru.md"}'
rigEnv=()
rigAssert "a recorded pid that another process has taken is never signalled: nothing is stopped, and that process and its child live on" \
	"$( grep -c '^STOP-RESULT: NO-PROCESS' "$rigTmp/e4r" ):$( rigAlive "$rigStandPid" "$rigStandChild" )" 1:2
rigProcSignal TERM "$rigStandChild" "$rigStandPid" || :
## With no tracking item the spawn's id stops the run; an id inside another word or a tooling command line is no run of it.
rigStandInWord(){ ## variable to fill with the pid, command line text -- a stand-in process listed under its own pid with that line
	bash -c 'sleep 300 ; :' rig-word > /dev/null 2>&1 < /dev/null &
	printf -v "$1" '%s' "$!"
	for rigStandTry in 1 2 3 4 5 6 7 8 9 10 ; do
		rigStandKid="$( PATH="$rigProcPath" ps -A -o pid=,ppid=,comm= | PATH="$rigProcPath" awk -v standPid="$!" '$2 == standPid && $3 ~ /sleep$/ { print $1 ; }' )"
		[ -z "$rigStandKid" ] || break
		sleep 0.1
	done
	rigLivePids="$rigLivePids $! $rigStandKid" ; rigProcNote "$!" $rigStandKid
	printf '%s %s\n' "$!" "$2" >> "$rigTmp/ps.list"
	disown "$!" 2> /dev/null || :
}
rigBoardSum(){ find "$rigData/board" -type f -exec cksum {} + 2> /dev/null | LC_ALL=C sort | cksum ; }
rigStandInWord rigNoItemPid "rig-run --session-id rig-noitem-ts-$$"
rigRecord rig-noitem-ts-$$ spawn-started "" ""
rigStandInWord rigNoItemOther "claude --add-dir $rigWs/.local/agents/spawned/rig-noitem-ts-$$/input --session-id rig-noitem-other-$$ --agent keeper-myx Readable $rigWs/.local/agents/spawned/rig-noitem-ts-$$/input, as said by --session-id rig-noitem-ts-$$"
rigStandInWord rigNoItemTooling "bash $MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh --intern-op-rig keeper-myx --session-id rig-noitem-ts-$$"
rigBoardWas="$( rigBoardSum )"
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4u" TaskStop "{\"task_id\":\"rig-noitem-ts-$$\"}"
rigEnv=()
rigAssert "a run with no tracking item is stopped by its own id" \
	"$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4u" ):$( grep -c '^ERROR' "$rigTmp/e4u" ):$( rigAlive "$rigNoItemPid" )" 1:0:0
rigAssert "its result says plainly that there was no item to record the stop on, and names its spawn record" \
	"$( grep -c -F "No dispatch item names session rig-noitem-ts-$$ as its own run, so there is no item to record a stop on." "$rigTmp/e4u" ):$( grep -c -F "$rigWs/.local/agents/spawned/rig-noitem-ts-$$/rig-noitem-ts-$$.spawn.md" "$rigTmp/e4u" ):$( grep -c -F 'Dispatch item ' "$rigTmp/e4u" )" 1:1:0
rigAssert "and nothing on the board is written"            "$( rigBoardSum )" "$rigBoardWas"
rigAssert "a line holding that id inside another word or in its text, and a tooling command line naming it, are no run of it: neither is signalled" \
	"$( rigAlive "$rigNoItemOther" "$rigNoItemTooling" )" 2
rigProcSignal TERM "$rigNoItemOther" "$rigNoItemTooling" || :
rigStandIn rigStandPid rigStandChild rigStandStart
rigRecord rig-noitem-noword-$$ spawn-started "" "" "" "run-process: $rigStandPid $rigStandStart
"
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4v" TaskStop "{\"task_id\":\"rig-noitem-noword-$$\"}"
rigEnv=()
rigAssert "with no item and no session word, the process its record names is stopped, and what it started, and the result says both" \
	"$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4v" ):$( rigAlive "$rigStandPid" "$rigStandChild" ):$( grep -c -F 'so there is no item to record a stop on.' "$rigTmp/e4v" ):$( grep -c -F 'and the process this run was started as, which its spawn record names, is no longer running.' "$rigTmp/e4v" )" 1:0:1:1
rigRecord rig-noitem-gone-$$ spawn-succeeded "" ""
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4g" TaskStop "{\"task_id\":\"rig-noitem-gone-$$\"}"
rigEnv=()
rigAssert "with no item and no live run of that id, nothing is signalled: NO-PROCESS, with the status its record holds" \
	"$( grep -c '^STOP-RESULT: NO-PROCESS' "$rigTmp/e4g" ):$( grep -c -F 'status spawn-succeeded.' "$rigTmp/e4g" ):$( grep -c -F 'TERM' "$rigTmp/e4g" )" 1:1:0
## An id no spawn record names is no run of this team, whatever process carries it.
rigStandInWord rigWordPid "rig-run --session-id rig-norecord-ts-$$"
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4x" TaskStop "{\"task_id\":\"rig-norecord-ts-$$\"}"
rigEnv=()
rigAssert "control: an id no spawn record names is not reached, though a process runs as it" \
	"$( LC_ALL=C grep -c "^ERROR: no dispatch item matches handle rig-norecord-ts-$$ " "$rigTmp/e4x" ):$( grep -c '^STOP-RESULT' "$rigTmp/e4x" ):$( rigAlive "$rigWordPid" )" 1:0:1
rigProcSignal TERM "$rigWordPid" || :
## A spawn that joined a session: its item names it as spawn-id, so its own id reaches that item.
rigStandInWord rigWordPid "rig-run --session-id rig-join-ts-$$"
rigItem running dispatch-20261008T1200Z-jts rig-join-ts-$$ "session-id: rig-shared-ts-$$
"
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4j" TaskStop "{\"task_id\":\"rig-join-ts-$$\"}"
rigEnv=()
rigAssert "a spawn's own id reaches the item that names it as spawn-id: stopped, and recorded on that item" \
	"$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4j" ):$( rigAlive "$rigWordPid" ):$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-jts.md" 'dismissed: taskstop' ):$( grep -c -F "Dispatch item dispatch-20261008T1200Z-jts.md, session rig-join-ts-$$." "$rigTmp/e4j" ):$( grep -c -F 'no item to record' "$rigTmp/e4j" )" 1:0:1:1:0
## An item with session-id and no spawn-id names its own run by session-id.
rigStandInWord rigWordPid "rig-run --session-id rig-presplit-ts-$$"
rigItem running dispatch-20261008T1200Z-pts "" "session-id: rig-presplit-ts-$$
"
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4p" TaskStop "{\"task_id\":\"rig-presplit-ts-$$\"}"
rigEnv=()
rigAssert "control: an item that names its run as session-id alone is reached by that id as before: stopped, and recorded there" \
	"$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4p" ):$( rigAlive "$rigWordPid" ):$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-pts.md" 'dismissed: taskstop' ):$( grep -c -F "Dispatch item dispatch-20261008T1200Z-pts.md, session rig-presplit-ts-$$." "$rigTmp/e4p" )" 1:0:1:1
rigAssert "control: a run with an item is told of its item as before" \
	"$( grep -c -F "Dispatch item dispatch-20261008T1200Z-ts.md, session rig-live-ts-$$." "$rigTmp/e4" ):$( grep -c -F 'The dispatch item is closed by the spawn operation itself rather than here, so its status may still read as started for a moment.' "$rigTmp/e4" )" 1:1
## A founding spawn stopped through its item: the other participants and tooling lines holding its id are not signalled.
rigStandInWord rigFoundPid "claude --add-dir $rigWs/.local/agents/spawned/rig-found-ts-$$/input --session-id rig-found-ts-$$ --agent keeper-myx"
rigStandInWord rigPart1Pid "claude --add-dir $rigWs/.local/agents/spawned/rig-found-ts-$$/input --session-id rig-part1-ts-$$ --agent magic-tester"
rigStandInWord rigPart2Pid "claude --add-dir $rigWs/.local/agents/spawned/rig-found-ts-$$/input --session-id rig-part2-ts-$$ --agent magic-tester"
rigStandInWord rigFoundTooling "bash $MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy magic-tester --session-id rig-found-ts-$$"
rigItem running dispatch-20261008T1200Z-fts rig-found-ts-$$ "session-id: rig-found-ts-$$
"
rigItem running dispatch-20261008T1100Z-p1ts rig-part1-ts-$$ "session-id: rig-found-ts-$$
"
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4f" TaskStop '{"task_id":"dispatch-20261008T1200Z-fts.md"}'
rigEnv=()
rigAssert "a founding spawn stopped through its item: its own run alone is signalled, with the process it started, and the two other participants of its session and the tooling line stay alive" \
	"$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4f" ):$( rigAlive "$rigFoundPid" ):$( rigAlive "$rigPart1Pid" "$rigPart2Pid" "$rigFoundTooling" ):$( LC_ALL=C grep -c -E "TERM was sent to pid\(s\) $rigFoundPid [0-9]+ and the process list no longer carries that session id\." "$rigTmp/e4f" ):$( rigDecisions "$rigData/board/running/dispatch-20261008T1200Z-fts.md" 'dismissed: taskstop' )" 1:0:3:1:1
## The id participants share is the founding spawn's: given as the handle it means that run and its item.
rigStandInWord rigFoundPid "claude --add-dir $rigWs/.local/agents/spawned/rig-found-ts-$$/input --session-id rig-found-ts-$$ --agent keeper-myx"
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4s" TaskStop "{\"task_id\":\"rig-found-ts-$$\"}"
rigEnv=()
rigAssert "a session id several participants share reaches the item of the run asked for, not the first on the board: the founding spawn is stopped, the participants live" \
	"$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4s" ):$( grep -c -F "Dispatch item dispatch-20261008T1200Z-fts.md, session rig-found-ts-$$." "$rigTmp/e4s" ):$( rigAlive "$rigFoundPid" ):$( rigAlive "$rigPart1Pid" "$rigPart2Pid" "$rigFoundTooling" ):$( rigDecisions "$rigData/board/running/dispatch-20261008T1100Z-p1ts.md" 'dismissed: taskstop' )" 1:1:0:3:0
rigProcSignal TERM "$rigPart1Pid" "$rigPart2Pid" "$rigFoundTooling" || :
## A session id that items name only as joined, with no run of its own, is refused in one line listing them.
rigStandInWord rigPart3Pid "claude --add-dir $rigWs/.local/agents/spawned/rig-lost-ts-$$/input --session-id rig-part3-ts-$$ --agent magic-tester"
rigStandInWord rigPart4Pid "claude --add-dir $rigWs/.local/agents/spawned/rig-lost-ts-$$/input --session-id rig-part4-ts-$$ --agent keeper-myx"
rigItem running dispatch-20261008T1100Z-p3ts rig-part3-ts-$$ "session-id: rig-lost-ts-$$
"
rigItem running dispatch-20261008T1100Z-p4ts rig-part4-ts-$$ "session-id: rig-lost-ts-$$
"
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4m" TaskStop "{\"task_id\":\"rig-lost-ts-$$\"}"
rigEnv=()
rigAssert "a shared session id that is no run of its own is refused in one line that lists the items and says to name one; nothing is signalled or recorded" \
	"$( grep -c -x -F "ERROR: rig-lost-ts-$$ is the session id of 2 dispatch item(s), and no item and no spawn record has it as its own run: dispatch-20261008T1100Z-p3ts.md (keeper-myx, spawn-id rig-part3-ts-$$), dispatch-20261008T1100Z-p4ts.md (keeper-myx, spawn-id rig-part4-ts-$$). Pass the filename of the one to stop, or its spawn-id, as task_id. Nothing was signalled." "$rigTmp/e4m" ):$( grep -c '^STOP-RESULT' "$rigTmp/e4m" ):$( rigAlive "$rigPart3Pid" "$rigPart4Pid" ):$( rigDecisions "$rigData/board/running/dispatch-20261008T1100Z-p3ts.md" 'dismissed: taskstop' )" 1:0:2:0
## With a spawn record of that id and no item of its own, the founding spawn's run is the one stopped.
rigStandInWord rigLostPid "claude --add-dir $rigWs/.local/agents/spawned/rig-lost-ts-$$/input --session-id rig-lost-ts-$$ --agent keeper-myx"
rigRecord rig-lost-ts-$$ spawn-started "" ""
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4l" TaskStop "{\"task_id\":\"rig-lost-ts-$$\"}"
rigEnv=()
rigAssert "with a spawn record of that id and no item of its own, the founding spawn's run is stopped and said to have no item; the participants and their items are left alone" \
	"$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4l" ):$( grep -c -F "No dispatch item names session rig-lost-ts-$$ as its own run, so there is no item to record a stop on." "$rigTmp/e4l" ):$( rigAlive "$rigLostPid" ):$( rigAlive "$rigPart3Pid" "$rigPart4Pid" ):$( rigDecisions "$rigData/board/running/dispatch-20261008T1100Z-p3ts.md" 'dismissed: taskstop' )" 1:1:0:2:0
rigProcSignal TERM "$rigPart3Pid" "$rigPart4Pid" || :
## A stop ends all the run started, but never another spawn's process nor its waiter. The stand-in below carries both.
rigKidsLeft=40
rm -f "$rigTmp/kids.tool" "$rigTmp/kids.deep" "$rigTmp/kids.super" "$rigTmp/kids.other"
bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/review-flow-check.kids.stub.sh" "$rigTmp/kids" > /dev/null 2>&1 < /dev/null &
rigKidsPid=$!
rigLivePids="$rigLivePids $!" ; rigProcNote "$!"
disown "$!" 2> /dev/null || :
while [ "$rigKidsLeft" -gt 0 ] && { [ ! -s "$rigTmp/kids.tool" ] || [ ! -s "$rigTmp/kids.deep" ] || [ ! -s "$rigTmp/kids.super" ] || [ ! -s "$rigTmp/kids.other" ] ; } ; do sleep 0.25 ; rigKidsLeft=$(( rigKidsLeft - 1 )) ; done
rigKidsTool="" rigKidsDeep="" rigKidsSuper="" rigKidsOther=""
IFS= read -r rigKidsTool 2> /dev/null < "$rigTmp/kids.tool" || : ; IFS= read -r rigKidsDeep 2> /dev/null < "$rigTmp/kids.deep" || :
IFS= read -r rigKidsSuper 2> /dev/null < "$rigTmp/kids.super" || : ; IFS= read -r rigKidsOther 2> /dev/null < "$rigTmp/kids.other" || :
[ -n "$rigKidsTool" ] && [ -n "$rigKidsDeep" ] && [ -n "$rigKidsSuper" ] && [ -n "$rigKidsOther" ] || rigRefuse "the stand-in run with its processes did not start, so nothing below would be measured"
rigLivePids="$rigLivePids $rigKidsTool $rigKidsDeep $rigKidsSuper $rigKidsOther" ; rigProcNote $rigKidsTool $rigKidsDeep $rigKidsSuper $rigKidsOther
printf '%s rig-run --session-id %s\n' "$rigKidsPid" "rig-kids-ts-$$" >> "$rigTmp/ps.list"
printf '%s claude --session-id rig-kids-other-%s --agent keeper-myx\n' "$rigKidsOther" "$$" >> "$rigTmp/ps.list"
rigRecord rig-kids-ts-$$ spawn-started "" ""
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4k" TaskStop "{\"task_id\":\"rig-kids-ts-$$\"}"
rigEnv=()
rigAssert "a stop ends what the run started, to any depth: the run, its tool command and that command's own child are gone" \
	"$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4k" ):$( rigAlive "$rigKidsPid" "$rigKidsTool" "$rigKidsDeep" )" 1:0
rigAssert "and never a process that runs as another spawn, nor the process that started that one and waits for it, though they stand under the run" \
	"$( rigAlive "$rigKidsSuper" "$rigKidsOther" )" 2
rigProcSignal TERM "$rigKidsOther" "$rigKidsSuper" || :
## A tool command that ignores TERM is read by what was signalled: said still running, and killed with force.
rigStandInHung(){ ## spawn id, variables to fill: the pid of a stand-in run, the pid of its tool command, which ignores TERM
	local hungLeft=40 hungTool=""
	rm -f "$rigTmp/hung.tool"
	bash -c 'python3 -I -B "$RIG_HOLD" ignore-term-pid "$1" 300 > /dev/null 2>&1 < /dev/null & wait' rig-hung "$rigTmp/hung.tool" > /dev/null 2>&1 < /dev/null &
	printf -v "$2" '%s' "$!"
	rigLivePids="$rigLivePids $!" ; rigProcNote "$!"
	disown "$!" 2> /dev/null || :
	while [ "$hungLeft" -gt 0 ] && [ ! -s "$rigTmp/hung.tool" ] ; do sleep 0.25 ; hungLeft=$(( hungLeft - 1 )) ; done
	IFS= read -r hungTool 2> /dev/null < "$rigTmp/hung.tool" || :
	[ -n "$hungTool" ] || rigRefuse "the stand-in run with a tool command that ignores TERM did not start, so nothing below would be measured"
	rigLivePids="$rigLivePids $hungTool" ; rigProcNote "$hungTool"
	printf -v "$3" '%s' "$hungTool"
	printf '%s rig-run --session-id %s\n' "$!" "$1" >> "$rigTmp/ps.list"
}
rigStandInHung "rig-hung-ts-$$" rigHungPid rigHungTool
rigRecord rig-hung-ts-$$ spawn-started "" ""
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4h" TaskStop "{\"task_id\":\"rig-hung-ts-$$\"}"
rigEnv=()
rigAssert "a stop without force, of a run whose tool command ignores the polite end: the run's own process is gone, and the result says the command is still running, by its pid, and not that the run was stopped" \
	"$( grep -c '^STOP-RESULT: STILL-RUNNING' "$rigTmp/e4h" ):$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4h" ):$( rigAlive "$rigHungPid" ):$( rigAlive "$rigHungTool" ):$( LC_ALL=C grep -c -E "and pid\(s\) $rigHungTool are still running two seconds later\. Nothing further was sent" "$rigTmp/e4h" )" 1:0:0:1:1
## What a stop left is kept in the run's store, so a later forced stop finds it.
rigHungKept="$rigWs/.local/agents/sessions/rig-hung-ts-$$/stop.left"
rigAssert "what the stop left is kept in the run's store: the command, by its pid and when it began, and nothing else" \
	"$( awk 'END { print NR + 0 ; }' "$rigHungKept" 2> /dev/null ):$( awk -v wantPid="$rigHungTool" '$1 == wantPid && NF == 2 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigHungKept" 2> /dev/null )" 1:1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4h2" TaskStop "{\"task_id\":\"rig-hung-ts-$$\",\"force\":true}"
rigEnv=()
rigAssert "a second call, with force, as the first result said: KILLED, the command is gone, and nothing is kept any more" \
	"$( grep -c '^STOP-RESULT: KILLED' "$rigTmp/e4h2" ):$( grep -c '^STOP-RESULT: NO-PROCESS' "$rigTmp/e4h2" ):$( rigAlive "$rigHungTool" ):$( [ -e "$rigHungKept" ] && echo kept || echo cleared )" 1:0:0:cleared
rigProcSignal KILL "$rigHungTool" || :
rigStandInHung "rig-hung-force-$$" rigHungPid rigHungTool
rigRecord rig-hung-force-$$ spawn-started "" ""
sleep 1
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigTool "$rigTmp/e4i" TaskStop "{\"task_id\":\"rig-hung-force-$$\",\"force\":true}"
rigEnv=()
rigAssert "with force the command gets the hard kill: it is gone with the run, and the result says KILLED" \
	"$( grep -c '^STOP-RESULT: KILLED' "$rigTmp/e4i" ):$( grep -c '^STOP-RESULT: STOPPED' "$rigTmp/e4i" ):$( rigAlive "$rigHungPid" "$rigHungTool" )" 1:0:0
## The same pid begun at another time is another process, never hard-killed for the one signalled.
rigStandIn rigStandPid rigStandChild rigStandStart
rigAssert "a kept pid that another process has taken since is none of what is left: the same pid with another start gives nothing, and with its own start gives the pid" \
	"$( MMDAPP="$rigWs" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" bash -c '. "$1" ; AgentsToolsRunLeft rig-no-such-run "$2 Mon_Jan__1_00:00:00_2001" - | tr "\n" " " ; printf "/ " ; AgentsToolsRunLeft rig-no-such-run "$2 $3" - | tr "\n" " "' rig-left "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.RunLeft.decl.include "$rigStandPid" "$rigStandStart" )" "/ $rigStandPid "
rigProcSignal TERM "$rigStandChild" "$rigStandPid" || :

## From here the console is the real template on a stub claude that logs its argv and fails --fork-session while asked to.
set -- "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsConsoleShellScript.template.sh ; rigTemplate="$1"
[ -f "$rigTemplate" ] || rigRefuse "console template not found: $rigTemplate"
printf 'MDLT_CONSOLE_ORIGIN=%s\n' "$MDLT_ORIGIN" > "$rigWs/.local/MDLT.settings.env"
printf 'SPAWN_TIER_NORMAL=claude-native\n' >> "$rigWs/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=claude-native\n' > "$rigWs/.local/.agents/preset-claude-native.agent.env"
printf '#!/bin/sh\n## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli) -- the real console template, on the rig stub claude\nexec bash "$RIG_TEMPLATE" "$@"\n' > "$rigWs/DistroAgentsConsole.sh"
printf '%s\n' '#!/bin/sh' \
	'case "$1" in --version) echo "9.9.9 (rig claude)" ; exit 0 ;; auth) echo "{\"loggedIn\":true}" ; exit 0 ;; esac' \
	'printf "%s\n" "$*" > "$RIG_TMP/claude-args.$$"' \
	'case " $* " in *" --fork-session "*) [ ! -f "$RIG_TMP/claude-resume-fails" ] || exit 1 ;; esac' \
	'printf "📦 PostHandback\n" >&2' \
	'printf "%s\n" "{\"type\":\"system\",\"subtype\":\"init\"}" "{\"type\":\"result\",\"subtype\":\"success\",\"result\":\"rig\"}"' > "$rigTmp/bin/claude"
chmod +x "$rigTmp/bin/claude"
[ "$( PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" command -v claude )" = "$rigTmp/bin/claude" ] || rigRefuse "the stub claude is not first on the rig PATH"
rigCliSetting="claude-native+$( printf '9.9.9 (rig claude)\n' | cksum | awk '{ printf "%08x", $1 ; }' )"
## One returned item whose ended session is described by its record; the op, then its child awaited.
rigResume(){ ## variable to fill with the new spawn id, case, record cli, record cli-setting, jsonl (yes|no)
	local rsVar="$1" ; shift
	local rsOld="rig-old-$1" rsItem="dispatch-20261008T1400Z-$1"
	rigRsN=$(( ${rigRsN:-0} + 1 ))
	rigRecord "$rsOld" spawn-succeeded "CRS00001:1700000100.00010$rigRsN" "$rsItem" "trk-rs-$1" "cli: $2
cli-setting: $3
"
	rigItem review "$rsItem" "$rsOld"
	[ "$4" != yes ] || { mkdir -p "$rigTmp/.claude/projects/-rig-ws" && : > "$rigTmp/.claude/projects/-rig-ws/$rsOld.jsonl" ; }
	rm -f "$rigTmp"/claude-args.*
	rigEnv=( RIG_TEMPLATE="$rigTemplate" )
	rigOp "$rigTmp/rs-$1" --return-review --team-member magic-coordinator "$rsItem" --message "rs fix $1"
	rigEnv=()
	printf -v "$rsVar" '%s' "$( sed -n '/^spawn-id: /{s///p;q;}' "$rigData"/board/*/"$rsItem.md" )"
	rigWaitFor 40 test -f "$rigData/board/review/$rsItem.md"
}
rigArgsWith(){ grep -l -F -e "$1" "$rigTmp"/claude-args.* 2> /dev/null | grep -c '' ; }

printf '%s ' "$( date +%s )" ; echo "-- 17. return to an ended claude-native session: resumed and forked, the corrections its only prompt --"
rigResume rigNew el claude-native "$rigCliSetting" yes
rigAssert "the op succeeds and says it resumes"            "$( < "$rigTmp/rs-el.rc" ):$( grep -c '^RETURN: restarted keeper-myx on dispatch-20261008T1400Z-el, .*, resuming rig-old-el$' "$rigTmp/rs-el" )" 0:1
rigAssert "the new spawn records its cli and cli-setting"  "$( grep -h -c -x -e 'cli: claude-native' -e "cli-setting: $rigCliSetting" "$rigWs/.local/agents/spawned/trk-rs-el/$rigNew.spawn.md" )" 2
rigAssert "claude ran once, --resume old --fork-session --session-id new" "$( set -- "$rigTmp"/claude-args.* ; [ -e "$1" ] || shift ; echo "$#" ):$( rigArgsWith "--resume rig-old-el --fork-session --session-id $rigNew " )" 1:1
rigAssert "its prompt is the corrections and Decisions"    "$( rigArgsWith 'rs fix el' ):$( rigArgsWith '### Decisions (from dispatch-20261008T1400Z-el)' ):$( rigArgsWith '## Your sandbox' )" 1:1:0
rigAssert "Decisions: restart: resumed"                    "$( rigDecisions "$rigData/board/review/dispatch-20261008T1400Z-el.md" 'review: restart: resumed \(from rig-old-el\)' ):$( rigDecisions "$rigData/board/review/dispatch-20261008T1400Z-el.md" 'review: restart: new-process' )" 1:0
rigAssert "the launcher kept the process it started on the new spawn's record, and the run closed as it ended" \
	"$( LC_ALL=C grep -c -E '^run-process: [0-9]+ [^ ]+$' "$rigWs/.local/agents/spawned/trk-rs-el/$rigNew.spawn.md" ):$( grep -c -x -e 'status: spawn-succeeded' -e 'exit-code: 0' "$rigWs/.local/agents/spawned/trk-rs-el/$rigNew.spawn.md" )" 1:2
rigAssert "transcript: RESTART"                            "$( grep -h -c ' RESTART item=dispatch-20261008T1400Z-el kind=review ' "$rigData"/audit/*/session-*"${rigNew:0:8}"*.log 2> /dev/null | sed -n 1p )" 1

printf '%s ' "$( date +%s )" ; echo "-- 18. each ineligible session falls back to a new process, the reason recorded --"
rigFallback(){ ## case, reason
	rigAssert "$1: says new process"                       "$( < "$rigTmp/rs-$1.rc" ):$( grep -c -F "new process ($2)" "$rigTmp/rs-$1" )" 0:1
	rigAssert "$1: claude ran with no --resume, full brief" "$( rigArgsWith '--resume' ):$( rigArgsWith "--session-id $rigNew " ):$( rigArgsWith '## Your sandbox' )" 0:1:1
	rigAssert "$1: Decisions: restart: new-process"        "$( grep -c -F "review: restart: new-process ($2)" "$rigData/board/review/dispatch-20261008T1400Z-$1.md" )" 1
}
rigResume rigNew nc copilot-native "$rigCliSetting" yes
rigFallback nc 'the old session ran on copilot-native, not claude or claude-native'
rigResume rigNew cc claude "$rigCliSetting" yes
rigFallback cc 'the cli is now claude-native, the old session ran on claude'
rigResume rigNew cs claude-native "claude-native+00000000" yes
rigFallback cs 'the cli setting changed since the old session'
rigResume rigNew nj claude-native "$rigCliSetting" no
rigFallback nj 'the old session has no native transcript'
rigRecordHost=rig-other-host rigRecord rig-old-oh spawn-succeeded "CRS00001:1700000200.000100" "" trk-rs-oh "cli: claude-native
cli-setting: $rigCliSetting
"
mkdir -p "$rigTmp/.claude/projects/-rig-ws" && : > "$rigTmp/.claude/projects/-rig-ws/rig-old-oh.jsonl"
rigRun "$rigTmp/rs-oh" bash -c '. "$1" ; . "$2" ; AgentsToolsReviewFlowReviewResumeEligible "$3"' rig "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.ReviewFlow.decl.include "$rigWs/.local/agents/spawned/trk-rs-oh/rig-old-oh.spawn.md"
rigAssert "another host is ineligible"                     "$( < "$rigTmp/rs-oh.rc" ):$( grep -c -F "the old session ran on host rig-other-host, not $rigHost" "$rigTmp/rs-oh" )" 1:1
## A live session is never restarted -- a return delivers to it -- so its reason is checked directly.
rigLive rig-old-lv-$$
rigRecord rig-old-lv-$$ spawn-started "CRS00001:1700000300.000100" "" trk-rs-lv "cli: claude-native
cli-setting: $rigCliSetting
"
: > "$rigTmp/.claude/projects/-rig-ws/rig-old-lv-$$.jsonl"
sleep 1
rigRun "$rigTmp/rs-lv" bash -c '. "$1" ; . "$2" ; AgentsToolsReviewFlowReviewResumeEligible "$3"' rig "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.ReviewFlow.decl.include "$rigWs/.local/agents/spawned/trk-rs-lv/rig-old-lv-$$.spawn.md"
rigAssert "a live session is ineligible"                   "$( < "$rigTmp/rs-lv.rc" ):$( grep -c -F 'the old session is still running' "$rigTmp/rs-lv" )" 1:1

printf '%s ' "$( date +%s )" ; echo "-- 19. a resume failing before its first event falls back, once, to a new process --"
: > "$rigTmp/claude-resume-fails"
rigResume rigNew rf claude-native "$rigCliSetting" yes
rm -f "$rigTmp/claude-resume-fails"
rigAssert "the op said it resumes"                         "$( < "$rigTmp/rs-rf.rc" ):$( grep -c 'resuming rig-old-rf$' "$rigTmp/rs-rf" )" 0:1
rigAssert "claude ran twice: the resume, then one new process" "$( set -- "$rigTmp"/claude-args.* ; [ -e "$1" ] || shift ; echo "$#" ):$( rigArgsWith '--fork-session' ):$( rigArgsWith "--session-id $rigNew " ):$( rigArgsWith '## Your sandbox' )" 2:1:2:1
rigAssert "Decisions: new-process, never resumed"          "$( grep -c -F 'review: restart: new-process (the resume of rig-old-rf exited 1 before its first event)' "$rigData/board/review/dispatch-20261008T1400Z-rf.md" ):$( rigDecisions "$rigData/board/review/dispatch-20261008T1400Z-rf.md" 'review: restart: resumed' )" 1:0
rigAssert "transcript: RESTART"                            "$( grep -h -c ' RESTART item=dispatch-20261008T1400Z-rf kind=review ' "$rigData"/audit/*/session-*"${rigNew:0:8}"*.log 2> /dev/null | awk '{ hitCount += $1 ; } END { print hitCount + 0 ; }' )" 1

printf '%s ' "$( date +%s )" ; echo "-- 20. who gives a verdict: the reviewer review-by names, as itself; the coordinator of last resort --"
rigReviewItem(){ ## item stem, review-by value
	rigItem review "$1" "" "review-by: $2
"
}
rigReviewItem dispatch-20261008T1500Z-vm keeper-myx
rigOp "$rigTmp/va1" --accept-review --team-member magic-tester dispatch-20261008T1500Z-vm --claim-checked "rig: the item was read"
rigAssert "another member gives no verdict"                "$( < "$rigTmp/va1.rc" ):$( rigLoc dispatch-20261008T1500Z-vm ):$( grep -c 'is reviewed by keeper-myx' "$rigTmp/va1" )" 1:review:1
rigReviewItem dispatch-20261008T1500Z-vm2 keeper-myx
rigOp "$rigTmp/va2" --reject-review --team-member magic-coordinator dispatch-20261008T1500Z-vm2 --message "not its call"
rigAssert "magic-coordinator, named in the one op, gives its verdict as the reviewer of last resort: the item goes back"    "$( < "$rigTmp/va2.rc" ):$( rigLoc dispatch-20261008T1500Z-vm2 )" 0:pending
rigEnv=( MDAT_SPAWN_AGENT=magic-tester )
rigOp "$rigTmp/va3" --accept-review --team-member keeper-myx dispatch-20261008T1500Z-vm --claim-checked "rig: the item was read"
rigEnv=()
rigAssert "a session naming the reviewer is refused"       "$( < "$rigTmp/va3.rc" ):$( rigLoc dispatch-20261008T1500Z-vm )" 1:review
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx )
rigOp "$rigTmp/va4" --accept-review --team-member keeper-myx dispatch-20261008T1500Z-vm --claim-checked "rig: the item was read"
rigEnv=()
rigAssert "the reviewer's own session accepts"             "$( < "$rigTmp/va4.rc" ):$( rigLoc dispatch-20261008T1500Z-vm )" 0:processed
rigReviewItem dispatch-20261008T1500Z-vc keeper-myx
rigOp "$rigTmp/vc1" --accept-review --team-member keeper-myx dispatch-20261008T1500Z-vc --claim-checked "rig: the item was read"
rigAssert "the console, naming the reviewer, gives that reviewer's verdict" "$( < "$rigTmp/vc1.rc" ):$( rigLoc dispatch-20261008T1500Z-vc )" 0:processed
rigReviewItem dispatch-20261008T1500Z-vc2 keeper-myx
rigOp "$rigTmp/vc2" --accept-review --team-member magic-coordinator dispatch-20261008T1500Z-vc2 --summary "last resort" --claim-checked "rig: the item was read"
rigAssert "magic-coordinator, reviewer of last resort"     "$( < "$rigTmp/vc2.rc" ):$( rigLoc dispatch-20261008T1500Z-vc2 ):$( rigDecisions "$rigData/board/processed/dispatch-20261008T1500Z-vc2.md" 'verdict: accepted: last resort' )" 0:processed:1
rigReviewItem dispatch-20261008T1500Z-vh human-owner
rigEnv=( MDAT_SPAWN_AGENT=keeper-myx )
rigOp "$rigTmp/vh1" --accept-review --team-member keeper-myx dispatch-20261008T1500Z-vh --claim-checked "rig: the item was read"
rigEnv=()
rigAssert "a human-owner item: no spawned session"         "$( < "$rigTmp/vh1.rc" ):$( rigLoc dispatch-20261008T1500Z-vh )" 1:review
rigOp "$rigTmp/vh2" --accept-review --team-member human-owner dispatch-20261008T1500Z-vh --claim-checked "rig: the item was read"
rigAssert "the human, at the console"                      "$( < "$rigTmp/vh2.rc" ):$( rigLoc dispatch-20261008T1500Z-vh )" 0:processed
rigReviewItem dispatch-20261008T1500Z-vs rig-rev-session
rigReviewItem dispatch-20261008T1500Z-vs2 rig-rev-session
rigEnv=( MDAT_SPAWN_AGENT=magic-tester MDAT_SPAWN_SESSION_ID=rig-other-session )
rigOp "$rigTmp/vs1" --accept-review --team-member magic-tester dispatch-20261008T1500Z-vs2 --claim-checked "rig: the item was read"
rigEnv=()
rigAssert "a session reviewer: another session is refused" "$( < "$rigTmp/vs1.rc" ):$( rigLoc dispatch-20261008T1500Z-vs2 )" 1:review
rigEnv=( MDAT_SPAWN_AGENT=magic-tester MDAT_SPAWN_SESSION_ID=rig-rev-session )
rigOp "$rigTmp/vs2" --accept-review --team-member magic-tester dispatch-20261008T1500Z-vs --claim-checked "rig: the item was read"
rigEnv=()
rigAssert "that session itself accepts"                    "$( < "$rigTmp/vs2.rc" ):$( rigLoc dispatch-20261008T1500Z-vs )" 0:processed
printf -- '---\nexecutors: keeper-myx\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig routine\n' > "$rigWs/.local/agents/members/keeper-myx/keeper-myx.rigcheck.routine.md"
rigReviewItem dispatch-20261008T1500Z-vr rigcheck.routine
rigOp "$rigTmp/vr1" --accept-review --team-member magic-tester dispatch-20261008T1500Z-vr --claim-checked "rig: the item was read"
rigAssert "a routine reviewer: a non-executor is refused"  "$( < "$rigTmp/vr1.rc" ):$( rigLoc dispatch-20261008T1500Z-vr )" 1:review
rigOp "$rigTmp/vr2" --accept-review --team-member keeper-myx dispatch-20261008T1500Z-vr --claim-checked "rig: the item was read"
rigAssert "the routine's executor accepts"                 "$( < "$rigTmp/vr2.rc" ):$( rigLoc dispatch-20261008T1500Z-vr )" 0:processed
rm -f "$rigWs/.local/agents/members/keeper-myx/keeper-myx.rigcheck.routine.md"

printf '%s ' "$( date +%s )" ; echo "-- 21. a verdict comes back at once: a child it restarted, which never ends, does not hold its caller --"
## The caller reads the verdict through a pipe, so it sees the end of the operation, never of a child it started.
rigPipedIn=/dev/null
rigPiped(){ ## result file, seconds allowed, DistroAgentsTools.fn.sh args... -> returned | waiting
	local pipedOut="$1" pipedLeft="$2" pipedPid ; shift 2
	( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigTmp" "${rigEnv[@]+"${rigEnv[@]}"}" \
		bash -c 'cd "$MMDAPP" && exec bash "$0" "$@"' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" < "$rigPipedIn" 2>&1 | cat > "$pipedOut" ) &
	pipedPid=$!
	while kill -0 "$pipedPid" 2> /dev/null && [ "$pipedLeft" -gt 0 ] ; do sleep 1 ; pipedLeft=$(( pipedLeft - 1 )) ; done
	if kill -0 "$pipedPid" 2> /dev/null ; then
		printf 'waiting' ; kill "$pipedPid" 2> /dev/null || :
	else
		printf 'returned'
	fi
}
## The stub claude never ends: it says it started, leaves its pid, and stays.
printf '%s\n' '#!/bin/sh' \
	'case "$1" in --version) echo "9.9.9 (rig claude)" ; exit 0 ;; auth) echo "{\"loggedIn\":true}" ; exit 0 ;; esac' \
	'printf "%s\n" "{\"type\":\"system\",\"subtype\":\"init\"}"' \
	'echo "$$" > "$RIG_TMP/never.pid"' \
	'exec sleep 600' > "$rigTmp/bin/claude"
chmod +x "$rigTmp/bin/claude"
rigRecord rig-old-nv spawn-succeeded "CRS00001:1700000100.000199" dispatch-20261008T1600Z-nv trk-rs-nv "cli: claude-native
cli-setting: $rigCliSetting
"
rigItem review dispatch-20261008T1600Z-nv rig-old-nv
mkdir -p "$rigTmp/.claude/projects/-rig-ws" && : > "$rigTmp/.claude/projects/-rig-ws/rig-old-nv.jsonl"
rm -f "$rigTmp/never.pid"
## From inside a session, as a coordinator gives a verdict: the child is then detached.
rigEnv=( RIG_TEMPLATE="$rigTemplate" MDAT_SPAWN_SESSION_ID=rig-parent-nv MDAT_SPAWN_AGENT=magic-coordinator )
rigAssert "a return that restarts a child which never ends comes back to its caller" \
	"$( rigPiped "$rigTmp/nv" 40 --return-review --team-member magic-coordinator dispatch-20261008T1600Z-nv --message "redo the rig step" )" returned
rigAssert "with what it did"                               "$( grep -c '^RETURN: restarted keeper-myx on dispatch-20261008T1600Z-nv, .*, resuming rig-old-nv$' "$rigTmp/nv" )" 1
rigWaitFor 40 test -s "$rigTmp/never.pid"
rigNever="" ; IFS= read -r rigNever 2> /dev/null < "$rigTmp/never.pid" || : ; rigProcNote $rigNever
rigAssert "while the child it restarted is still running"  "$( kill -0 "${rigNever:-0}" 2> /dev/null && printf running || printf gone )" running
## The other verdicts start no child: each returns at once beside a live one all the same.
for rigVerb in accept reject follow-up ; do
	rigLive "rig-live-nv-$rigVerb-$$"
	rigRecord "rig-live-nv-$rigVerb-$$" spawn-started CNV00001:1700000000.000900 "dispatch-20261008T1600Z-$rigVerb"
	rigItem review "dispatch-20261008T1600Z-$rigVerb" "rig-live-nv-$rigVerb-$$"
	rigTranscript "rig-live-nv-$rigVerb-$$"
done
sleep 1
rigAssert "accept comes back at once"                      "$( rigPiped "$rigTmp/nva" 40 --accept-review --team-member magic-coordinator dispatch-20261008T1600Z-accept --summary "good" --claim-checked "rig: the item was read" ):$( rigLoc dispatch-20261008T1600Z-accept )" returned:processed
rigAssert "reject comes back at once"                      "$( rigPiped "$rigTmp/nvr" 40 --reject-review --team-member magic-coordinator dispatch-20261008T1600Z-reject --message "start over" ):$( rigLoc dispatch-20261008T1600Z-reject )" returned:pending
printf -- '---\ntype: task\n---\n\nthe one thing left\n' > "$rigTmp/nv.follow"
rigPipedIn="$rigTmp/nv.follow"
rigAssert "follow-up comes back at once"                   "$( rigPiped "$rigTmp/nvf" 40 --follow-up-review --team-member magic-coordinator dispatch-20261008T1600Z-follow-up task-20261008T1700Z-rig-nv --from-stdin ):$( rigLoc task-20261008T1700Z-rig-nv )" returned:pending
rigPipedIn=/dev/null
rigEnv=()
## A claude that ends at once stands in before the child is ended: the close retries a child with no handback.
printf '%s\n' '#!/bin/sh' \
	'case "$1" in --version) echo "9.9.9 (rig claude)" ; exit 0 ;; auth) echo "{\"loggedIn\":true}" ; exit 0 ;; esac' \
	'printf "📦 PostHandback\n" >&2' \
	'printf "%s\n" "{\"type\":\"system\",\"subtype\":\"init\"}" "{\"type\":\"result\",\"subtype\":\"success\",\"result\":\"rig\"}"' > "$rigTmp/bin/claude"
[ -z "$rigNever" ] || rigProcSignal TERM "$rigNever" || :
rigWaitFor 60 test -f "$rigData/board/review/dispatch-20261008T1600Z-nv.md"
rigWaitFor 30 test ! -d "$rigWs/.local/agents/spawned/trk-rs-nv/input"
## Its sandbox input is read-only while it stands: writable again, so this check's tree can go.
chmod -R u+w "$rigWs/.local/agents/spawned/trk-rs-nv" 2> /dev/null || :

printf '%s ' "$( date +%s )" ; echo "-- 22. a brief for another agent over the plain-language floor is written and reported, never held back --"
rigLongText='one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty twentyone twentytwo twentythree twentyfour twentyfive twentysix; with a semicolon.'
rigLive rig-live-fl-$$
rigRecord rig-live-fl-$$ spawn-started CFL00001:1700000000.000950 dispatch-20261008T1600Z-fl
rigItem review dispatch-20261008T1600Z-fl rig-live-fl-$$
rigTranscript rig-live-fl-$$
sleep 1
rigOp "$rigTmp/fl" --return-review --team-member magic-coordinator dispatch-20261008T1600Z-fl --message "$rigLongText"
rigAssert "a verdict's text to a child, over the floor, is delivered" "$( < "$rigTmp/fl.rc" ):$( grep -c 'RETURN: delivered to keeper-myx in CFL00001' "$rigTmp/fl" ):$( grep -c 'twentysix; with a semicolon' "$rigTmp/bodies" )" 0:1:1
rigAssert "and its item carries it"                        "$( grep -c -x -F "$rigLongText" "$rigData/board/running/dispatch-20261008T1600Z-fl.md" )" 1
rigAssert "and it is never returned as a correction"       "$( grep -c '^CORRECTION' "$rigTmp/fl" )" 0
## The same text: the tooling's own send is sent and reported, a member's own is held back to be corrected.
rigOp "$rigTmp/fl2" --intern-op-comms-slack-send-message magic-coordinator CFL00001:1700000000.000950 --identity-bot --address-to keeper-myx "$rigLongText"
rigAssert "a send of the tooling's own, over the floor, is sent and reported" \
	"$( < "$rigTmp/fl2.rc" ):$( grep -c 'IT WAS WRITTEN ANYWAY' "$rigTmp/fl2" ):$( grep -c '^SENT_MESSAGE_TS=' "$rigTmp/fl2" ):$( grep -c '^CORRECTION' "$rigTmp/fl2" )" 0:1:1:0
rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigOp "$rigTmp/fl3" --slack-send-message --team-member magic-coordinator CFL00001:1700000000.000950 "$rigLongText"
rigEnv=()
rigAssert "a member's own send of the same text is not sent: a correction, with its own code" \
	"$( < "$rigTmp/fl3.rc" ):$( grep -c '^CORRECTION: ' "$rigTmp/fl3" ):$( grep -c '^- word-cap: ' "$rigTmp/fl3" ):$( grep -c '^- semicolon: ' "$rigTmp/fl3" ):$( grep -c -x 'NEXT: rewrite the sentences or paragraphs named above and send the message again' "$rigTmp/fl3" ):$( rigPosts )" 6:1:1:1:1:0

printf '%s ' "$( date +%s )" ; echo "-- 23. an accept names what the reviewer checked for each claim; a close ends a record whose work is not accepted --"
rigReviewItem dispatch-20261008T1800Z-ck1 magic-coordinator
rigOp "$rigTmp/ck1" --accept-review --team-member magic-coordinator dispatch-20261008T1800Z-ck1 --summary "no claim line"
rigAssert "an accept with no --claim-checked is refused, the item stays in review, no accepted line is written" \
	"$( < "$rigTmp/ck1.rc" ):$( rigLoc dispatch-20261008T1800Z-ck1 ):$( rigDecisions "$rigData/board/review/dispatch-20261008T1800Z-ck1.md" 'verdict: accepted' )" 1:review:0
rigAssert "the refusal says what was wrong, then the working call, then where an unchecked claim goes, in that order" \
	"$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/board/AgentsReviewRefusalOrder.awk" "$rigTmp/ck1" )" 1
rigAssert "the refusal asks for what the reviewer read or ran itself for each claim" \
	"$( grep -c -F 'what the reviewer read or ran itself' "$rigTmp/ck1" ):$( grep -c -F '<what you read or ran yourself for one claim>' "$rigTmp/ck1" )" 1:1
rigOp "$rigTmp/ck2" --accept-review --team-member magic-coordinator dispatch-20261008T1800Z-ck1 --claim-checked "   " --summary "a blank claim line"
rigAssert "a blank --claim-checked is no claim line: refused, the item stays in review" "$( < "$rigTmp/ck2.rc" ):$( rigLoc dispatch-20261008T1800Z-ck1 )" 1:review
rigOp "$rigTmp/ck3" --return-review --team-member magic-coordinator dispatch-20261008T1800Z-ck1 --claim-checked "read the file" --message "redo it"
rigAssert "--claim-checked belongs to the accept alone: a return that carries one is refused" "$( < "$rigTmp/ck3.rc" ):$( rigLoc dispatch-20261008T1800Z-ck1 )" 1:review
rigOp "$rigTmp/ck4" --accept-review --team-member magic-coordinator dispatch-20261008T1800Z-ck1 --claim-checked "read lines 1 to 20 of the changed file" --claim-checked "ran the touched operation from a fresh process" --summary "both claims read"
rigAssert "an accept with two --claim-checked lines is accepted: processed, the verdict line kept" \
	"$( < "$rigTmp/ck4.rc" ):$( rigLoc dispatch-20261008T1800Z-ck1 ):$( rigDecisions "$rigData/board/processed/dispatch-20261008T1800Z-ck1.md" 'verdict: accepted: both claims read' )" 0:processed:1
rigAssert "and both lines are on the item, one Decisions line each" \
	"$( rigDecisions "$rigData/board/processed/dispatch-20261008T1800Z-ck1.md" 'review: claim-checked: read lines 1 to 20 of the changed file' ):$( rigDecisions "$rigData/board/processed/dispatch-20261008T1800Z-ck1.md" 'review: claim-checked: ran the touched operation from a fresh process' )" 1:1
printf -- '---\ntype: task\nowner: keeper-myx\n---\n\n# rig tracked task\n' | rigOwnerBoardPut running task-20261008T1800Z-rigtrk.md
rigItem review dispatch-20261008T1800Z-cl1 "" 'review-reason: ended-without-handback
tracks: task-20261008T1800Z-rigtrk
'
rigOp "$rigTmp/cl1" --close-review --team-member magic-coordinator dispatch-20261008T1800Z-cl1
rigAssert "a close with no --reason is refused, and the refusal names the working call" \
	"$( < "$rigTmp/cl1.rc" ):$( rigLoc dispatch-20261008T1800Z-cl1 ):$( grep -c -F -- '--close-review --team-member magic-coordinator dispatch-20261008T1800Z-cl1 --reason' "$rigTmp/cl1" )" 1:review:1
rigOp "$rigTmp/cl2" --close-review --team-member magic-coordinator dispatch-20261008T1800Z-cl1 --reason "  "
rigAssert "a blank --reason is none: refused, the item stays in review" "$( < "$rigTmp/cl2.rc" ):$( rigLoc dispatch-20261008T1800Z-cl1 )" 1:review
rigOp "$rigTmp/cl3" --close-review --team-member magic-coordinator dispatch-20261008T1800Z-cl1 --reason "the run ended with no handback"
rigAssert "a close of an item that ended with no handback moves it to processed" "$( < "$rigTmp/cl3.rc" ):$( rigLoc dispatch-20261008T1800Z-cl1 )" 0:processed
rigAssert "its Decisions line reads closed: <reason> and the word accepted is nowhere on the item" \
	"$( rigDecisions "$rigData/board/processed/dispatch-20261008T1800Z-cl1.md" 'verdict: closed: the run ended with no handback' ):$( LC_ALL=C grep -c -i 'accepted' "$rigData/board/processed/dispatch-20261008T1800Z-cl1.md" )" 1:0
rigAssert "the verdict line the op prints says closed, never accepted" "$( grep -c -x 'VERDICT: dispatch-20261008T1800Z-cl1 closed -> processed' "$rigTmp/cl3" ):$( LC_ALL=C grep -c -i 'accepted' "$rigTmp/cl3" )" 1:0
rigAssert "a close never changes the tracked task: it stays in running, with no accepted line" \
	"$( rigLoc task-20261008T1800Z-rigtrk ):$( LC_ALL=C grep -c -i 'accepted' "$rigData/board/running/task-20261008T1800Z-rigtrk.md" 2> /dev/null || : )" running:0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ REVIEW FLOW CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'REVIEW_FLOW: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
