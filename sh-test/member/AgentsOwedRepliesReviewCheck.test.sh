#!/usr/bin/env bash
## Behavioural check on the review's own conditions for the owed-reply store (sh-lib/member/AgentsTools.OwedReplies.include,
## AgentsOwedRepliesRule.awk, AgentsOwedRepliesNote.awk). Held:
##   1. THE BOUND ON PROVING: a pass proves at most MDAT_OWED_PROVE_MAX rows, and a verdict once reached is never asked again.
##      MDAT_OWED_PROVE_MAX=0 makes no call at all, and every row stays.
##   2. NO ROW IS DISMISSED ON AN ANSWER THAT PROVES NOTHING: an unmatched `ok:true`, and a `thread_not_found`, leave the row
##      where it is. Only `message_not_found` dismisses it, and the control is the same call on a ts Slack holds.
##   3. A DISMISSAL STICKS: a send into the thread clears the row and records the address once; a later pass that shows the same
##      message again leaves the store empty, and the record still holds one row.
##   4. A MENTION BY ACCOUNT ID counts only where a cache holds the member's id. With no id the message is not owed, and the
##      pass says so on stderr. Control: with the id in the cache the same message is owed.
##   5. THE HUMAN-OWNER'S OWN EVENT NOTICE is not owed, and his message that names the member is. Control: the notice is in the
##      rendering and the block still lists the one message that asks him.
##   6. A LEGACY ROW carries no marker and is judged by the same rule: one that names nobody leaves the store, one that names the
##      member stays. Control: both rows are in the store before the pass.
##   7. ONE MESSAGE IS ONE ROW: the local mirror's row and the message's own row, same user and same text, keep the real one only.
## Offline: a temp workspace, a Slack-shaped fake curl first on PATH, no network.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.include" ] || rigRefuse "the owed-replies include is not in the package"
[ -f "$rigPackage/sh-test/check-fixtures/owed-replies.curl.stub.sh" ] || rigRefuse "the fake curl fixture is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOwedRepliesReviewCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
rigScenario="$rigTmp/scenario"
mkdir -p "$rigTmp/bin" "$rigTmp/.local/cache/comms/slack" "$rigTmp/.local/agents/cache" "$rigTmp/.local/agents/schedule/owed" "$rigScenario" || exit 1
printf 'SLACK_CHANNEL_MAGIC_TEAM=C0RIGTEAM1\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/.local/.agents-magic-team.agent.env" 2> /dev/null || :
mkdir -p "$rigTmp/.local/.agents" || exit 1
printf 'SLACK_CHANNEL_MAGIC_TEAM=C0RIGTEAM1\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/.local/.agents/magic-team.agent.env"
cp "$rigPackage/sh-test/check-fixtures/owed-replies.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl could not be copied"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
export RIG_SCENARIO="$rigScenario" MDSC_CMD=AgentsOwedRepliesReviewCheck
export MMDAPP="$rigTmp"
rigMember="keeper-rig"
rigStore="$rigTmp/.local/agents/schedule/owed/$rigMember"
rigIdentities="$rigTmp/.local/agents/cache/slack-identities.cache"
rigMemberId="USELFRIG1"
rigCached(){ ## the member's id in the cache, or `-` for none
	printf 'generation 1\n%s=%s=self=-=-=-\nhuman-owner=UOWNERRIG=owner=-=-=-\n' "$rigMember" "${1:-$rigMemberId}" > "$rigIdentities"
}
rigCached
. "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.include" || exit 1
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
rigCalls(){ LC_ALL=C grep -c "^chat.getPermalink $1\$" "$rigScenario/calls" 2> /dev/null || : ; }
rigRows(){ LC_ALL=C awk 'END { print NR + 0 ; }' "$rigStore" 2> /dev/null ; }
rigDismissed(){ ## text -- how many rows of the dismissal record hold it, and 0 where the record is not there
	if [ ! -f "$rigStore.dismissed" ] ; then printf 0 ; return 0 ; fi
	LC_ALL=C awk -v want="$1" 'index( $0, want ) { count++ } END { print count + 0 ; }' "$rigStore.dismissed" ; }
rigRow(){ ## ts -- 1 where the store holds a row of that ts
	LC_ALL=C awk -v want="$1" 'index( $0, want ) { count++ } END { print ( count ? 1 : 0 ) ; }' "$rigStore" 2> /dev/null ; }
rigHere(){ printf '{"ok":true,"permalink":"https://rig.invalid/archives/C0RIGTEAM1/p%s","channel":"C0RIGTEAM1"}\n' "${1//./}" > "$rigScenario/here.$1.json" ; }
rigGone(){ rm -f "$rigScenario/here.$1.json" ; }
rigAbsent(){ printf '{"ok":false,"error":"message_not_found"}\n' > "$rigScenario/here.$1.json" ; }
rigUnproven(){ printf '{"ok":true,"messages":[],"has_more":false}\n' > "$rigScenario/here.$1.json" ; }
rigSeed(){ printf '%s\n' "$@" > "$rigStore" ; }

