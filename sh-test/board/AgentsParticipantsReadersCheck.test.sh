#!/usr/bin/env bash
## Census check: every reader of a `participants:` value answers from the ONE parse
## (sh-lib/board/AgentsTools.Participants.decl.include, AgentsParticipantsParse.awk), so a parenthetical
## or a space-separated list never reaches a member test. The readers are listed here by file and function;
## the check is red while any reader splits the value itself. A new reader is added to the list.
## Held: each listed reader calls the parse and holds no split of its own; the instrument answers both ways.
## Offline: rig files only; nothing is started.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -d "$rigPackage/sh-lib" ] || rigRefuse "no package at the origin: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsParticipantsReadersCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/probe"

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## One reader's verdict, `<calls>:<splits>`: how many lines of its function (of the whole file where the
## function is empty) call the parse in the pattern given, and how many hold the split of its own it had.
## The pattern and the text travel by the environment, so awk reads no backslash of them.
rigReader(){ ## file, function (may be empty), call pattern (ERE), old split text (may be empty)
	[ -f "$1" ] || { printf 'no-file' ; return 0 ; }
	RIG_FUNCTION="$2" RIG_CALL="$3" RIG_OLD="$4" awk '
		BEGIN { funcName = ENVIRON["RIG_FUNCTION"] ; callPattern = ENVIRON["RIG_CALL"] ; oldText = ENVIRON["RIG_OLD"] ; inBody = ( funcName == "" ) ; funcSeen = ( funcName == "" ) ; }
		funcName != "" && index( $0, funcName "(){" ) == 1 { inBody = 1 ; funcSeen = 1 ; next ; }
		funcName != "" && inBody && $0 == "}" { inBody = 0 ; next ; }
		!inBody { next ; }
		{ if ( $0 ~ callPattern ) callCount++ ; if ( oldText != "" && index( $0, oldText ) > 0 ) splitCount++ ; }
		END { if ( !funcSeen ) { printf "no-function" ; exit ; } printf "%d:%d", callCount, splitCount ; }
	' "$1"
}

echo "-- 1. each reader answers from the parse --"
rigReaderCount=0
while IFS='~' read -r rigLabel rigFile rigFunction rigCall rigOld ; do
	[ -n "$rigLabel" ] || continue
	rigReaderCount=$(( rigReaderCount + 1 ))
	rigVerdict="$( rigReader "$rigPackage/sh-lib/$rigFile" "$rigFunction" "$rigCall" "$rigOld" )"
	case "$rigVerdict" in
		no-file|no-function) rigGot="$rigVerdict" ;;
		0:*|*:[1-9]*) rigGot="calls:splits $rigVerdict" ;;
		*) rigGot="parse" ;;
	esac
	rigAssert "$rigLabel answers from the parse ($rigFile, ${rigFunction:-whole file})" "$rigGot" "parse"
done <<'RIG_READERS'
the party test~board/AgentsTools.ItemDecisions.decl.include~AgentsToolsItemDecisionsIsParty~AgentsToolsParticipantsHas ~AgentsToolsItemDecisionsMemberListHas
the owner and parent test~board/AgentsTools.ItemDecisions.decl.include~AgentsToolsItemDecisionsIsOwnerOrParent~AgentsToolsParticipantsHas ~AgentsToolsItemDecisionsMemberListHas
the routine executor test~board/AgentsTools.ItemDecisions.decl.include~AgentsToolsItemDecisionsRoutineIsExecutor~AgentsToolsParticipantsHas ~AgentsToolsItemDecisionsMemberListHas
the decision owner tests~board/AgentsTools.InternOpDecisions.exec.include~~AgentsToolsParticipantsHas ~AgentsToolsItemDecisionsMemberListHas
the active epics a member may read~board/AgentsTools.EpicDecisions.decl.include~AgentsToolsEpicDecisions~participantsHas~listHas(
the open permission asks~grants/AgentsTools.PermissionParticipants.decl.include~AgentsToolsPermissionOpenAsks~AgentsToolsParticipantsHas ~*" $oaMember "*)
the participants of a session or task~grants/AgentsTools.PermissionParticipants.decl.include~AgentsToolsPermissionParticipants~AgentsToolsParticipantsInto partNames ~IFS=', ' read -r -a partNames
the item runs scan~grants/AgentsTools.PermissionHolds.decl.include~AgentsToolsPermissionItemRunsScan~AgentsToolsParticipantsHas ~runsTakes//,/
the permission set apply~grants/AgentsTools.PermissionSetApply.decl.include~AgentsToolsPermissionSetApply~AgentsToolsParticipantsInto applySetParts ~
the permission set record fill~grants/AgentsTools.PermissionSetPost.decl.include~AgentsToolsPermissionSetRecordFill~AgentsToolsParticipantsInto fillParts ~
the permission set told line~grants/AgentsTools.PermissionSetPost.decl.include~AgentsToolsPermissionSetTold~AgentsToolsParticipantsInto toldParts ~
the escalation confirmation of a set~questions/AgentsTools.Escalation.decl.include~AgentsToolsEscalationConfirm~AgentsToolsParticipantsInto cfParts ~| sed 's/  */, /g'
the permission add to an open set~questions/AgentsTools.InternOpEscalationPermissionAdd.exec.include~~AgentsToolsParticipantsInto addSetParts ~
the wait source of a permission set~wait/AgentsTools.MemberWaitSources.exec.include~~AgentsToolsParticipantsHas ~case " $( sed -n '/^participants: /
the executor seat members~session/AgentsTools.ExecutorSeat.decl.include~AgentsToolsExecutorSeatMembers~AgentsToolsParticipantsInto seatLine ~
the uninvited participants of a session~session/AgentsTools.SessionSeats.decl.include~AgentsToolsSessionParticipantsUninvited~AgentsToolsParticipantsInto uninvitedLine ~
the live holders of an item~board/AgentsTools.BoardItemHandler.decl.include~AgentsToolsBoardItemHandlerolders~AgentsToolsParticipantsInto holdMembers ~split(memberList, partList, ",")
the grant read tracking an item~grants/AgentsTools.InternOpPermissionGrantRead.exec.include~~AgentsToolsParticipantsHas ~readTracksTakes//,/
RIG_READERS
rigAssert "the census read its readers at all" "$( [ "$rigReaderCount" -gt 0 ] && echo read || echo none )" "read"

echo "-- 2. the instrument answers both ways --"
printf '%s\n' 'RigSplitter(){' '	local rigList' "	rigList=\"\$( printf '%s' \"\$1\" | LC_ALL=C tr ',' ' ' )\"" '}' > "$rigTmp/probe/split.include"
printf '%s\n' 'RigParsed(){' '	local rigList' '	AgentsToolsParticipantsHas "$1" "$2"' '}' > "$rigTmp/probe/parsed.include"
rigAssert "a reader that splits the value itself is refused" \
	"$( rigReader "$rigTmp/probe/split.include" RigSplitter 'AgentsToolsParticipantsHas ' "tr ',' ' '" )" "0:1"
rigAssert "a reader that reads through the parse is accepted" \
	"$( rigReader "$rigTmp/probe/parsed.include" RigParsed 'AgentsToolsParticipantsHas ' "tr ',' ' '" )" "1:0"
rigAssert "a reader that is not there is refused, never passed" \
	"$( rigReader "$rigTmp/probe/parsed.include" RigNoSuch 'AgentsToolsParticipantsHas ' "tr ',' ' '" )" "no-function"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PARTICIPANTS READERS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PARTICIPANTS_READERS: OK (%d assertions, %d readers, offline)\n' "$rigPassCount" "$rigReaderCount"
