#!/usr/bin/env bash
## Behavioural check on accept releasing the child: --move-to-processed moving an
## item whose spawn-id names a live spawn sends DISMISSED, addressed to that spawn's own
## member, into its session thread -- the message AgentsDismissalMatch.awk recognises, so
## the child's Wait returns WAIT-RESULT: DISMISSED. Every case where nothing can be sent
## still moves the item and says why. S6.27 stage 4: an accept closes the frame it reviews, and a run
## whose session still holds a frame that asks for work stays live, while the same accept on a session's
## last frame dismisses it as before. The stub is the coordinator's; the review flow calls its
## implementation, the in-context helper AgentsToolsBoardToProcessed, for a member reviewer. A fake `curl` first on PATH logs each Slack call and
## opens no socket; a ps beside it lists the rig's own runs only; the board, sandboxes and workspace are this rig's own temp tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigLib="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigFixture="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-copy.include.sh" || rigRefuse "the rig's copy helper is missing from the package: sh-test/check-fixtures/rig-copy.include.sh"
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
[ -f "$rigFixture" ] || rigRefuse "the fake curl fixture is missing: $rigFixture"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set, so the rig has no workspace temp folder}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBoardAcceptDismissCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap '[ -n "${KEEP_RIG:-}" ] || rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigWs="$rigTmp/ws"
rigSpawned="$rigWs/.local/agents/spawned"
mkdir -p "$rigWs/.local/.agents" "$rigSpawned" "$rigTmp/bin"
cp "$rigFixture" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "could not install the fake curl"
## THE RIG'S OWN PROCESS LIST. A spawn is found running by a process list read from the host
## (ps -A). A rig that read the real one would take whatever command line of this host holds
## one of its ids for a run of its own, and another copy of this check for its own. So the ps
## first on PATH answers the whole-host listing from the rig's own list, beside it, one
## `<pid> <command line>` line a process, and hands every other call to the real ps.
rigRealTool ps "$rigTmp/bin/ps.real" || rigRefuse "no ps on PATH to hand the other calls to"
: > "$rigTmp/ps.list"
cat > "$rigTmp/bin/ps" <<'RIGPS'
#!/bin/sh
case " $* " in
	*" -A "*)
		case "$*" in
			*pid=*) cat "${0%/*}/../ps.list" 2> /dev/null ;;
			*) sed 's/^[^ ]* //' "${0%/*}/../ps.list" 2> /dev/null ;;
		esac
		exit 0
	;;
esac
exec "${0%/*}/ps.real" "$@"
RIGPS
chmod +x "$rigTmp/bin/ps"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
## The sender and the child as members of this rig workspace: a send refuses a member it has no skill directory for.
for rigMember in magic-coordinator keeper-myx ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
done
rigHost="$( hostname -s 2>/dev/null )" || rigHost="unknown"