echo "-- 1. the bound on proving --"
## Four rows whose ts may name no message: an ask row and a whole-second ts each. Two are proved in one pass, never more.
rigHere 1794217000.000001 ; rigHere 1794217001.000001 ; rigHere 1794217002.000000 ; rigHere 1794217003.000000
rigSeed \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794217000.000001\tU0RIGBOT01\t[ask: aaaa-0001] an ask' )" \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794217001.000001\tU0RIGBOT01\t[ask: aaaa-0002] another ask' )" \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794217002.000000\tU0RIGBOT01\t[ask: aaaa-0003] a mirror line' )" \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794217003.000000\tU0RIGBOT01\t[ask: aaaa-0004] another mirror line' )"
: > "$rigScenario/calls"
printf '' | MDAT_OWED_PROVE_MAX=2 AgentsToolsOwedRepliesNote "$rigMember" 1794217100
rigAssert "two rows proved in one pass, and no more" "$( LC_ALL=C grep -c '^chat.getPermalink ' "$rigScenario/calls" )" "2"
printf '' | MDAT_OWED_PROVE_MAX=2 AgentsToolsOwedRepliesNote "$rigMember" 1794217200
rigAssert "the second pass proves the other two, and asks about no row twice" \
	"$( LC_ALL=C grep -c '^chat.getPermalink ' "$rigScenario/calls" )" "4"
rigAssert "each of the four addresses was asked about once" \
	"$( rigCalls 1794217000.000001 ):$( rigCalls 1794217001.000001 ):$( rigCalls 1794217002.000000 ):$( rigCalls 1794217003.000000 )" "1:1:1:1"
rigAssert "the four rows stay, because every one of them answered that the message is there" "$( rigRows )" "4"
printf '' | MDAT_OWED_PROVE_MAX=0 AgentsToolsOwedRepliesNote "$rigMember" 1794217300
rigAssert "a bound of zero makes no call at all" "$( LC_ALL=C grep -c '^chat.getPermalink ' "$rigScenario/calls" )" "4"

echo "-- 2. no row is dismissed on an answer that proves nothing --"
rigSeed "$( printf '1794216000\tslack:C0RIGTEAM1:1794218000.000001\tU0RIGBOT01\t[ask: bbbb-0001] an ask Slack holds' )"
rm -f "$rigStore.dismissed" "$rigStore.proved"
: > "$rigStore.dismissed" ; : > "$rigStore.proved"
printf '{"ok":true,"messages":[]}\n' > "$rigScenario/here.1794218000.000001.json"
printf '' | AgentsToolsOwedRepliesNote "$rigMember" 1794218100
rigAssert "an unmatched ok:true leaves the row, and dismisses nothing" \
	"$( rigRow 1794218000.000001 ):$( rigDismissed 1794218000 )" "1:0"
printf '{"ok":false,"error":"thread_not_found"}\n' > "$rigScenario/here.1794218000.000001.json"
printf '' | AgentsToolsOwedRepliesNote "$rigMember" 1794218200
rigAssert "a thread_not_found leaves the row, and dismisses nothing" \
	"$( rigRow 1794218000.000001 ):$( rigDismissed 1794218000 )" "1:0"
rigAbsent 1794218000.000001
printf '' | AgentsToolsOwedRepliesNote "$rigMember" 1794218300
rigAssert "control: message_not_found dismisses it, and the row leaves the store" \
	"$( rigRow 1794218000.000001 ):$( rigDismissed 1794218000 )" "0:1"

echo "-- 3. a dismissal sticks --"
rigSeed "$( printf '1794216000\tslack:C0RIGTEAM1:1794219000.000001\tUPERSON01\t@%s where does it go?' "$rigMember" )"
rm -f "$rigStore.dismissed"
AgentsToolsOwedRepliesClear "$rigMember" slack C0RIGTEAM1 1794219000.000001
rigAssert "the send clears the row and records the address once" \
	"$( rigRows ):$( rigDismissed 1794219000.000001 )" "0:1"
printf '# in C0RIGTEAM1\n1794216000.000001 | UPERSON01 | [reply-to: slack:C0RIGTEAM1:1794219000.000001] @%s where does it go?\n' "$rigMember" | AgentsToolsOwedRepliesNote "$rigMember" 1794219100
rigAssert "the pass that shows the message once more leaves the store empty" "$( rigRows )" "0"
AgentsToolsOwedRepliesClear "$rigMember" slack C0RIGTEAM1 1794219000.000001
rigAssert "a second clear records no second dismissal" "$( rigDismissed 1794219000.000001 )" "1"
rigAssert "and the block lists nothing for it" "$( MDAT_OWED_REPLY_SECONDS=0 AgentsToolsOwedRepliesPrint "$rigMember" 1794220000 '*' | LC_ALL=C grep -c '1794219000' )" "0"

