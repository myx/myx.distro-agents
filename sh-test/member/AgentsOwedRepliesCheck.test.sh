#!/usr/bin/env bash
## Behavioural check on the replies a member owes (sh-lib/member/AgentsTools.OwedReplies.include). Held:
##   1. a person's message with a reply address, handed over by a Wait, is noted once, by that address; a second note of the same text adds nothing.
##   2. the tooling's own lines are never owed: a line with [tracking:], [author-run:] or [sender:] is skipped.
##      a member's post (":emoji: member @handle →" header, sent under the shared account) is never owed either.
##   3. the block lists what is older than the bound, oldest first, and nothing younger; bound 0 lists all.
##   4. a send into the thread clears it; a send into another thread of the channel does not.
##   5. a post at the top of a DM answers no message and clears none; a send into the thread of a DM message clears that one.
##   6. only a message that needs an answer is owed: a post of the team bot's account and one of the member's own account are not
##      noted, nor a commit notice (`COMMIT:` in a code mark) nor a review verdict (first word accept, return or reject); one message
##      arriving under two conversation ids is noted once. Control: the human-owner's account is noted even where a cache names it.
##   7. a noting pass drops the stored rows it would skip (the team bot's account, the member's own account or name), keeps every other row in
##      its order, never drops the human-owner's account, and rewrites the store only when it dropped a row.
##   9. the conversations are always named: a print naming none is refused, rc 1, and prints no block; one naming a conversation lists
##      only the rows owed there.
##   8. the block is short and answerable: the human-owner's rows first, then the others, newest first in each group, at most
##      MDAT_OWED_REPLY_LINES rows (12 by default), and one closing line with the count of the rows left out, only where some were.
## Offline: a temp workspace, no Slack.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.include" ] || rigRefuse "the owed-replies include is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOwedRepliesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$rigTmp/.local/agents" || exit 1
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
export MMDAPP="$rigTmp"
. "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.include" || exit 1
rigFile="$rigTmp/.local/agents/schedule/owed/keeper-rig"
rigArrivals='# in C0RIG0001
1794216240.000100 | UPERSON1 | [reply-to: slack:C0RIG0001:1794216240.000100] @keeper-rig where does the variable go?
1794216300.000100 | U0BOT0001 | [reply-to: slack:C0RIG0001:1794216300.000100] [tracking: start] Session started by the schedule
1794216360.000100 | UPERSON2 | [reply-to: slack:D0RIG0002:1794216360.000100] [author-run: abc] a tooling post with an author run
1794216420.000100 | UPERSON3 | [reply-to: slack:D0RIG0002:1794216420.000100] can you look at the deploy?
1794216480.000100 | UPERSON1 | [reply-to: slack:C0RIG0001:1794216480.000100] [thread-reply of 1794216240.000100] :mouse: keeper-rig @dispatchr → :mouse: keeper-rig <@UPERSON1>.  a member post sent under the shared account
1794216490.000100 | UPERSON1 | [reply-to: slack:C0RIG0001:1794216490.000100] :dna: keeper-rig @lexr (epic-build) → :mouse: keeper-rig <@UPERSON1>.  a member post with a routine tag
1794216495.000100 | UPERSON1 | [reply-to: slack:D0RIG0002:1794216495.000100] :dna: *_keeper-rig_* @lexr (epic-build) → :mouse: *_keeper-rig_* <@UPERSON1>. a direct-message member post in bold italic'
printf '%s\n' "$rigArrivals" | AgentsToolsOwedRepliesNote keeper-rig 1794216500
rigAssert "two persons' messages noted, the tooling's two lines and the members' two posts skipped" "$( LC_ALL=C wc -l < "$rigFile" | LC_ALL=C tr -d ' ' )" "2"
rigAssert "the note carries the address, the user and the text" "$( LC_ALL=C grep -c $'^1794216500\tslack:C0RIG0001:1794216240.000100\tUPERSON1\t@keeper-rig where does the variable go?$' "$rigFile" )" "1"
printf '%s\n' "$rigArrivals" | AgentsToolsOwedRepliesNote keeper-rig 1794216600
rigAssert "the same arrivals noted again add nothing" "$( LC_ALL=C wc -l < "$rigFile" | LC_ALL=C tr -d ' ' )" "2"
rigAssert "nothing is due 10 minutes on" "$( AgentsToolsOwedRepliesPrint keeper-rig 1794217100 "*" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" "0"
rigOut="$( AgentsToolsOwedRepliesPrint keeper-rig 1794218400 "*" )"
rigAssert "31 minutes on both are due, the block heads them" "$( printf '%s\n' "$rigOut" | head -1 | cut -c1-16 )" "OWED REPLIES: 2,"
## Newest first: the block exists to get an answer given, and the newest row is the one most likely to be answered now.
rigAssert "newest first, with its age and address" "$( printf '%s\n' "$rigOut" | sed -n 2p | cut -c1-49 )" "- 31m slack:D0RIG0002:1794216420.000100 UPERSON3:"
rigAssert "bound 0 lists at once" "$( MDAT_OWED_REPLY_SECONDS=0 AgentsToolsOwedRepliesPrint keeper-rig 1794216501 "*" | head -1 | cut -c1-14 )" "OWED REPLIES: "
AgentsToolsOwedRepliesClear keeper-rig slack C0RIG0001 1794216999.000000
rigAssert "a send into another thread of the channel clears nothing" "$( LC_ALL=C wc -l < "$rigFile" | LC_ALL=C tr -d ' ' )" "2"
AgentsToolsOwedRepliesClear keeper-rig slack C0RIG0001 1794216240.000100
rigAssert "a send into the message's thread clears it" "$( LC_ALL=C grep -c 'C0RIG0001' "$rigFile" )" "0"
AgentsToolsOwedRepliesClear keeper-rig slack D0RIG0002 ""
rigAssert "a post at the top of a DM clears no owed reply" "$( LC_ALL=C wc -l < "$rigFile" | LC_ALL=C tr -d ' ' )" "1"
AgentsToolsOwedRepliesClear keeper-rig slack D0RIG0002 1794216420.000100
rigAssert "a send into the thread of a DM message clears that one" "$( LC_ALL=C wc -l < "$rigFile" | LC_ALL=C tr -d ' ' )" "0"
echo "-- 6. only a message that needs an answer is owed --"
mkdir -p "$rigTmp/.local/cache/comms/slack" "$rigTmp/.local/agents/cache" || exit 1
printf '1794216000 U0BOT0001\n' > "$rigTmp/.local/cache/comms/slack/.user-id-magic-team.txt"
printf 'generation 1\nkeeper-two=U0SELF001=keeper-two=-=-=-\nhuman-owner=UOWNER001=owner=-=-=-\n' > "$rigTmp/.local/agents/cache/slack-identities.cache"
rigFileTwo="$rigTmp/.local/agents/schedule/owed/keeper-two"
rigNeeds='1794217000.000100 | U0BOT0001 | [reply-to: slack:C0RIG0001:1794217000.000100] :thread: Session 1794217000 started by keeper-two
1794217010.000100 | U0SELF001 | [reply-to: slack:C0RIG0001:1794217010.000100] a note the member wrote under its own account
1794217020.000100 | UPERSON1 | [reply-to: slack:C0RIG0001:1794217020.000100] `COMMIT: abc1234 the wait floor follows the routine`
1794217030.000100 | UPERSON1 | [reply-to: slack:C0RIG0001:1794217030.000100] Reject, the check does not fail first
1794217040.000100 | UPERSON2 | [reply-to: slack:C0RIG0001:1794217040.000100] @keeper-two please check the floor of the wait
1794217040.000100 | UPERSON2 | [reply-to: slack:C0RIG0009:1794217040.000100] @keeper-two please check the floor of the wait
1794217050.000100 | UOWNER001 | [reply-to: slack:D0RIG0002:1794217050.000100] what does the coordinator owe me?'
printf '%s\n' "$rigNeeds" | AgentsToolsOwedRepliesNote keeper-two 1794217100
rigAssert "a post of the team bot's account is not noted"   "$( LC_ALL=C grep -c '1794217000' "$rigFileTwo" 2> /dev/null )" "0"
rigAssert "a post of the member's own account is not noted" "$( LC_ALL=C grep -c '1794217010' "$rigFileTwo" 2> /dev/null )" "0"
rigAssert "a commit notice is not noted"                     "$( LC_ALL=C grep -c '1794217020' "$rigFileTwo" 2> /dev/null )" "0"
rigAssert "a line whose first word is Reject is not noted"   "$( LC_ALL=C grep -c '1794217030' "$rigFileTwo" 2> /dev/null )" "0"
rigAssert "one message under two conversation ids is noted once" "$( LC_ALL=C grep -c '1794217040' "$rigFileTwo" 2> /dev/null )" "1"
rigAssert "control: the human-owner's message is noted"     "$( LC_ALL=C grep -c '1794217050' "$rigFileTwo" 2> /dev/null )" "1"
echo "-- 7. a noting pass drops the stored rows it would skip --"
printf 'generation 1\nkeeper-two=U0SELF001=keeper-two=-=-=-\nkeeper-four=UOWNER001=keeper-four=-=-=-\nhuman-owner=UOWNER001=owner=-=-=-\n' > "$rigTmp/.local/agents/cache/slack-identities.cache"
printf '1794218000\tslack:C0RIG0001:1794218000.000100\tU0BOT0001\ta row the team bot posted\n' > "$rigFileTwo"
rigInode="$( ls -i "$rigFileTwo" | LC_ALL=C awk '{ print $1 ; }' )"
printf '' | AgentsToolsOwedRepliesNote keeper-two 1794218100
rigAssert "a stored row of the team bot's account is dropped" "$( LC_ALL=C wc -c < "$rigFileTwo" | LC_ALL=C tr -d ' ' )" "0"
rigAssert "control: a pass that dropped a row rewrote the store" "$( [ "$( ls -i "$rigFileTwo" | LC_ALL=C awk '{ print $1 ; }' )" != "$rigInode" ] && echo changed )" "changed"
rigAssert "a rewrite leaves no temp file beside the store" "$( find "${rigFileTwo%/*}" -mindepth 1 -maxdepth 1 -name 'keeper-two.*' | LC_ALL=C grep -c . )" "0"
printf '1794218010\tslack:C0RIG0001:1794218010.000100\tkeeper-two\ta row noted under the member name\n' > "$rigFileTwo"
printf '' | AgentsToolsOwedRepliesNote keeper-two 1794218100
rigAssert "a stored row whose user is the member's own name is dropped" "$( LC_ALL=C wc -c < "$rigFileTwo" | LC_ALL=C tr -d ' ' )" "0"
printf '%s\t%s\t%s\t%s\n' 1794218020 slack:C0RIG0001:1794218020.000100 UPERSON1 "@keeper-two person one" 1794218030 slack:C0RIG0001:1794218030.000100 U0BOT0001 "bot" 1794218040 slack:C0RIG0001:1794218040.000100 UOWNER001 "@keeper-two owner" 1794218050 slack:C0RIG0001:1794218050.000100 keeper-two "own name" 1794218060 slack:C0RIG0001:1794218060.000100 U0SELF001 "own account" 1794218070 slack:C0RIG0001:1794218070.000100 UPERSON2 "@keeper-two person two" > "$rigFileTwo"
rigAssert "control: the six seeded rows are in the store before the pass" "$( cut -f 3 "$rigFileTwo" | LC_ALL=C tr '\n' ' ' )" "UPERSON1 U0BOT0001 UOWNER001 keeper-two U0SELF001 UPERSON2 "
printf '' | AgentsToolsOwedRepliesNote keeper-two 1794218100
rigAssert "the pass drops the bot's, the member's own name and the member's own account, and keeps the persons' and the human-owner's, in their order" "$( cut -f 3 "$rigFileTwo" | LC_ALL=C tr '\n' ' ' )" "UPERSON1 UOWNER001 UPERSON2 "
rigFileFour="$rigTmp/.local/agents/schedule/owed/keeper-four"
printf '1794218080\tslack:C0RIG0001:1794218080.000100\tUOWNER001\t@keeper-four owner row under a cache that names the owner as the member\n1794218090\tslack:C0RIG0001:1794218090.000100\tU0BOT0001\tbot\n' > "$rigFileFour"
printf '' | AgentsToolsOwedRepliesNote keeper-four 1794218100
rigAssert "control: the human-owner's row stays whatever a cache names it, the bot's row goes" "$( cut -f 3 "$rigFileFour" | LC_ALL=C tr '\n' ' ' )" "UOWNER001 "
printf '1794218020\tslack:C0RIG0001:1794218020.000100\tUPERSON1\t@keeper-two person one\n' > "$rigFileTwo"
rigInode="$( ls -i "$rigFileTwo" | LC_ALL=C awk '{ print $1 ; }' )"
printf '%s\n' "$rigNeeds" | AgentsToolsOwedRepliesNote keeper-two 1794218200
rigAssert "a store with no such row is not rewritten, though a pass noted into it" "$( [ "$( ls -i "$rigFileTwo" | LC_ALL=C awk '{ print $1 ; }' )" = "$rigInode" ] && echo same )" "same"
rigAssert "a store with no such row keeps its row and gains the noted ones" "$( cut -f 3 "$rigFileTwo" | LC_ALL=C tr '\n' ' ' )" "UPERSON1 UPERSON2 UOWNER001 "
rigInode="$( ls -i "$rigFileTwo" | LC_ALL=C awk '{ print $1 ; }' )"
printf '' | AgentsToolsOwedRepliesNote keeper-two 1794218300
rigAssert "a pass that notes nothing leaves a store with no such row untouched" "$( [ "$( ls -i "$rigFileTwo" | LC_ALL=C awk '{ print $1 ; }' )" = "$rigInode" ] && echo same )" "same"
echo "-- 8. the block is short and answerable --"
rigFileFive="$rigTmp/.local/agents/schedule/owed/keeper-five"
rigSeed(){ ## row count, user of every row, epoch of the first row
	LC_ALL=C awk -v count="$1" -v user="$2" -v base="$3" 'BEGIN { for ( at = 0 ; at < count ; at++ ) { printf "%d\tslack:C0RIG0001:%d.000100\t%s\t@keeper-five text\n", base + at, base + at, user ; } ; }' > "$rigFileFive"
}
rigRows(){ AgentsToolsOwedRepliesPrint keeper-five 1794400000 "*" | LC_ALL=C grep -c '^- ' ; }
rigClosing(){ AgentsToolsOwedRepliesPrint keeper-five 1794400000 "*" | LC_ALL=C grep '^(' ; }
rigSeed 200 UPERSON1 1794300000
rigAssert "200 owed rows: 12 row lines" "$( rigRows )" "12"
rigAssert "200 owed rows: one closing line carrying the 188 left out" "$( rigClosing )" "(188 more owed replies not shown)"
rigAssert "200 owed rows: the heading still counts them all" "$( AgentsToolsOwedRepliesPrint keeper-five 1794400000 "*" | head -1 | cut -c1-17 )" "OWED REPLIES: 200"
rigAssert "200 owed rows: the newest row is the first line of rows" "$( AgentsToolsOwedRepliesPrint keeper-five 1794400000 "*" | sed -n 2p | cut -d' ' -f3 )" "slack:C0RIG0001:1794300199.000100"
rigAssert "a setting that is not above zero gives 12 rows" "$( MDAT_OWED_REPLY_LINES=0 rigRows ):$( MDAT_OWED_REPLY_LINES=many rigRows )" "12:12"
rigSeed 5 UPERSON1 1794300000
rigAssert "5 owed rows: all 5 are printed" "$( rigRows )" "5"
rigAssert "5 owed rows: no closing line" "$( rigClosing | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" "0"
rigAssert "MDAT_OWED_REPLY_LINES=3 with 5 rows: 3 row lines" "$( MDAT_OWED_REPLY_LINES=3 rigRows )" "3"
rigAssert "MDAT_OWED_REPLY_LINES=3 with 5 rows: a closing line carrying 2" "$( MDAT_OWED_REPLY_LINES=3 rigClosing )" "(2 more owed replies not shown)"
printf '%s\t%s\t%s\t%s\n' 1794300001 slack:C0RIG0001:1794300001.000100 UOWNER001 "@keeper-five owner older" 1794300002 slack:C0RIG0001:1794300002.000100 UPERSON1 "person newer" > "$rigFileFive"
rigAssert "two rows, the older the human-owner's: his row is printed first" "$( AgentsToolsOwedRepliesPrint keeper-five 1794400000 "*" | sed -n 2p | cut -f1 | cut -d' ' -f4 )" "UOWNER001:"
printf '%s\t%s\t%s\t%s\n' 1794300001 slack:C0RIG0001:1794300001.000100 UPERSON1 "@keeper-five one" 1794300003 slack:C0RIG0001:1794300003.000100 UPERSON3 "@keeper-five three" 1794300002 slack:C0RIG0001:1794300002.000100 UPERSON2 "@keeper-five two" > "$rigFileFive"
rigAssert "three rows of other accounts: newest first" "$( AgentsToolsOwedRepliesPrint keeper-five 1794400000 "*" | sed -n '2,4p' | cut -d' ' -f4 | LC_ALL=C tr '\n' ' ' )" "UPERSON3: UPERSON2: UPERSON1: "
rigSeed 20 UPERSON1 1794300010
printf '1794300000\tslack:C0RIG0001:1794300000.000100\tUOWNER001\t@keeper-five the oldest row, the human-owner'"'"'s\n' >> "$rigFileFive"
rigAssert "the human-owner's oldest row is first among 21, and 12 rows print" "$( AgentsToolsOwedRepliesPrint keeper-five 1794400000 "*" | sed -n 2p | cut -d' ' -f4 ):$( rigRows )" "UOWNER001::12"
echo "-- 9. the conversations are always named --"
printf '%s\t%s\t%s\t%s\n' 1794300001 slack:C0RIG0001:1794300001.000100 UPERSON1 "@keeper-five in one" 1794300002 slack:C0RIG0002:1794300002.000100 UPERSON2 "@keeper-five in two" > "$rigFileFive"
rigRc=0 ; rigOut="$( AgentsToolsOwedRepliesPrint keeper-five 1794400000 2> /dev/null )" || rigRc=$?
rigAssert "a print naming no conversation is refused, and prints nothing" "$rigRc:$( printf '%s' "$rigOut" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" "1:0"
rigAssert "a print naming one conversation lists only the row owed there" \
	"$( AgentsToolsOwedRepliesPrint keeper-five 1794400000 C0RIG0002 | LC_ALL=C grep -c -e 'C0RIG0001' -e 'C0RIG0002' ):$( AgentsToolsOwedRepliesPrint keeper-five 1794400000 C0RIG0002 | LC_ALL=C grep -c 'C0RIG0002' )" "1:1"
printf '%s: %s passed, %s failed\n' "${0##*/}" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
