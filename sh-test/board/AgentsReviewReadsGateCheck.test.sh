#!/usr/bin/env bash
## Behavioural check on the handback's two reads: an accept is refused while either is unrecorded,
## names the read still owed, and takes the item once both stand. Cases: none, conventions only,
## both, code only; a control that a read dated before a past cycle start settles nothing, and its
## other direction, that one dated after that same start does; an accept on an item carrying no
## cycle start refused, naming that stamp; the accept the review prompt reaches as `pvBy=human-owner`,
## with neither read recorded, taken; and `--read` outside `--record-review-read` refused.
## Offline: a fake `curl` first on PATH, and a `date` that stamps reads with the moment a case sets.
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
rigTmp="$( rigTempDir AgentsReviewReadsGateCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; [ -n "${KEEP_RIG:-}" ] || rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin"
cp "$rigFixture" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "could not install the fake curl"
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
## A date that stamps the read lines with the moment a case sets, and hands every other call to the real
## one: the line's stamp comes from `date -u +%Y-%m-%dT%H:%MZ` in AgentsToolsItemDecisionsAppend.
rigRealTool date "$rigTmp/bin/date.real" || rigRefuse "no real date on PATH to hand the other calls to"
cat > "$rigTmp/bin/date" <<'RIGDATE'
#!/bin/sh
case "$*" in
	"-u +%Y-%m-%dT%H:%MZ")
		if [ -s "${0%/*}/../stamp" ] ; then cat "${0%/*}/../stamp" ; exit 0 ; fi
	;;
esac
exec "${0%/*}/date.real" "$@"
RIGDATE
chmod +x "$rigTmp/bin/date"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills"
rigOwnerBoardReady

