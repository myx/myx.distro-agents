#!/usr/bin/env bash
## Behavioural check on which messages a member owes a reply to (sh-lib/member/AgentsTools.OwedReplies.decl.include).
## The list is read by every duty before every round, so a row that names no work of the member's is paid for on every
## cycle. Held:
##   1. a message that addresses the member is owed: by mention id, by the team's own `*_member_*` header, in one of the
##      member's direct conversations, and as an answer to the member's own post.
##   2. a `channel_join` notice that asks nothing is not owed, and the control reads it in the same rendering.
##   3. the member's own post is not owed, by its account and by its name, and the control reads it in the same rendering.
##   4. a store line of our own post (`[local: ...]`, its ts the epoch it was stored at, `.000000`) is not owed.
##   5. an ask record row addressed to the member is owed.
##   6. an address this pass invented is proved against the message itself, with an invented ts beside a real one through the same
##      call: the invented one is dropped and recorded as dismissed, the real one stays.
##   7. a `channel_join` notice that asks nothing, a member's own sent post, a readback row left behind by a revise, an ask record
##      whose ts answers `thread_not_found` on every read, and a local-mirror row's whole-second ts with no message behind it are
##      each absent from the list; each is present in the raw rendering or the store the control reads.
##   8. a member with no thread addressed to it reads an empty owed-reply list, and a thread that does address the member still
##      appears beside it, so the empty list is no proof by itself.
## Offline: a temp workspace, a Slack-shaped fake curl first on PATH, no network.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" ] || rigRefuse "the owed-replies include is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOwedRepliesAddressCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM
## A Slack-shaped fake curl first on PATH, so the existence proof answers from the scenario and never opens a socket.
rigScenario="$rigTmp/scenario"
mkdir -p "$rigTmp/bin" "$rigTmp/.local/.agents" "$rigTmp/.local/agents/cache" "$rigScenario" || exit 1
printf '%s\n' 'SLACK_CHANNEL_MAGIC_TEAM=C0RIGTEAM1' 'SLACK_BOT_TOKEN=rig-bot-token-TEAM' > "$rigTmp/.local/.agents/magic-team.agent.env"
cp "$rigPackage/sh-test/check-fixtures/owed-replies.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing: $rigPackage/sh-test/check-fixtures/owed-replies.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
export RIG_SCENARIO="$rigScenario" MDSC_CMD=AgentsOwedRepliesAddressCheck
## One real message in the scenario, of each kind the two reads serve: a conversation message, and a thread reply.
printf '{"ok":true,"messages":[{"ts":"1794216140.000001","user":"UPERSON01","text":"where does the variable go?"}]}\n' > "$rigScenario/history.1794216140.000001.json"
printf '{"ok":true,"messages":[{"ts":"1794216210.000001","user":"UPERSON02","text":"a reply to the handback I posted"}]}\n' > "$rigScenario/replies.1794216210.000001.json"
printf '{"ok":true,"messages":[{"ts":"1794216180.000001","user":"U0RIGBOT01","text":"May the participants have these, for this task only?"}]}\n' > "$rigScenario/history.1794216180.000001.json"
## The one call that answers about a message itself: the permalink read. A ts with no such file answers message_not_found.
printf '{"ok":true,"permalink":"https://rig.invalid/archives/C0RIGTEAM1/p1794216180000001","channel":"C0RIGTEAM1"}\n' > "$rigScenario/here.1794216180.000001.json"
printf '{"ok":true,"permalink":"https://rig.invalid/archives/C0RIGTEAM1/p1794216210000001","channel":"C0RIGTEAM1"}\n' > "$rigScenario/here.1794216210.000001.json"
rigFailCount=0
rigPassCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
export MMDAPP="$rigTmp"
## The member's own account, so a mention id resolves to it, and a post of it is the member's own.
rigMember="keeper-rig"
printf 'generation 1\n%s=USELFRIG1=self=-=-=-\nhuman-owner=UOWNERRIG=owner=-=-=-\n' "$rigMember" > "$rigTmp/.local/agents/cache/slack-identities.cache"
. "$rigPackage/sh-lib/member/AgentsTools.OwedReplies.decl.include" || exit 1
rigStore="$rigTmp/.local/agents/schedule/owed/$rigMember"
rigRows(){ wc -l < "$rigStore" 2> /dev/null | LC_ALL=C tr -d ' ' || printf 0 ; }

