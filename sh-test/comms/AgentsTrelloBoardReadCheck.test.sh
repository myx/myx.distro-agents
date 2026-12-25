#!/usr/bin/env bash
## Behavioural check on the Trello board read, `--trello-board-read <board-id>`, beside the four operations the
## family already held. Held:
##   1. one seeded board is read by one call: BOARD names the board asked for, its lists come back in the
##      board's own order, and each list carries its own card and no other list's
##   2. a board id the family cannot resolve is turned away, and nothing is sent for it
##   3. a board Trello itself refuses is UNKNOWN, never an empty board: the call fails and prints no BOARD row
##   4. a board body that carries no `cards` array is UNKNOWN too, never an empty board
##   5. control in the same run: the family's own `--trello-read` still reads one notification, unaffected
##   6. the operation is registered where a reader finds it: the front table gives the name to the family's
##      file, a bare call lists it, and `--help-syntax --trello-board-read` prints its own syntax line
## Offline: a rig workspace and data root of its own, and a stub `curl` first on PATH that answers the two Trello
## endpoints from a seeded body and notes every call it was given, so a call that never left reads as one.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTrello="$rigPackage/sh-scripts/DistroAgentsTrello.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTrello" ] || rigRefuse "the Trello operations are not at the origin this workspace resolves: $rigTrello"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTrelloBoardReadCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigMember="rig-member"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/home" "$rigTmp/data/board" "$rigTmp/bin" "$rigTmp/skills/$rigMember"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.armed.md"
## The member's Trello settings are written by the store's own writer, --agents-config-option, never by a hand
## in this check: a change to that store's contract reddens this row instead of passing quietly.
rigSeed(){ ## key, value
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" \
		PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigTmp/data" \
		MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="rig-$rigMember-run" \
			bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --agents-config-option "$rigMember" --upsert-from-stdin "$1" <<< "$2" \
		) > "$rigTmp/seed.out" 2> "$rigTmp/seed.err" \
		|| rigRefuse "the rig's settings writer did not take $1"
}
rigSeed TRELLO_KEY rig-trello-key
rigSeed TRELLO_TOKEN rig-trello-token
## The seeded board: two lists, two cards on the first and one on the second, and a card name carrying a TAB.
printf '%s\n' '{"id":"boardRig1","name":"Rig Board","lists":[{"id":"listAlpha","name":"To do"},{"id":"listBeta","name":"Doing"}],"cards":[{"id":"cardAlpha","name":"Fix the pump","idList":"listAlpha"},{"id":"cardBeta","name":"Fix the valve","idList":"listBeta"},{"id":"cardTab","name":"Tab\there","idList":"listAlpha"}]}' > "$rigTmp/board.json"
## The shape an unread board has: no cards array at all, which is not the same as an empty one.
printf '%s\n' '{"id":"boardNocards","name":"No cards","lists":[{"id":"listOnly","name":"Only"}]}' > "$rigTmp/board-nocards.json"
## The stub Trello endpoint: the board and notification endpoints it answers, and a note of every call, so a row
## can tell the operation's own body running from a call that stopped before it.
{
	printf '%s\n' '#!/bin/sh'
	printf '%s\n' 'stubUrl=""'
	printf '%s\n' 'for stubArg in "$@" ; do case "$stubArg" in https://*) stubUrl="$stubArg" ;; esac ; done'
	printf 'printf "%%s\\n" "$stubUrl" >> %s\n' "'$rigTmp/curl.log'"
	printf '%s\n' 'case "$stubUrl" in'
	printf '*api.trello.com/1/boards/boardRig1\\?*)\n\tcat %s\n' "'$rigTmp/board.json'"
	printf '%s\n' '	;;'
	printf '*api.trello.com/1/boards/boardNocards\\?*)\n\tcat %s\n' "'$rigTmp/board-nocards.json'"
	printf '%s\n' '	;;'
	printf '*api.trello.com/1/boards/*)\n\tprintf "%%s\\n" "{\\"message\\":\\"The requested resource was not found\\"}"\n\texit 22'
	printf '%s\n' '	;;'
	printf '*api.trello.com/1/notifications/*)\n\tprintf "%%s\\n" "{\\"id\\":\\"notificationRig1\\",\\"type\\":\\"commentCard\\"}"'
	printf '%s\n' '	;;'
	printf '%s\n' '	*) printf "%s\n" "{\"id\":\"rig\"}" ;;'
	printf '%s\n' 'esac'
} > "$rigTmp/bin/curl"
chmod +x "$rigTmp/bin/curl"

## Every call runs in the rig's own workspace and identity, with nothing of this session's environment.
rigAs(){ ## output name, command...
	local asOut="$1" ; shift
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" \
		PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigTmp/data" \
		MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="rig-$rigMember-run" \
		bash "$@" ) > "$rigTmp/$asOut.out" 2> "$rigTmp/$asOut.err" < /dev/null
	printf '%s' "$?" > "$rigTmp/$asOut.rc"
}
rigRc(){ cat "$rigTmp/$1.rc" ; }
rigSaid(){ ## output name, text -- whether its stdout or stderr holds the text
	grep -q -F -- "$2" "$rigTmp/$1.out" "$rigTmp/$1.err" 2> /dev/null && printf yes || printf no
}
## A count is taken by awk, never grep -c: grep exits 1 at zero, and a caller that guards that
## status with `|| :` reads the same 0 for a count and for a file it could not open.
rigLines(){ ## file, pattern
	awk -v patText="$2" 'index( $0, patText ) > 0 { hitCount++ ; } END { print hitCount + 0 ; }' "$1" 2> /dev/null
}
rigCalls(){ ## a pattern -- how many calls the stub was given whose URL matches
	[ -f "$rigTmp/curl.log" ] || { printf '0' ; return 0 ; }
	rigLines "$rigTmp/curl.log" "$1"
}
## The rows of one output, the board's own grammar read back: TAB-separated, one row a line.
rigRows(){ ## output name, row kind -- each of that kind's fields, joined by `|`, one row per line
	awk -F'\t' -v kindName="$2" '$1 == kindName { rowText = $2 ; for ( colIndex = 3 ; colIndex <= NF ; colIndex++ ) rowText = rowText "|" $colIndex ; print rowText ; }' "$rigTmp/$1.out" 2> /dev/null
}

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