## The member every call acts as, unless a case unsets it: the human-owner's own accept is given from no
## spawned session, and AgentsToolsItemDecisionsIsReviewer asks exactly that of a `human-owner` reviewer.
rigAgentEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One operation of the dispatcher, guarded to this rig's own trees, run as the member
## `magic-coordinator` the way a spawned session runs its own call; output into <result>, rc into <result>.rc.
rigOp(){ ## result file, operation and its words...
	local opResult="$1"
	shift
	: > "$rigTmp/calls" ; : > "$rigTmp/bodies"
	env -i ${rigAgentEnv[@]+"${rigAgentEnv[@]}"} MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_FN="$rigFn" RIG_SCENARIO="$rigTmp" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$opResult" 2>&1
	printf '%s' "$?" > "$opResult.rc"
}
## An item in review, its review cycle started at the epoch given.
rigReviewed(){ ## item file name, review-since-epoch
	printf -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-succeeded\nreview-by: magic-coordinator\nreview-since-epoch: %s\nreview-reason: handback\n---\n\n# rig dispatch\n' "$2" | rigOwnerBoardPut review "$1"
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

echo "-- 1. neither read recorded: refused, and the refusal names both --"
rigReviewed dispatch-rig-none.md 1700000000
rigOp "$rigTmp/a1" --accept-review --team-member magic-coordinator dispatch-rig-none.md --claim-checked "rig: the handback was read"
rigAssert "the accept is refused"                  "$( cat "$rigTmp/a1.rc" )" 1
rigAssert "and the item stays in review"           "$( rigWhere dispatch-rig-none.md )" review
rigAssert "the refusal names the conventions read" "$( grep -c 'owed the conventions read and the code read' "$rigTmp/a1" )" 1
rigAssert "and nothing was recorded"               "$( rigReads dispatch-rig-none.md conventions | wc -l | tr -d ' ' ):$( rigReads dispatch-rig-none.md code | wc -l | tr -d ' ' )" "0:0"

echo "-- 2. the conventions read alone: refused, and the refusal names the code read --"
rigReviewed dispatch-rig-conv.md 1700000000
rigOp "$rigTmp/r2" --record-review-read --team-member magic-coordinator dispatch-rig-conv.md --read conventions
rigAssert "the conventions read is recorded"        "$( cat "$rigTmp/r2.rc" ):$( rigReads dispatch-rig-conv.md conventions | grep -c 'review: conventions: magic-coordinator:' )" "0:1"
rigAssert "and the code read stays empty"           "$( rigReads dispatch-rig-conv.md code | wc -l | tr -d ' ' )" 0
rigOp "$rigTmp/a2" --accept-review --team-member magic-coordinator dispatch-rig-conv.md --claim-checked "rig: the handback was read"
rigAssert "the accept is refused"                   "$( cat "$rigTmp/a2.rc" )" 1
rigAssert "and the item stays in review"            "$( rigWhere dispatch-rig-conv.md )" review
rigAssert "the refusal names the code read alone"   "$( grep -c 'owed the code read' "$rigTmp/a2" )" 1
rigAssert "and does not name the conventions read"  "$( grep -c 'owed the conventions' "$rigTmp/a2" )" 0

echo "-- 3. both reads recorded: accepted, and both stand on the item --"
rigReviewed dispatch-rig-both.md 1700000000
rigOp "$rigTmp/r3a" --record-review-read --team-member magic-coordinator dispatch-rig-both.md --read conventions
rigOp "$rigTmp/r3b" --record-review-read --team-member magic-coordinator dispatch-rig-both.md --read code
rigAssert "both reads are recorded"                 "$( rigReads dispatch-rig-both.md conventions | wc -l | tr -d ' ' ):$( rigReads dispatch-rig-both.md code | wc -l | tr -d ' ' )" "1:1"
rigOp "$rigTmp/a3" --accept-review --team-member magic-coordinator dispatch-rig-both.md --claim-checked "rig: the handback was read"
rigAssert "the accept is taken"                     "$( cat "$rigTmp/a3.rc" )" 0
rigAssert "and the item is processed"               "$( rigWhere dispatch-rig-both.md )" processed
rigAssert "both reads stand on it afterwards"       "$( rigReads dispatch-rig-both.md conventions | wc -l | tr -d ' ' ):$( rigReads dispatch-rig-both.md code | wc -l | tr -d ' ' )" "1:1"

echo "-- 4. control: a read given before the cycle started settles nothing, and one given after it does --"
## The floor is 2023-11-14T22:15Z, past the day this runs, and the reads are stamped a minute before it.
rigReviewed dispatch-rig-stale.md 1700000100
printf '2023-11-14T22:14Z\n' > "$rigTmp/stamp"
rigOp "$rigTmp/r4" --record-review-read --team-member magic-coordinator dispatch-rig-stale.md --read code
rigOp "$rigTmp/r4b" --record-review-read --team-member magic-coordinator dispatch-rig-stale.md --read conventions
rigAssert "both reads carry the stamp the case set"  "$( rigReads dispatch-rig-stale.md conventions | grep -c '^- 2023-11-14T22:14Z ' ):$( rigReads dispatch-rig-stale.md code | grep -c '^- 2023-11-14T22:14Z ' )" "1:1"
rigOp "$rigTmp/a4" --accept-review --team-member magic-coordinator dispatch-rig-stale.md --claim-checked "rig: the handback was read"
rigAssert "an accept on reads dated before the cycle is refused" "$( cat "$rigTmp/a4.rc" )" 1
rigAssert "and the refusal names both reads"        "$( grep -c 'owed the conventions read and the code read' "$rigTmp/a4" )" 1
rigAssert "and the item stays in review"            "$( rigWhere dispatch-rig-stale.md )" review
rm -f "$rigTmp/stamp"
rigOp "$rigTmp/r4c" --record-review-read --team-member magic-coordinator dispatch-rig-stale.md --read code
rigOp "$rigTmp/r4d" --record-review-read --team-member magic-coordinator dispatch-rig-stale.md --read conventions
rigOp "$rigTmp/a4b" --accept-review --team-member magic-coordinator dispatch-rig-stale.md --claim-checked "rig: the handback was read"
rigAssert "control: the same floor takes reads dated after it" "$( cat "$rigTmp/a4b.rc" ):$( rigWhere dispatch-rig-stale.md )" "0:processed"

echo "-- 5. control: --read outside --record-review-read is refused --"
rigReviewed dispatch-rig-flag.md 1700000000
rigOp "$rigTmp/a5" --accept-review --team-member magic-coordinator dispatch-rig-flag.md --read code --claim-checked "rig: the handback was read"
rigAssert "--read on an accept is refused"          "$( cat "$rigTmp/a5.rc" )" 1
rigAssert "and the refusal says where --read belongs" "$( grep -c 'belongs to --record-review-read alone' "$rigTmp/a5" )" 1

echo "-- 6. the code read alone: refused, and the refusal names the conventions read --"
rigReviewed dispatch-rig-code.md 1700000000
rigOp "$rigTmp/r6" --record-review-read --team-member magic-coordinator dispatch-rig-code.md --read code
rigAssert "the code read is recorded"               "$( cat "$rigTmp/r6.rc" ):$( rigReads dispatch-rig-code.md code | wc -l | tr -d ' ' )" "0:1"
rigOp "$rigTmp/a6" --accept-review --team-member magic-coordinator dispatch-rig-code.md --claim-checked "rig: the handback was read"
rigAssert "the accept is refused"                   "$( cat "$rigTmp/a6.rc" )" 1
rigAssert "the refusal names the conventions read alone" "$( grep -c 'owed the conventions read' "$rigTmp/a6" )" 1
rigAssert "and does not name the code read"         "$( grep -c 'owed the code' "$rigTmp/a6" )" 0

echo "-- 7. no review-since-epoch on the item: refused, and the refusal names that stamp --"
printf -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-succeeded\nreview-by: magic-coordinator\nreview-reason: handback\n---\n\n# rig dispatch with no cycle start\n\n## Decisions\n<!-- decisions-of: dispatch-rig-nofloor -->\n' | rigOwnerBoardPut review dispatch-rig-nofloor.md
rigOp "$rigTmp/r7a" --record-review-read --team-member magic-coordinator dispatch-rig-nofloor.md --read conventions
rigOp "$rigTmp/r7b" --record-review-read --team-member magic-coordinator dispatch-rig-nofloor.md --read code
rigAssert "both reads are on the item"              "$( rigReads dispatch-rig-nofloor.md conventions | wc -l | tr -d ' ' ):$( rigReads dispatch-rig-nofloor.md code | wc -l | tr -d ' ' )" "1:1"
rigOp "$rigTmp/a7" --accept-review --team-member magic-coordinator dispatch-rig-nofloor.md --claim-checked "rig: the handback was read"
rigAssert "an accept without a cycle start is refused" "$( cat "$rigTmp/a7.rc" )" 1
rigAssert "and the item stays in review"            "$( rigWhere dispatch-rig-nofloor.md )" review
rigAssert "the refusal names the missing stamp"     "$( grep -c 'carries no review-since-epoch' "$rigTmp/a7" )" 1
rigAssert "and owes no read: both were given"       "$( grep -c 'still owed' "$rigTmp/a7" )" 0

echo "-- 8. the accept the review prompt reaches as pvBy=human-owner: taken with neither read --"
printf -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-succeeded\nreview-by: human-owner\nreview-since-epoch: 1700000000\nreview-reason: handback\n---\n\n# rig dispatch the prompt answers\n' | rigOwnerBoardPut review dispatch-rig-owner.md
rigAgentEnv=()
rigOp "$rigTmp/a8" --accept-review --team-member human-owner dispatch-rig-owner.md --claim-checked "rig: the accept the review prompt gives, reaching the gate as ReviewFlow 964 sets pvBy"
rigAgentEnv=( MDAT_SPAWN_AGENT=magic-coordinator )
rigAssert "the human-owner's own accept is taken"     "$( cat "$rigTmp/a8.rc" ):$( rigWhere dispatch-rig-owner.md )" "0:processed"
rigAssert "with neither read recorded"              "$( rigReads dispatch-rig-owner.md conventions | wc -l | tr -d ' ' ):$( rigReads dispatch-rig-owner.md code | wc -l | tr -d ' ' )" "0:0"

echo "-- 9. a late read on an item already discharged is refused, naming the state --"
rigOp "$rigTmp/r9" --record-review-read --team-member magic-coordinator dispatch-rig-both.md --read code
rigAssert "a read on a processed item is refused"   "$( cat "$rigTmp/r9.rc" )" 1
rigAssert "and the refusal names processed"        "$( grep -c 'is in processed' "$rigTmp/r9" )" 1
rigAssert "and says which state it applies to"      "$( grep -c 'applies to an item in: review' "$rigTmp/r9" )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ REVIEW READS GATE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'REVIEW_READS_GATE: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
