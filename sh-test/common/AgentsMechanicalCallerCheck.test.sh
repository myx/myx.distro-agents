#!/usr/bin/env bash
## Behavioural check that a mechanical operation refuses no caller by its name: seven operations compared the caller's
## name to magic-coordinator, so the console and every operation that calls one mechanically met a refusal. Each now
## meets the caller rule the tree already holds (AgentsToolsCallerCheck): a call from no member session passes,
## and only a spawned session acting as another member is refused. Held, offline, against a temp store and workspace:
##   1. the console reaches each of the seven, through each operation's own checks
##   2. a spawned member's session reaches each, naming itself
##   3. a spawned session acting as another member is still refused at all seven, one arm each
##   4. the front table: the five names with a row read member, the other two have no row at all
##   5. control: a name that is still the coordinator's is refused through the same door, so a green here is no
##      refusal of nothing
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTools="$rigPkg/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTools" ] || rigRefuse "the dispatcher is not at the origin this workspace resolves: $rigTools"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMechanicalCallerCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home" rigSkills="$rigTmp/skills"
mkdir -p "$rigWs/.local/.agents" "$rigHome" "$rigData/board/pending" "$rigData/inboxes/magic-coordinator/incoming" "$rigData/trash"
mkdir -p "$rigSkills/magic-tester" "$rigSkills/magic-coordinator" "$rigSkills/keeper-rig"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-tester/magic-tester.basic.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/keeper-rig/keeper-rig.basic.md"
: > "$rigWs/.local/.agents/magic-team.agent.env"
mkdir -p "$rigWs/.local/agents/pending/closed"

. "$rigPkg/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1

## The state note --send-report stamps and --state-note-read prints, with a stamp inside the hour so the report is not due.
rigNote="note-20260809T155000Z-heartbeat-state-and-lock.md"
printf -- '---\ntype: note\nstate: heartbeat-running\nrecheck-date: 2001-01-01 00:00 +0000\nsession-id: rig\nlast-test-email-sent: %s\n---\n\nrig state\n' "$( date -u +%Y-%m-%dT%H:%M:%SZ )" > "$rigTmp/note-body" || rigRefuse "the state note's body could not be written"
rigStoreItem "$rigTmp" "$rigData" "$rigWs" magic-coordinator "inbox magic-coordinator $rigNote" "$rigTmp/note-body" \
	|| rigRefuse "the state note could not be written through the inbox writer"
## A closed plain-question record, the one --amend-pending-reply corrects.
rigRecord="11111111-0000-0000-0000-000000000001"
printf -- '---\ntype: pending-reply\nstatus: reply-received\nowner: magic-tester\n---\n\n# Question\n\nbody\n' > "$rigWs/.local/agents/pending/closed/$rigRecord.md"
rigItem="task-20261211T000000Z-rig.md"
rigMove="task-20261211T000001Z-rig-move.md"
rigHold="task-20261211T000002Z-rig-hold.md"
printf -- '---\ntype: task\nfrom: rig\n---\nbody\n' > "$rigTmp/item-body" || rigRefuse "the item body could not be written"
for rigOne in "$rigItem" "$rigMove" "$rigHold" ; do
	rigStoreItem "$rigTmp" "$rigData" "$rigWs" magic-coordinator "board pending $rigOne" "$rigTmp/item-body" \
		|| rigRefuse "the board item $rigOne could not be written through the board writer"
done

rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
## One call: guarded so the store and the workspace are inside the rig, and the child refuses to run outside it.
rigOp(){ ## result file, spawned member (empty for the console), stdin text, tool file name, its arguments...
	local opOut="$1" opAgent="$2" opStdin="$3" opTool="$4"
	shift 4
	printf '%s' "$opStdin" | env -i HOME="$rigHome" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_WORKSPACE_MODE=team-rig ${opAgent:+MDAT_SPAWN_AGENT="$opAgent"} \
		RIG_TMP="$rigTmp" RIG_TOOL="$rigTools" RIG_TOOL_NAME="$opTool" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$HOME" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "${MDLT_ORIGIN}/myx/myx.distro-agents/sh-scripts/${RIG_TOOL_NAME}.fn.sh" "$@"
		' rig "$@" > "$opOut" 2>&1
	printf '%s' "$?" > "$opOut.rc"
}
rigHolds(){ ## result file, fixed text -- yes when the file holds it
	LC_ALL=C grep -q -F -- "$2" "$1" && printf yes || printf no
}
## Every wording the caller-identity guard answered with, as one pattern.
rigOwnerHits(){ ## result file
	LC_ALL=C grep -c -E "no other owner|only magic-coordinator writes the board|only magic-coordinator amends|only magic-coordinator applies|is magic-coordinator's only" "$1" || :
}

echo "-- 1. the console reaches each of the seven, through its own checks --"
rigOp "$rigTmp/c-repair" "" "" DistroAgentsTools --repair-team-data-checkout
rigAssert "--repair-team-data-checkout is not refused for its caller" "$( rigOwnerHits "$rigTmp/c-repair" )" 0
rigAssert "and reaches its own repository check"                     "$( rigHolds "$rigTmp/c-repair" 'is not in a git repository git can use' )" yes
rigOp "$rigTmp/c-trash" "" "" DistroAgentsItems --trash-board-item "$rigItem" --from-state:pending
rigAssert "--trash-board-item is not refused for its caller"         "$( rigOwnerHits "$rigTmp/c-trash" )" 0
rigAssert "and trashes the item into trash/"                         "$( cat "$rigTmp/c-trash.rc" ):$( [ -e "$rigData/board/pending/$rigItem" ] && printf left || printf gone ):$( [ -f "$rigData/trash/$rigItem" ] && printf trash || printf none )" "0:gone:trash"
rigOp "$rigTmp/c-read" "" "" DistroAgentsTools --state-note-read
rigAssert "--state-note-read is not refused for its caller"          "$( rigOwnerHits "$rigTmp/c-read" )" 0
rigAssert "and prints the state note"                                "$( cat "$rigTmp/c-read.rc" ):$( rigHolds "$rigTmp/c-read" 'rig state' )" "0:yes"
rigOp "$rigTmp/c-report" "" "" DistroAgentsTesting --send-report
rigAssert "--send-report is not refused for its caller"              "$( rigOwnerHits "$rigTmp/c-report" )" 0
rigAssert "and reaches the state note's own due check"               "$( cat "$rigTmp/c-report.rc" ):$( rigHolds "$rigTmp/c-report" 'NOT_DUE:last-test-email-sent=' )" "0:yes"
rigOp "$rigTmp/c-upsert" "" "" DistroAgentsTools --intern-op-state-note-upsert magic-tester
rigAssert "--intern-op-state-note-upsert is not refused for its caller" "$( rigOwnerHits "$rigTmp/c-upsert" )" 0
rigAssert "and reaches its own empty-content guard"                  "$( rigHolds "$rigTmp/c-upsert" 'empty content -- refusing to erase the stored state note' )" yes
rigOp "$rigTmp/c-amend" "" "" DistroAgentsQuestions --amend-pending-reply "$rigRecord" --verdict "corrected" --reason "rig"
rigAssert "--amend-pending-reply is not refused for its caller"      "$( rigOwnerHits "$rigTmp/c-amend" )" 0
rigAssert "and amends the record"                                    "$( cat "$rigTmp/c-amend.rc" ):$( rigHolds "$rigTmp/c-amend" "AMENDED $rigRecord" )" "0:yes"
rigOp "$rigTmp/c-rec" "" "" DistroAgentsQuestions --reconcile-answered-status --apply
rigAssert "--reconcile-answered-status --apply is not refused for its caller" "$( rigOwnerHits "$rigTmp/c-rec" )" 0
rigAssert "and reaches its own scan"                                 "$( cat "$rigTmp/c-rec.rc" ):$( rigHolds "$rigTmp/c-rec" 'STATUS-NONE' )" "0:yes"