## ONE RENDERING, as a Wait hands it over with its reply addresses on. Every line stands in a conversation, under its
## `# in` marker, as the renderings really spell it.
rigArrivals='# in C0RIGTEAM1
1794216110.000001 | USLACKBOT | [reply-to: slack:C0RIGTEAM1:1794216110.000001] has joined the channel
1794216120.000001 | keeper-rig | [reply-to: slack:C0RIGTEAM1:1794216120.000001] # Handback Reviewed the wiring and left it uncommitted
1794216130.000001 | U0RIGBOT01 | [reply-to: slack:C0RIGTEAM1:1794216130.000001] morning, all channels are green
1794216140.000001 | UPERSON01 | [reply-to: slack:C0RIGTEAM1:1794216140.000001] <@USELFRIG1> where does the variable go?
1794216150.000001 | keeper-rig | [reply-to: slack:C0RIGTEAM1:1794216150.000001] [local: 20261204T120000000Z-0000RIG1] a post of ours, before Slack gave it a ts
1794216160.000000 | keeper-rig | [reply-to: slack:C0RIGTEAM1:1794216160.000000] [local: 20261204T120100000Z-0000RIG2] our store line, its ts the epoch it was stored at
1794216170.000001 | keeper-rig | [reply-to: slack:C0RIGTEAM1:1794216170.000001] Session 1794216170 started by keeper-rig
1794216180.000001 | U0RIGBOT01 | [reply-to: slack:C0RIGTEAM1:1794216180.000001] [ask: abcd-1234] May the participants have these, for this task only?
1794216190.000001 | U0RIGBOT01 | [reply-to: slack:C0RIGTEAM1:1794216190.000001] :dna: *_magic-coordinator_* @dispatchr (work-duty) → :gift: *_keeper-rig_* a post of the tooling to the member
1794216195.000001 | U0RIGBOT01 | [reply-to: slack:C0RIGTEAM1:1794216195.000001] :dna: *_keeper-rig_* @lexr (epic-build) → :gift: *_magic-coordinator_* a post the member sent, under the shared account
# in D0RIGDM001
1794216200.000001 | U0RIGBOT01 | [reply-to: slack:D0RIGDM001:1794216200.000001] the sessions are counted once each
# replies to your post C0RIGTEAM1:1794216110.000001
1794216210.000001 | UPERSON02 | [reply-to: slack:C0RIGTEAM1:1794216210.000001] a reply to the handback I posted
# in C0RIGTEAM1
1794216220.000001 | U0RIGBOT01 | [reply-to: slack:C0RIGTEAM1:1794216220.000001] [tracking: start] Session started by the schedule'

echo "-- 2, 3. the control: the join notice and the member's own post are in the rendering --"
rigArrivalsRaw="$rigArrivals"
rigAssert "the rendering itself carries the join notice" "$( printf '%s\n' "$rigArrivalsRaw" | grep -c 'has joined the channel' )" "1"
rigAssert "the rendering itself carries the member's own post" "$( printf '%s\n' "$rigArrivalsRaw" | grep -c '^1794216120.000001' )" "1"

echo "-- 1, 2, 3, 4, 5. only the messages that address the member are owed --"
printf '%s\n' "$rigArrivals" | AgentsToolsOwedRepliesNote "$rigMember" 1794216300
rigAssert "the join notice is not owed" "$( grep -c '1794216110' "$rigStore" )" "0"
rigAssert "the member's own post is not owed" "$( grep -c '1794216120' "$rigStore" )" "0"
rigAssert "a channel line naming nobody is not owed" "$( grep -c '1794216130' "$rigStore" )" "0"
rigAssert "a mention of the member is owed" "$( grep -c '1794216140' "$rigStore" )" "1"
rigAssert "one of our own posts, before Slack gave it a ts, is not owed" "$( grep -c '1794216150' "$rigStore" )" "0"
rigAssert "our store line's own epoch ts is not owed" "$( grep -c '1794216160' "$rigStore" )" "0"
rigAssert "a notice of the tooling is not owed" "$( grep -c '1794216170' "$rigStore" )" "0"
rigAssert "an ask addressed to the member is owed" "$( grep -c '1794216180' "$rigStore" )" "1"
rigAssert "a post of the tooling to the member is owed" "$( grep -c '1794216190' "$rigStore" )" "1"
rigAssert "a post the member itself sent, under the shared account, is not owed" "$( grep -c '1794216195' "$rigStore" )" "0"
rigAssert "a message in the member's direct conversation is owed" "$( grep -c '1794216200' "$rigStore" )" "1"
rigAssert "a reply to the member's own post is owed" "$( grep -c '1794216210' "$rigStore" )" "1"
rigAssert "the tracked line of the tooling is not owed" "$( grep -c '1794216220' "$rigStore" )" "0"
rigAssert "five rows are owed, and they are the five the member is asked in" "$( rigRows )" "5"
rigAssert "the list names them" \
	"$( AgentsToolsOwedRepliesPrint "$rigMember" 1794219000 '*' | grep -c '^- ' )" "5"