rigPassCount=0
rigFailCount=0
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="${rigWs:-$rigTmp/ws}" rigOwnerData="${rigData:-${rigD:-${rigStore:-${rigOut:-$rigTmp/data}}}}" rigOwnerHome="${rigHome:-$rigTmp/home}" rigOwnerSkills="${rigSkills:-$rigTmp/skills}"
rigOwnerBoardReady
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One accept, guarded to this rig's own trees, the fake curl first on PATH; output into <result>, rc into <result>.rc.
## RIG_ACCEPT_OP (default --move-to-processed) by RIG_ACCEPT_WHO (default magic-coordinator),
## from a session acting as RIG_AGENT when set.
rigAccept(){ ## result file, item filename, from state
	: > "$rigTmp/calls" ; : > "$rigTmp/bodies"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_FN="$rigFn" RIG_SCENARIO="$rigTmp" ${RIG_AGENT:+MDAT_SPAWN_AGENT="$RIG_AGENT"} \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "${RIG_ACCEPT_OP:---move-to-processed}" --team-member "${RIG_ACCEPT_WHO:-magic-coordinator}" "$2" --from-state:"$3" > "$1" 2>&1
	printf '%s' "$?" > "$1.rc"
}
## The review flow's own call: the in-context helper, run inside the tool's set-up context
## (--intern-mcp-execute), by <member> from a session acting as RIG_AGENT when set.
rigAcceptHelper(){ ## result file, item filename, from state, member
	: > "$rigTmp/calls" ; : > "$rigTmp/bodies"
	printf '%s\n' 'type AgentsToolsBoardToProcessed > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardMoves.include"' \
		'AgentsToolsBoardToProcessed "$RIG_A_WHO" "$RIG_A_ITEM" --from-state:"$RIG_A_STATE"' \
	| env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_FN="$rigFn" RIG_SCENARIO="$rigTmp" ${RIG_AGENT:+MDAT_SPAWN_AGENT="$RIG_AGENT"} \
		RIG_A_WHO="$4" RIG_A_ITEM="$2" RIG_A_STATE="$3" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec bash "$RIG_FN" --intern-mcp-execute
		' rig > "$1" 2>&1
	printf '%s' "$?" > "$1.rc"
}
## Every accept needs its item's two reads on record, so every item here carries its own
## Decisions section and both reads, one a review line of the cycle it stands in.
rigItem(){ ## state, item filename, spawn-id or empty
	printf -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-succeeded\n%s---\n\n# rig dispatch\n\n## Decisions\n<!-- decisions-of: %s -->\n\n- 2026-01-01T00:00Z magic-coordinator review: conventions: magic-librarian:rig-conventions\n- 2026-01-01T00:00Z magic-coordinator review: code: magic-tester:rig-code\n' "${3:+spawn-id: $3
}" "${2%.md}" | rigOwnerBoardPut "$1" "$2"
}
rigRecord(){ ## spawn-id, status, host, session-thread or empty
	mkdir -p "$rigSpawned/$1" "$rigWs/.local/agents/sessions/$1"
	[ -z "${4:-}" ] || printf '%s\n' "$4" > "$rigWs/.local/agents/sessions/$1/session.thread"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nowner: keeper-myx\nstatus: %s\n%sspawns: rig\n---\n' "$1" "$1" "$3" "$2" "${4:+session-thread: $4
}" > "$rigSpawned/$1/$1.spawn.md"
}
rigMark(){ ## spawn id -- what its tooling dismissal mark holds, or `none`
	if [ -f "$rigWs/.local/agents/sessions/$1/dismissed" ] ; then
		LC_ALL=C head -1 "$rigWs/.local/agents/sessions/$1/dismissed"
	else
		printf 'none'
	fi
}
rigPosts(){ LC_ALL=C grep -c '^chat.postMessage ' "$rigTmp/calls" ; }
rigAcceptLine(){ LC_ALL=C grep -m1 '^ACCEPT-DISMISS: ' "$1" | LC_ALL=C sed -E 's/^(ACCEPT-DISMISS: (sent DISMISSED|not done)).*/\1/' ; }