echo "-- 1. one seeded board is read by one call --"
: > "$rigTmp/curl.log"
rigAs board "$rigTrello" --trello-board-read --team-member "$rigMember" boardRig1
rigAssert "the call answers, rc 0"                                     "$( rigRc board )" 0
rigAssert "it names the board it was asked for"                        "$( rigRows board BOARD )" "boardRig1"
rigAssert "its lists come back in the board's own order"               "$( rigRows board LIST | LC_ALL=C tr '\n' ';' )" "listAlpha|To do;listBeta|Doing;"
rigAssert "each list carries its own cards, and no other list's"       "$( rigRows board CARD | LC_ALL=C tr '\n' ';' )" "listAlpha|cardAlpha|Fix the pump;listAlpha|cardTab|Tab\\there;listBeta|cardBeta|Fix the valve;"
rigAssert "one board was asked for, in one call"                       "$( rigCalls 'api.trello.com/1/boards/boardRig1' )" 1
rigAssert "the id asked for is the whole path segment, nothing more"   "$( sed -n 's|.*/boards/\([^?]*\)?.*|\1|p' "$rigTmp/curl.log" | LC_ALL=C tr '\n' ' ' )" "boardRig1 "

echo "-- 2. a board id the family cannot resolve is turned away --"
: > "$rigTmp/curl.log"
rigAs refused "$rigTrello" --trello-board-read --team-member "$rigMember" 'board/../members/me'
rigAssert "it fails"                                                   "$( [ "$( rigRc refused )" -ne 0 ] && printf failed || printf passed )" failed
rigAssert "it says the id goes into the path, refused and not repaired" "$( rigSaid refused 'refused, never repaired' )" yes
rigAssert "and nothing was sent for it"                                "$( rigCalls 'api.trello.com' )" 0

echo "-- 3. a board Trello refuses is UNKNOWN, never an empty board --"
: > "$rigTmp/curl.log"
rigAs unknown "$rigTrello" --trello-board-read --team-member "$rigMember" boardNoSuchOne
rigAssert "it fails"                                                   "$( [ "$( rigRc unknown )" -ne 0 ] && printf failed || printf passed )" failed
rigAssert "it says the board is UNKNOWN, not empty"                    "$( rigSaid unknown 'UNKNOWN, not empty' )" yes
rigAssert "and it prints no board row at all"                          "$( rigRows unknown BOARD )" ""
rigAssert "it did reach the endpoint, so the failure is Trello's own"  "$( rigCalls 'boards/boardNoSuchOne' )" 1

echo "-- 4. a board body with no card array is UNKNOWN too --"
: > "$rigTmp/curl.log"
rigAs nocards "$rigTrello" --trello-board-read --team-member "$rigMember" boardNocards
rigAssert "it fails"                                                   "$( [ "$( rigRc nocards )" -ne 0 ] && printf failed || printf passed )" failed
rigAssert "it names the array it did not read"                         "$( rigSaid nocards 'carried no `cards` array' )" yes
rigAssert "and it prints no board row at all"                          "$( rigRows nocards BOARD )" ""

echo "-- 5. control: the family's own notification read is unaffected --"
: > "$rigTmp/curl.log"
rigAs notification "$rigTrello" --trello-read --team-member "$rigMember" 5f0000000000000000000a01
rigAssert "it still answers, rc 0"                                     "$( rigRc notification )" 0
rigAssert "with the notification Trello wrote"                          "$( rigLines "$rigTmp/notification.out" 'notificationRig1' )" 1
rigAssert "and it asked its own endpoint, never the board one"          "$( rigCalls 'notifications/5f0000000000000000000a01' ):$( rigCalls '/1/boards/' )" "1:0"

echo "-- 6. the operation is registered where a reader finds it --"
rigAs bare "$rigTrello"
rigAssert "a bare call lists it with the family"                        "$( rigLines "$rigTmp/bare.err" 'syntax: DistroAgentsTrello.fn.sh --trello-board-read' )" 1
rigAs syntax "$rigTrello" --help-syntax --trello-board-read
rigAssert "its own syntax line is printed by --help-syntax"             "$( rigLines "$rigTmp/syntax.err" 'syntax: DistroAgentsTrello.fn.sh --trello-board-read [--team-member <team-member>] <board-id>' )" 1
rigTable="$( rigLines "$rigPackage/sh-lib/harness/AgentsContext.FrontTable.decl.include" 'DistroAgentsTrello	--trello-board-read	member' )"
rigAssert "the front table gives the name to the family's own file"     "$rigTable" 1

echo
printf 'TRELLO_BOARD_READ: %s passed, %s failed\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" -eq 0 ] || { echo "⛔ TRELLO BOARD READ CHECK FAILED" >&2 ; exit 1 ; }