echo "-- 6. an invented address is proved against the message, beside a real one --"
## A row stored as an earlier pass left it: its record keeps a ts Slack never gave a message, and its record's own text says nothing.
## Beside it, the row of a real message. One noting pass, one call each.
printf '%s\n' \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794217000.999999\tU0RIGBOT01\t[ask: abcd-0002] an ask a revise left behind' )" \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794216180.000001\tU0RIGBOT01\t[ask: abcd-0001] an ask Slack holds' )" \
	> "$rigStore"
## A row the member dismissed is no answer about the message, so it is not asked about again.
printf '%s\n' "$( printf '1794216000\tslack:C0RIGTEAM1:1794217001.000000\tcleared before this pass' )" >> "$rigStore.dismissed"
printf '%s\n' "$( printf '1794216000\tslack:C0RIGTEAM1:1794217001.000000\ta row the member dismissed' )" >> "$rigStore"
: > "$rigScenario/calls"
printf '' | AgentsToolsOwedRepliesNote "$rigMember" 1794217100
rigAssert "the invented ts is dropped from the store, and the real one stays" \
	"$( grep -c '1794217000.999999' "$rigStore" ):$( grep -c '1794216180.000001' "$rigStore" )" "0:1"
rigAssert "the invented ts is recorded as dismissed, so it never returns" \
	"$( grep -c '1794217000.999999' "$rigStore.dismissed" )" "1"
rigAssert "the call that proves it is the permalink read, once for the invented ts and once for the real one" \
	"$( grep -c '^chat.getPermalink 1794217000.999999$' "$rigScenario/calls" ):$( grep -c '^chat.getPermalink 1794216180.000001$' "$rigScenario/calls" )" "1:1"
rigAssert "control: the dismissed row is not asked about at all" \
	"$( grep -c '1794217001.000000' "$rigScenario/calls" )" "0"

echo "-- 6b. a stored row is judged by the one rule, and a row that names nobody costs no call --"
## Rows already noted in a member's store are judged by the same pass as a new one, not only proved.
printf '%s\n' \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794216210.000001\tUPERSON02\ta reply that names nobody' )" \
	"$( printf '1794216000\tslack:C0RIGTEAM1:1794216220.000001\tUPERSON02\ta reply under my own post\town' )" \
	> "$rigStore"
: > "$rigScenario/calls"
printf '' | AgentsToolsOwedRepliesNote "$rigMember" 1794217200
rigAssert "the stored row that names nobody leaves the store, and the one addressed to the member stays" \
	"$( grep -c '1794216210.000001' "$rigStore" ):$( grep -c '1794216220.000001' "$rigStore" )" "0:1"
rigAssert "and neither costs a Slack call, because a ts that names a message is never proved" \
	"$( grep -c -e '1794216210.000001' -e '1794216220.000001' "$rigScenario/calls" )" "0"

echo "-- 6c. a thread read that answers thread_not_found drops nothing, and the permalink decides --"
## A whole-second ts answers thread_not_found on the reply read while Slack holds it, and no dismissal may be taken from that answer. Here the same ts
## answers thread_not_found on the reply read and is held by Slack, so the row stays: no absence is read off a failed read.
printf '{"ok":true,"messages":[{"ts":"1794216250.000000","user":"UPERSON03","text":"@%s a whole-second ts Slack really holds"}]}\n' "$rigMember" > "$rigScenario/history.1794216250.000000.json"
printf '{"ok":true,"permalink":"https://rig.invalid/archives/C0RIGTEAM1/p1794216250000000","channel":"C0RIGTEAM1"}\n' > "$rigScenario/here.1794216250.000000.json"
printf '%s\n' "$( printf '1794216000\tslack:C0RIGTEAM1:1794216250.000000\tUPERSON03\t@%s a whole-second ts Slack really holds' "$rigMember" )" > "$rigStore"
printf '' > "$rigStore.dismissed"
: > "$rigScenario/calls"
printf '' | AgentsToolsOwedRepliesNote "$rigMember" 1794217150
## The pass reads no thread for this row: it asks about the message itself, and that one call is what keeps the row.
rigAssert "control: the pass asked the permalink read about that ts, and no thread read" \
	"$( grep -c '^chat.getPermalink 1794216250.000000$' "$rigScenario/calls" ):$( grep -c '^conversations.replies 1794216250.000000$' "$rigScenario/calls" )" "1:0"
rigAssert "and the row stays, because the permalink read found the message" \
	"$( grep -c '1794216250.000000' "$rigStore" )" "1"
rigAssert "with no dismissal recorded for it" \
	"$( grep -c '1794216250.000000' "$rigStore.dismissed" 2> /dev/null || : )" "0"