echo "-- live child on this host: accept dismisses it through the tooling's own state --"
rigLiveSpawn="rig-live-$$-a1b2"
## The stand-in child: a line of the rig's process list that runs as the spawn, its own --session-id word.
printf '900001 rig-run --session-id %s\n' "$rigLiveSpawn" > "$rigTmp/ps.list"
[ "$( PATH="$rigTmp/bin:$PATH" ps -A -ww -o args= | LC_ALL=C grep -c -F -- "--session-id $rigLiveSpawn" )" = 1 ] || rigRefuse "the stand-in child is not in the rig's process list, so liveness would not be measured"
rigRecord "$rigLiveSpawn" spawn-started "$rigHost" CRIGSESS1:1700000000.000100
rigItem review dispatch-rig-live.md "$rigLiveSpawn"
rigAccept "$rigTmp/o1" dispatch-rig-live.md review
rigAssert "the move succeeds"                              "$( cat "$rigTmp/o1.rc" )" 0
rigAssert "the item lands in board/processed"              "$( [ -f "$rigData/board/processed/dispatch-rig-live.md" ] && echo yes )" yes
rigAssert "the op reports the dismissal"                   "$( rigAcceptLine "$rigTmp/o1" )" "ACCEPT-DISMISS: sent DISMISSED"
rigAssert "the run carries its dismissal mark"             "$( rigMark "$rigLiveSpawn" )" "magic-coordinator (the accept of dispatch-rig-live.md)"
rigAssert "and nothing was posted to it"                   "$( rigPosts )" 0
rigAssert "the session chat file records it"               "$( LC_ALL=C grep -c 'DISMISSED' "$rigWs/.local/agents/sessions/$rigLiveSpawn/session.chat" 2> /dev/null || : )" 1
## The block as the child's Wait would read it, judged by the one dismissal rule that Wait uses.
rigAssert "the child's Wait reads the block as its dismissal" \
	"$( { printf 'WAIT-RESULT: RECEIVED\n' ; LC_ALL=C awk '{ if ( $0 ~ /^# via / ) { if ( open ) { print "# --- end ---" ; } ; print "# arrived on: " substr($0, 7) ; print "# --- what that source holds now follows ---" ; open = 1 ; next ; } ; print ; } END { if ( open ) { print "# --- end ---" ; } ; }' "$rigWs/.local/agents/sessions/$rigLiveSpawn/session.chat" ; } | dismissalMember=keeper-myx LC_ALL=C awk -f "$rigLib/questions/AgentsDismissalMatch.awk" -f "$rigLib/harness/AgentsHarnessWaitDismissed.awk" > /dev/null && echo dismissed )" dismissed
rigAssert "it dismisses no other member"                   \
	"$( { printf 'WAIT-RESULT: RECEIVED\n' ; cat "$rigWs/.local/agents/sessions/$rigLiveSpawn/session.chat" ; } | dismissalMember=magic-tester LC_ALL=C awk -f "$rigLib/questions/AgentsDismissalMatch.awk" -f "$rigLib/harness/AgentsHarnessWaitDismissed.awk" > /dev/null && echo dismissed )" ""

echo "-- child on another host: liveness unmeasurable here, so it is dismissed too --"
rigRecord rig-foreign-c3d4 spawn-started rig-other-host CRIGSESS2:1700000000.000300
rigItem review dispatch-rig-foreign.md rig-foreign-c3d4
rigAccept "$rigTmp/o2" dispatch-rig-foreign.md review
rigAssert "the move succeeds"                              "$( cat "$rigTmp/o2.rc" )" 0
rigAssert "the op reports the dismissal"                   "$( rigAcceptLine "$rigTmp/o2" )" "ACCEPT-DISMISS: sent DISMISSED"

echo "-- nothing to do: the move still succeeds and says why --"
rigRecord rig-ended-e5f6 spawn-succeeded "$rigHost" CRIGSESS3:1700000000.000400
rigItem review dispatch-rig-ended.md rig-ended-e5f6
rigAccept "$rigTmp/o3" dispatch-rig-ended.md review
rigAssert "ended child: the move succeeds"                 "$( cat "$rigTmp/o3.rc" )" 0
rigAssert "ended child: the item lands in processed"       "$( [ -f "$rigData/board/processed/dispatch-rig-ended.md" ] && echo yes )" yes
rigAssert "ended child: nothing posted"                    "$( rigPosts )" 0
rigAssert "ended child: no mark is written"                "$( rigMark rig-ended-e5f6 )" "none"
rigAssert "ended child: the op says it has ended"          "$( LC_ALL=C grep -c '^ACCEPT-DISMISS: not done: spawn rig-ended-e5f6 has already ended' "$rigTmp/o3" )" 1

rigRecord rig-gone-a7b8 spawn-started "$rigHost" CRIGSESS4:1700000000.000500
rigItem review dispatch-rig-gone.md rig-gone-a7b8
rigAccept "$rigTmp/o4" dispatch-rig-gone.md review
rigAssert "process gone: the move succeeds"                "$( cat "$rigTmp/o4.rc" )" 0
rigAssert "process gone: nothing posted"                   "$( rigPosts )" 0
rigAssert "process gone: the op says it is not running"    "$( LC_ALL=C grep -c '^ACCEPT-DISMISS: not done: spawn rig-gone-a7b8 is not running on this host' "$rigTmp/o4" )" 1

