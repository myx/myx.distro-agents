#!/usr/bin/env bash
## Behavioural check on the party test's `participants:` read
## (AgentsToolsItemDecisionsIsParty, AgentsTools.ItemDecisions.decl.include): a member an item names in
## `participants:` records its review read on it, and the item's Decisions carry that line;
## a member named nowhere on it is refused in the unchanged words and records nothing; and
## the reviewer's accept still needs both reads, the participant's counting as one. Offline:
## a fake `curl` and a fake `ps` first on PATH, a workspace and data root in a rig temp folder.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh"
rigFixture="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
[ -f "$rigFixture" ] || rigRefuse "the fake curl fixture is missing: $rigFixture"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set, so the rig has no workspace temp folder}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsItemPartyParticipantsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; [ -n "${KEEP_RIG:-}" ] || rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin"
cp "$rigFixture" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "could not install the fake curl"
## No live run holds a rig item: the process probe answers from an empty list, never the machine's own.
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
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills"
rigOwnerBoardReady

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One operation of the dispatcher, guarded to this rig's own trees, run as the member <member> the
## way a spawned session runs its own call; output into <result>, rc into <result>.rc.
rigOp(){ ## member, result file, operation and its words...
	local opMember="$1" opResult="$2"
	shift 2
	: > "$rigTmp/calls" ; : > "$rigTmp/bodies"
	env -i MDAT_SPAWN_AGENT="$opMember" MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_FN="$rigFn" RIG_SCENARIO="$rigTmp" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$opResult" 2>&1
	printf '%s' "$?" > "$opResult.rc"
}
## An item in review, its review cycle started at the epoch given, its `participants:` the members given.
rigReviewed(){ ## item file name, review-since-epoch, participants
	printf -- '---\ntype: dispatch\nowner: keeper-myx\nparticipants: %s\nreview-by: magic-coordinator\nreview-since-epoch: %s\nreview-reason: handback\n---\n\n# rig dispatch\n' "$3" "$2" | rigOwnerBoardPut review "$1"
}
rigWhere(){ ## item file name -- the board state holding it, or not-found
	local whereDir
	for whereDir in "$rigData"/board/*/ ; do
		[ -f "$whereDir$1" ] && { basename "$whereDir" ; return 0 ; }
	done
	printf 'not-found'
}
rigReads(){ ## item file name, read word -- that read's own review line, one a line
	LC_ALL=C awk -v wantText="review: $2: " '/^## Decisions[ \t]*$/ { onFlag = 1 ; next ; } onFlag && /^##? / { onFlag = 0 ; } onFlag && /^- [0-9TZ:-]+ [^ ]+ review: / && index( $0, wantText ) > 0 { print ; }' "$rigData/board/$( rigWhere "$1" )/$1" 2> /dev/null
}

echo "-- 1. a member named in participants: records its read, and the Decisions carry it --"
rigReviewed dispatch-rig-party.md 1700000000 "magic-devops, magic-architect"
rigOp magic-architect "$rigTmp/r1" --record-review-read --team-member magic-architect dispatch-rig-party.md --read code
rigAssert "the participant's read is taken"          "$( cat "$rigTmp/r1.rc" )" 0
rigAssert "and names the participant on the item"    "$( rigReads dispatch-rig-party.md code | grep -c 'review: code: magic-architect:' )" 1
rigAssert "and the item stays in review"             "$( rigWhere dispatch-rig-party.md )" review

echo "-- 2. control: a member named nowhere on the item is refused, in the same words --"
rigReviewed dispatch-rig-outside.md 1700000000 "magic-devops, magic-architect"
rigOp magic-librarian "$rigTmp/r2" --record-review-read --team-member magic-librarian dispatch-rig-outside.md --read code
rigAssert "the read is refused"                      "$( cat "$rigTmp/r2.rc" )" 1
rigAssert "in the unchanged words"                   "$( grep -c 'magic-librarian is neither the reviewer of dispatch-rig-outside nor a party to it, so it records no read on it' "$rigTmp/r2" )" 1
rigAssert "and nothing is recorded"                  "$( rigReads dispatch-rig-outside.md code | wc -l | tr -d ' ' )" 0

echo "-- 3. the accept still needs both reads, the participant's counting as one --"
rigReviewed dispatch-rig-gate.md 1700000000 "magic-architect"
rigOp magic-architect "$rigTmp/r3a" --record-review-read --team-member magic-architect dispatch-rig-gate.md --read code
rigAssert "the participant's code read is recorded"  "$( cat "$rigTmp/r3a.rc" ):$( rigReads dispatch-rig-gate.md code | wc -l | tr -d ' ' )" "0:1"
rigOp magic-coordinator "$rigTmp/a3" --accept-review --team-member magic-coordinator dispatch-rig-gate.md --claim-checked "rig: the handback was read"
rigAssert "the accept is refused"                    "$( cat "$rigTmp/a3.rc" )" 1
rigAssert "and the item stays in review"             "$( rigWhere dispatch-rig-gate.md )" review
rigAssert "the refusal names the conventions read"   "$( grep -c 'owed the conventions read' "$rigTmp/a3" )" 1
rigAssert "and does not name the code read"          "$( grep -c 'owed the code' "$rigTmp/a3" )" 0
rigOp magic-coordinator "$rigTmp/r3b" --record-review-read --team-member magic-coordinator dispatch-rig-gate.md --read conventions
rigOp magic-coordinator "$rigTmp/a3b" --accept-review --team-member magic-coordinator dispatch-rig-gate.md --claim-checked "rig: the handback was read"
rigAssert "with both reads the accept is taken"      "$( cat "$rigTmp/a3b.rc" )" 0
rigAssert "and the item is processed"                "$( rigWhere dispatch-rig-gate.md )" processed

echo "-- 4. a participant named beside a parenthetical is a party too --"
rigReviewed dispatch-rig-annotated.md 1700000000 "keeper-myx (lead, sole editor), magic-architect (mandatory language-craft consult)"
rigOp magic-architect "$rigTmp/r4" --record-review-read --team-member magic-architect dispatch-rig-annotated.md --read code
rigAssert "the annotated participant's read is taken"      "$( cat "$rigTmp/r4.rc" )" 0
rigAssert "and names the participant on the item"          "$( rigReads dispatch-rig-annotated.md code | grep -c 'review: code: magic-architect:' )" 1
rigOp magic-librarian "$rigTmp/r4b" --record-review-read --team-member magic-librarian dispatch-rig-annotated.md --read code
rigAssert "a member named nowhere on the annotated line is still refused" "$( cat "$rigTmp/r4b.rc" )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ITEM PARTY PARTICIPANTS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ITEM_PARTY_PARTICIPANTS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