echo "-- 7. the five shapes, each absent from the list, each present in the raw control --"
printf '' > "$rigStore"
printf '' > "$rigStore.dismissed"
rigShapes='# in C0RIGTEAM1
1794216110.000001 | USLACKBOT | [reply-to: slack:C0RIGTEAM1:1794216110.000001] has joined the channel
1794216120.000001 | keeper-rig | [reply-to: slack:C0RIGTEAM1:1794216120.000001] my own sent post
1794216130.000001 | U0RIGBOT01 | [reply-to: slack:C0RIGTEAM1:1794216130.000001] :dna: *_keeper-rig_* @lexr (epic-build) → :gift: *_magic-coordinator_* my own sent post under the shared account
1794216140.000001 | UPERSON01 | [reply-to: slack:C0RIGTEAM1:1794216140.000001] <@USELFRIG1> where does the variable go?'
printf '%s\n' "$rigShapes" > "$rigScenario/shapes.txt"
rigAssert "the raw control carries the join notice, the member's own post and its shared-account post" \
	"$( grep -c -e 'has joined the channel' -e '^1794216120.000001' -e '^1794216130.000001' "$rigScenario/shapes.txt" )" "3"
printf '%s\n' "$rigShapes" | AgentsToolsOwedRepliesNote "$rigMember" 1794217300
rigAssert "the join notice is not owed" "$( grep -c '1794216110' "$rigStore" )" "0"
rigAssert "the member's own sent post is not owed" "$( grep -c '1794216120' "$rigStore" )" "0"
rigAssert "the member's own post under the shared account is not owed" "$( grep -c '1794216130' "$rigStore" )" "0"
rigAssert "control: the message that addresses the member is owed" "$( grep -c '1794216140' "$rigStore" )" "1"
## A readback row a revise left behind names the ts of its first post, which answers thread_not_found on every read.
printf '%s\n' "$( printf '1794216000\tslack:C0RIGTEAM1:1794217400.000001\tU0RIGBOT01\t[ask: abcd-0001] a readback a revise replaced' )" >> "$rigStore"
printf '%s\n' "$( printf '1794216000\tslack:C0RIGTEAM1:1794217500.000000\tU0RIGBOT01\ta local-mirror row whose whole-second ts sits behind no message' )" >> "$rigStore"
rigAssert "control: the two stored rows are in the store before the pass" "$( rigRows )" "3"
printf '' | AgentsToolsOwedRepliesNote "$rigMember" 1794217600
rigAssert "the readback row left by a revise is dropped" "$( grep -c '1794217400.000001' "$rigStore" )" "0"
rigAssert "the local-mirror row's whole-second ts is dropped" "$( grep -c '1794217500.000000' "$rigStore" )" "0"
## The list a duty reads is the store the pass left, so the store is what this reads: a row owed is in it, and no dropped shape is.
rigAssert "control: the row that addresses the member is in the store" "$( grep -c '1794216140.000001' "$rigStore" )" "1"
rigAssert "the store is empty of the five shapes" \
	"$( grep -c -e '1794216110' -e '1794216120' -e '1794216130' -e '1794217400' -e '1794217500' "$rigStore" )" "0"

echo "-- 8. a member with no thread addressed to it reads an empty list --"
rigQuiet="# in C0RIGTEAM1
1794216500.000001 | USLACKBOT | [reply-to: slack:C0RIGTEAM1:1794216500.000001] has joined the channel
1794216510.000001 | keeper-quiet | [reply-to: slack:C0RIGTEAM1:1794216510.000001] my own morning line
1794216520.000001 | U0RIGBOT01 | [reply-to: slack:C0RIGTEAM1:1794216520.000001] nothing here asks the member anything"
printf '%s\n' "$rigQuiet" | AgentsToolsOwedRepliesNote keeper-quiet 1794216600
rigAssert "nothing is owed, so none is listed" "$( AgentsToolsOwedRepliesPrint keeper-quiet 1794219000 '*' | wc -l | LC_ALL=C tr -d ' ' )" "0"
## The control beside that empty list: the same member, one thread that does address it, so the pass is shown to fill a list.
printf '%s\n' "$rigQuiet
1794216530.000001 | UPERSON04 | [reply-to: slack:C0RIGTEAM1:1794216530.000001] @keeper-quiet one thread does ask" | AgentsToolsOwedRepliesNote keeper-quiet 1794216600
rigAssert "and one thread that addresses it is listed" "$( AgentsToolsOwedRepliesPrint keeper-quiet 1794219000 '*' | LC_ALL=C grep -c '1794216530.000001' )" "1"

printf '\n%d passed, %d failed\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