## The same, with its spawn id still standing on another process's command line: inside the
## path of its folder, and quoted in that process's brief. A run is its own --session-id or
## --resume word alone (AgentsToolsRunWords), so that line is no run of this child.
rigRecord rig-held-e1f2 spawn-started "$rigHost" CRIGSESS6:1700000000.000600
rigItem review dispatch-rig-held.md rig-held-e1f2
printf '900002 claude --add-dir %s/rig-held-e1f2/input --session-id rig-other-run-0a1b --agent keeper-myx Readable %s/rig-held-e1f2/input, as said by --session-id rig-held-e1f2\n' "$rigSpawned" "$rigSpawned" >> "$rigTmp/ps.list"
rigAccept "$rigTmp/o7" dispatch-rig-held.md review
rigAssert "process gone, its id on another's line: the move succeeds" "$( cat "$rigTmp/o7.rc" )" 0
rigAssert "process gone, its id on another's line: nothing posted, and the op says it is not running" \
	"$( rigPosts ):$( LC_ALL=C grep -c '^ACCEPT-DISMISS: not done: spawn rig-held-e1f2 is not running on this host' "$rigTmp/o7" )" "0:1"

rigRecord rig-nothread-c9d0 spawn-started rig-other-host ""
rigItem review dispatch-rig-nothread.md rig-nothread-c9d0
rigAccept "$rigTmp/o5" dispatch-rig-nothread.md review
rigAssert "no thread: the move succeeds"                   "$( cat "$rigTmp/o5.rc" )" 0
rigAssert "no thread: nothing posted"                      "$( rigPosts )" 0
rigAssert "no thread: it is dismissed all the same"        "$( rigMark rig-nothread-c9d0 )" "magic-coordinator (the accept of dispatch-rig-nothread.md)"

rigItem review dispatch-rig-unlinked.md ""
rigAccept "$rigTmp/o6" dispatch-rig-unlinked.md review
rigAssert "no spawn: the move succeeds"                    "$( cat "$rigTmp/o6.rc" )" 0
rigAssert "no spawn: the op says no record was found"      "$( LC_ALL=C grep -c '^ACCEPT-DISMISS: not done: no spawn record found' "$rigTmp/o6" )" 1

echo "-- a same-state edit of a processed item is not an accept --"
rigAccept "$rigTmp/o7" dispatch-rig-live.md processed
rigAssert "the edit succeeds"                              "$( cat "$rigTmp/o7.rc" )" 0
rigAssert "no ACCEPT-DISMISS line, nothing posted"         "$( LC_ALL=C grep -c '^ACCEPT-DISMISS: ' "$rigTmp/o7" ):$( rigPosts )" 0:0

echo "-- who accepts: the coordinator's stub, or the review flow's own implementation --"
rigItem review dispatch-rig-who.md ""
RIG_AGENT=keeper-myx rigAccept "$rigTmp/o8" dispatch-rig-who.md review
rigAssert "the coordinator's stub from another member's session is refused, the item stays" "$( cat "$rigTmp/o8.rc" ):$( [ -f "$rigData/board/review/dispatch-rig-who.md" ] && echo stays ):$( LC_ALL=C grep -c "move-to-processed is magic-coordinator's only" "$rigTmp/o8" )" 1:stays:1
RIG_AGENT=keeper-myx rigAcceptHelper "$rigTmp/o9" dispatch-rig-who.md review keeper-myx
rigAssert "the review flow's implementation helper accepts it for that member's own review" "$( cat "$rigTmp/o9.rc" ):$( [ -f "$rigData/board/processed/dispatch-rig-who.md" ] && echo processed )" 0:processed