echo "-- 4. a mention by account id counts only where a cache holds the id --"
rigCached "-"
rigSeed
printf '# in C0RIGTEAM1\n1794216000.000001 | UPERSON01 | [reply-to: slack:C0RIGTEAM1:1794219100.000001] <@%s> where does it go?\n' "$rigMemberId" | AgentsToolsOwedRepliesNote "$rigMember" 1794219200 2> "$rigTmp/warn"
rigAssert "with no cached id the mention is not owed" "$( rigRow 1794219100.000001 )" "0"
rigAssert "and the pass says so on stderr, naming the member" \
	"$( LC_ALL=C grep -c "no member id is cached for $rigMember" "$rigTmp/warn" )" "1"
rigCached "$rigMemberId"
printf '# in C0RIGTEAM1\n1794216000.000001 | UPERSON01 | [reply-to: slack:C0RIGTEAM1:1794219200.000001] <@%s> and this one?\n' "$rigMemberId" | AgentsToolsOwedRepliesNote "$rigMember" 1794219300 2> /dev/null
rigAssert "control: with the id cached the same message is owed" "$( rigRow 1794219200.000001 )" "1"

echo "-- 5. the human-owner's own event notice is not owed --"
rigSeed
printf '# in C0RIGTEAM1\n1794216000.000001 | UOWNERRIG | [reply-to: slack:C0RIGTEAM1:1794219300.000001] has joined the channel\n1794216010.000001 | UOWNERRIG | [reply-to: slack:C0RIGTEAM1:1794219310.000001] @%s please check the deploy\n' "$rigMember" > "$rigTmp/arrivals"
rigAssert "control: the notice and his message are both in the rendering" "$( LC_ALL=C grep -c 'has joined the channel' "$rigTmp/arrivals" )" "1"
printf '%s\n' "$( cat "$rigTmp/arrivals" )" | AgentsToolsOwedRepliesNote "$rigMember" 1794219400 2> /dev/null
rigAssert "the human-owner's join notice is not owed" "$( rigRow 1794219300.000001 )" "0"
rigAssert "control: his message that names the member is owed" "$( rigRow 1794219310.000001 )" "1"
rigAssert "and the block lists that one message alone" "$( MDAT_OWED_REPLY_SECONDS=0 AgentsToolsOwedRepliesPrint "$rigMember" 1794220000 '*' | LC_ALL=C grep -c '^- ' )" "1"

echo "-- 6. a legacy row is judged by the same rule --"
rigSeed \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794219400.000001\tUPERSON01\ta row from before the markers, naming nobody' )" \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794219410.000001\tUPERSON01\ta row from before the markers, @%s named' "$rigMember" )"
rigAssert "control: both legacy rows are in the store before the pass" "$( rigRows )" "2"
printf '' | AgentsToolsOwedRepliesNote "$rigMember" 1794219500 2> /dev/null
rigAssert "the one that names nobody leaves, and the one that names the member stays" \
	"$( rigRow 1794219400.000001 ):$( rigRow 1794219410.000001 )" "0:1"

echo "-- 7. one message is one row --"
rigHere 1794219601.130819
rigSeed \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794219600.000000\tUPERSON01\t[ask: dddd-0001] Morning, team' )" \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794219601.130819\tUPERSON01\t[ask: dddd-0001] Morning, team' )"
rigAssert "control: the mirror's row and the message's own are both in the store, and both address the member" "$( rigRows )" "2"
printf '' | AgentsToolsOwedRepliesNote "$rigMember" 1794219700 2> /dev/null
rigAssert "the mirror's whole-second row of the same message goes" "$( rigRow 1794219600.000000 )" "0"
rigAssert "the message's own row stays, so the message is still owed once" "$( rigRow 1794219601.130819 )" "1"
rigSeed
printf '# in C0RIGTEAM1\n1794216000.000001 | UPERSON01 | [reply-to: slack:C0RIGTEAM1:1794219900.000000] [ask: cccc-0001] Morning, team\n1794216000.000002 | UPERSON01 | [reply-to: slack:C0RIGTEAM1:1794219901.130819] [ask: cccc-0001] Morning, team\n' | AgentsToolsOwedRepliesNote "$rigMember" 1794220000 2> /dev/null
rigAssert "one message that arrives under two ts values is noted once" \
	"$( LC_ALL=C grep -c 'Morning, team' "$rigStore" )" "1"

printf '\n%d passed, %d failed\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