echo "-- 2. a spawned member's session reaches each, naming itself --"
rigOp "$rigTmp/m-repair" magic-tester "" DistroAgentsTools --repair-team-data-checkout --team-member magic-tester
rigAssert "--repair-team-data-checkout reaches its repository check"  "$( cat "$rigTmp/m-repair.rc" ):$( rigOwnerHits "$rigTmp/m-repair" ):$( rigHolds "$rigTmp/m-repair" 'is not in a git repository git can use' )" "1:0:yes"
rigOp "$rigTmp/m-read" magic-tester "" DistroAgentsTools --state-note-read --team-member magic-tester
rigAssert "--state-note-read prints the note"                        "$( cat "$rigTmp/m-read.rc" ):$( rigOwnerHits "$rigTmp/m-read" ):$( rigHolds "$rigTmp/m-read" 'rig state' )" "0:0:yes"
rigOp "$rigTmp/m-report" magic-tester "" DistroAgentsTesting --send-report --team-member magic-tester
rigAssert "--send-report reaches the due check"                      "$( cat "$rigTmp/m-report.rc" ):$( rigOwnerHits "$rigTmp/m-report" ):$( rigHolds "$rigTmp/m-report" 'NOT_DUE:last-test-email-sent=' )" "0:0:yes"
rigOp "$rigTmp/m-upsert" magic-tester "" DistroAgentsTools --intern-op-state-note-upsert magic-tester
rigAssert "--intern-op-state-note-upsert reaches its empty-content guard" "$( rigOwnerHits "$rigTmp/m-upsert" ):$( rigHolds "$rigTmp/m-upsert" 'empty content -- refusing to erase the stored state note' )" "0:yes"
rigOp "$rigTmp/m-amend" magic-tester "" DistroAgentsQuestions --amend-pending-reply --team-member magic-tester "$rigRecord" --verdict "corrected again" --reason "rig"
rigAssert "--amend-pending-reply amends the record"                  "$( cat "$rigTmp/m-amend.rc" ):$( rigOwnerHits "$rigTmp/m-amend" ):$( rigHolds "$rigTmp/m-amend" "AMENDED $rigRecord" )" "0:0:yes"
rigOp "$rigTmp/m-rec" magic-tester "" DistroAgentsQuestions --reconcile-answered-status --team-member magic-tester --apply
rigAssert "--reconcile-answered-status reaches its own scan"         "$( cat "$rigTmp/m-rec.rc" ):$( rigOwnerHits "$rigTmp/m-rec" ):$( rigHolds "$rigTmp/m-rec" 'STATUS-NONE' )" "0:0:yes"
rigOp "$rigTmp/m-trash" magic-tester "" DistroAgentsItems --trash-board-item --team-member magic-tester "$rigMove" --from-state:pending
rigAssert "--trash-board-item trashes the item into trash/"          "$( cat "$rigTmp/m-trash.rc" ):$( rigOwnerHits "$rigTmp/m-trash" ):$( [ -f "$rigData/trash/$rigMove" ] && printf trash || printf none )" "0:0:trash"