echo "-- S6.27 stage 4: an accept closes the frame it reviews, and a frame below it keeps the run live --"
## The record carries the session's stack: the top frame `current`, one `open` below it. The accept closes the top,
## the open one still asks for work, so the run is not dismissed and stays live (design lines 257 to 265).
rigRecordWithStack(){ ## spawn-id, the routine-stack lines
	mkdir -p "$rigSpawned/$1" "$rigWs/.local/agents/sessions/$1"
	{
		printf -- '---\nsession-id: %s\nspawn-id: %s\nhost: %s\nowner: keeper-myx\nstatus: spawn-started\n' "$1" "$1" "$rigHost"
		printf 'routine-stack: %s\n' $2
		printf -- '---\n'
	} > "$rigSpawned/$1/$1.spawn.md"
}
rigFramesOf(){ ## spawn id -- the frames its record holds, joined
	LC_ALL=C awk '$0 == "---" { if ( ++d == 2 ) exit ; next ; } d == 1 && index( $0, "routine-stack: " ) == 1 { printf "%s%s", ( n++ ? " -> " : "" ), substr( $0, 16 ) ; }' "$rigSpawned/$1/$1.spawn.md" 2> /dev/null
}
## Both stand-in runs go into the rig's process list before the first accept, because the tooling keeps a
## read of that list for 10 s: a pid added between two calls is invisible to the second.
rigLiveSpawn2="rig-stack-$$-b2c3"
rigLiveSpawn3="rig-stack-$$-c4d5"
printf '900003 rig-run --session-id %s\n900004 rig-run --session-id %s\n' "$rigLiveSpawn2" "$rigLiveSpawn3" >> "$rigTmp/ps.list"
rigRecordWithStack "$rigLiveSpawn2" "rig-a.routine.md:current rig-b.routine.md:open"
rigItem review dispatch-rig-stack.md "$rigLiveSpawn2"
rigAccept "$rigTmp/o10" dispatch-rig-stack.md review
rigAssert "the move succeeds and the item lands in processed"  "$( cat "$rigTmp/o10.rc" ):$( [ -f "$rigData/board/processed/dispatch-rig-stack.md" ] && echo yes )" "0:yes"
rigAssert "the accept says the run keeps its session, and why" "$( LC_ALL=C grep -c '^ACCEPT-DISMISS: not done: the run keeps its session, because 1 frame(s) still ask for work' "$rigTmp/o10" )" 1
rigAssert "the frame it reviewed is done, and the open one stays open" "$( rigFramesOf "$rigLiveSpawn2" )" "rig-a.routine.md:done -> rig-b.routine.md:open"
rigAssert "so the run carries no dismissal mark"               "$( rigMark "$rigLiveSpawn2" )" "none"
rigAssert "and nothing was posted to it"                       "$( rigPosts )" 0

## The control: the same record with one frame. The accept closes it, nothing asks for work, and the run is dismissed
## as any run was before the stack existed. Without this, the case above would pass on an accept that never dismissed.
rigRecordWithStack "$rigLiveSpawn3" "rig-a.routine.md:current"
rigItem review dispatch-rig-stack-one.md "$rigLiveSpawn3"
rigAccept "$rigTmp/o11" dispatch-rig-stack-one.md review
rigAssert "control: the last frame closes, so it is dismissed"  "$( rigAcceptLine "$rigTmp/o11" )" "ACCEPT-DISMISS: sent DISMISSED"
rigAssert "control: its frame reads done"                      "$( rigFramesOf "$rigLiveSpawn3" )" "rig-a.routine.md:current"
rigAssert "control: nothing is written into a stack that holds no frame asking for work" \
	"$( LC_ALL=C grep -c 'routine-stack-close' "$rigSpawned/$rigLiveSpawn3/$rigLiveSpawn3.spawn.md" 2> /dev/null || : )" 0
rigAssert "control: and it carries its dismissal mark"         "$( rigMark "$rigLiveSpawn3" )" "magic-coordinator (the accept of dispatch-rig-stack-one.md)"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BOARD ACCEPT DISMISS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'BOARD_ACCEPT_DISMISS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