echo "-- 3. a spawned session acting as another member is still refused --"
rigOp "$rigTmp/s-repair" keeper-rig "" DistroAgentsTools --repair-team-data-checkout --team-member magic-coordinator
rigAssert "--repair-team-data-checkout: refused, and says it cannot act as the coordinator" "$( cat "$rigTmp/s-repair.rc" ):$( rigHolds "$rigTmp/s-repair" 'this session acts as keeper-rig, so it cannot act as magic-coordinator' )" "1:yes"
rigOp "$rigTmp/s-read" keeper-rig "" DistroAgentsTools --state-note-read --team-member magic-coordinator
rigAssert "--state-note-read: refused"                               "$( cat "$rigTmp/s-read.rc" ):$( rigHolds "$rigTmp/s-read" 'this session acts as keeper-rig, so it cannot act as magic-coordinator' )" "1:yes"
rigOp "$rigTmp/s-report" keeper-rig "" DistroAgentsTesting --send-report --team-member magic-coordinator
rigAssert "--send-report: refused"                                   "$( cat "$rigTmp/s-report.rc" ):$( rigHolds "$rigTmp/s-report" 'this session acts as keeper-rig, so it cannot act as magic-coordinator' )" "1:yes"
rigOp "$rigTmp/s-amend" keeper-rig "" DistroAgentsQuestions --amend-pending-reply --team-member magic-coordinator "$rigRecord" --verdict "x" --reason "y"
rigAssert "--amend-pending-reply: refused"                           "$( cat "$rigTmp/s-amend.rc" ):$( rigHolds "$rigTmp/s-amend" 'this session acts as keeper-rig, so it cannot act as magic-coordinator' )" "1:yes"
rigOp "$rigTmp/s-rec" keeper-rig "" DistroAgentsQuestions --reconcile-answered-status --team-member magic-coordinator --apply
rigAssert "--reconcile-answered-status: refused"                     "$( cat "$rigTmp/s-rec.rc" ):$( rigHolds "$rigTmp/s-rec" 'this session acts as keeper-rig, so it cannot act as magic-coordinator' )" "1:yes"
rigOp "$rigTmp/s-trash" keeper-rig "" DistroAgentsItems --trash-board-item --team-member magic-coordinator "$rigMove" --from-state:pending
rigAssert "--trash-board-item: refused"                              "$( cat "$rigTmp/s-trash.rc" ):$( rigHolds "$rigTmp/s-trash" 'this session acts as keeper-rig, so it cannot act as magic-coordinator' )" "1:yes"
rigOp "$rigTmp/s-upsert" keeper-rig "new state" DistroAgentsTools --intern-op-state-note-upsert magic-coordinator
rigAssert "--intern-op-state-note-upsert: refused"                   "$( cat "$rigTmp/s-upsert.rc" ):$( rigHolds "$rigTmp/s-upsert" 'this session acts as keeper-rig, so it cannot act as magic-coordinator' )" "1:yes"

echo "-- 4. the front table --"
## Found by a glob over the code tree and loaded as its own include, so a move of the file breaks nothing here.
rigTable=""
for rigFound in "$rigPkg"/sh-lib/*/AgentsContext.FrontTable.decl.include ; do rigTable="$rigFound" ; break ; done
[ -f "$rigTable" ] || rigRefuse "the front table is nowhere under $rigPkg/sh-lib"
. "$rigTable" || rigRefuse "the front table include did not load"
rigRowWho(){ ## name -- the audience of its row, or none
	local rowWho
	rowWho="$( LC_ALL=C awk -F'\t' -v opName="$1" '$2 == opName { print $3 ; exit ; }' <<< "$agentsFrontTable" )"
	printf '%s' "${rowWho:-none}"
}
rigAssert "the five names that have a row read member" \
	"$( rigRowWho --repair-team-data-checkout ):$( rigRowWho --send-report ):$( rigRowWho --state-note-read ):$( rigRowWho --amend-pending-reply ):$( rigRowWho --reconcile-answered-status )" \
	"member:member:member:member:member"
rigAssert "the other two have no row, so no row refuses them" \
	"$( rigRowWho --trash-board-item ):$( rigRowWho --intern-op-state-note-upsert )" "none:none"

echo "-- 5. control: a name that is still the coordinator's is refused through the same door --"
rigOp "$rigTmp/x-move" magic-tester "" DistroAgentsItems --move-to-pending --team-member magic-tester "$rigHold" --from-state:pending
rigAssert "a spawned member's --move-to-pending is refused"          "$( LC_ALL=C grep -c "move-to-pending is magic-coordinator's only" "$rigTmp/x-move" || : )" 1
rigAssert "and the move did not happen"                             "$( [ -f "$rigData/board/pending/$rigHold" ] && printf kept || printf moved )" kept

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MECHANICAL CALLER CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the seven operation includes and their front-table rows, never the assertion" >&2
	exit 1
fi
printf 'MECHANICAL_CALLER: OK (%d assertions, offline, temp store only)\n' "$rigPass"
