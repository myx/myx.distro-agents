#!/usr/bin/env bash
## Behavioural check on what follows the one reminder of an ask: --reassess-pending-reply, the REASSESS line, the short second reminder and the forward one step up.
## Offline: a Slack-shaped fake curl is first on PATH, and each scenario has its own workspace under .local/temp. Stamps are back-dated in the record, nothing waits.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigQuestions="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsQuestions.fn.sh"
rigMember="magic-tester"
rigOther="magic-architect"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to read under"
[ -d "${MDAT_SKILLSET_ROOT:-}/$rigOther" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigOther, the second addressee"
[ -d "${MDAT_SKILLSET_ROOT:-}/magic-coordinator" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold magic-coordinator, the one whose ask is forwarded"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's fixture that writes a rig's settings is missing from the package: sh-test/check-fixtures/rig-owner-writes.include.sh"
rigTmp="$( mkdir -p "$MMDAPP/.local/temp" && mktemp -d "$MMDAPP/.local/temp/AgentsPendingReplyReassessCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwx -- "$rigTmp" 2>/dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/tmp"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/pending-reply-remind-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
for rigModel in claude codex ; do
	cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/pending-reply-remind-check.model.stub.sh" "$rigTmp/bin/$rigModel" || rigRefuse "the stand-in for an agent CLI is missing from the package"
done
chmod +x "$rigTmp/bin/"*
rigSavedPath="$PATH"
PATH="$rigTmp/bin:/usr/bin:/bin"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHolds(){ ## file, fixed string
	grep -q -F -- "$2" "$1" 2>/dev/null && printf yes || printf no
}

rigNow="$( date +%s )"
rigScenarioDir=""
rigStart(){ ## scenario directory name
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/.local/agents/pending" "$rigScenarioDir/data"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_WORKSPACE_DOMAIN=rigspace\n' > "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	rigRigHostSet "$rigScenarioDir/ws"
	printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigScenarioDir/ws/.local/.agents/$rigMember.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-ARCH\n' > "$rigScenarioDir/ws/.local/.agents/$rigOther.agent.env"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
}
## The ts of a message posted <age> seconds ago.
rigTsOf(){ printf '%s.000100' "$(( rigNow - $1 ))" ; }
## One open ask, asked <age> seconds ago, its question the root of its own thread; extra header lines follow.
rigAsk(){ ## id, age seconds, address-to, extra header lines (each "key: value\n")
	{
		printf -- '---\nstatus: reply-pending\nowner: %s\nhost: rig\nkind: question\naddress-to: %s\nchannel: CRIG00001\nquestion-ts: %s\nthread-ts: %s\n' "$rigMember" "$3" "$( rigTsOf "$2" )" "$( rigTsOf "$2" )"
		printf 'addressees: URIGOWNER\nasking-accounts: URIGSELF1\nask-identity: member\nasked-at: 2026-09-29 12:00 +0300\n'
		printf '%b' "${4:-}"
		printf -- '---\n\n# Question asked\n\n# ❓ Question\n\nMay the rig keep report %s?\n\n**✅ How to answer**\n- reply in this thread\n' "$1"
	} > "$rigScenarioDir/ws/.local/agents/pending/$1.md"
}
rigRemind(){ ## output name
	printf '%s\n' '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.PendingReplyCollect.decl.include' \
		'. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.PendingReplyRemind.decl.include' \
		'. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.PendingReplyRemindRun.decl.include' \
		'AgentsToolsPendingReplyRemindRun || exit 1' \
	| ( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u ANTHROPIC_API_KEY -u OPENAI_API_KEY \
		TZ=UTC RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_DATA_ROOT="$rigScenarioDir/data" bash "$rigTool" --intern-mcp-execute ) \
		> "$rigScenarioDir/$1" 2> "$rigScenarioDir/$1.err"
	rigRc=$?
	grep -q -F -- 'REMIND: ' "$rigScenarioDir/$1" 2>/dev/null || rigRefuse "the reminder run never finished: $( grep -m1 ERROR "$rigScenarioDir/$1.err" )"
}
## An operation of a tool file, as the member's console calls it.
rigOp(){ ## output name, tool script, arguments...
	local opOut="$1" opScript="$2"
	shift 2
	( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u ANTHROPIC_API_KEY -u OPENAI_API_KEY -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID \
		TZ=UTC RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_DATA_ROOT="$rigScenarioDir/data" bash "$opScript" "$@" ) \
		> "$rigScenarioDir/$opOut" 2> "$rigScenarioDir/$opOut.err"
	rigRc=$?
}
rigField(){ ## id, field
	LC_ALL=C awk -v fieldKey="$2" 'index($0, fieldKey ": ") == 1 { print substr($0, length(fieldKey) + 3) ; exit ; }' "$rigScenarioDir/ws/.local/agents/pending/$1.md"
}
rigPosts(){ cat "$rigScenarioDir/posts" 2>/dev/null || printf 0 ; }
rigErrors(){ ## file -- how many error lines it holds (the system context says its own line first)
	LC_ALL=C awk '/⛔ ERROR/ { errorCount++ ; } END { print errorCount + 0 ; }' "$rigScenarioDir/$1" 2>/dev/null
}
rigPostsIn(){ ## thread ts -- how many posts went into that thread
	LC_ALL=C grep -l -F "\"thread_ts\":\"$1\"" "$rigScenarioDir"/post.[0-9] 2>/dev/null | LC_ALL=C awk 'END { print NR + 0 ; }'
}
rigStillLine(){ ## id
	printf 'REASSESS %s | reminded once and still unanswered: say it is still current (DistroAgentsQuestions.fn.sh --reassess-pending-reply %s --still-current), revise it (AskQuestion pending_id=%s revise=true), or settle it with its reason (DistroAgentsSession.fn.sh --settle-pending-reply %s --reason <text>, with --withdraw where nothing waits on it any more)' "$1" "$1" "$1" "$1"
}
rigStamped='reminder-30m: 2026-10-07 10:00 +0000\nreminders: 1\nlast-reminder-at: 2026-10-07 10:00 +0000\n'

echo "-- 1: one reminder sent, no reassessment: nothing more goes, however old, and the asker is told --"
rigStart plain
rigAsk ask-old $(( 3 * 3600 )) human-owner "$rigStamped"
rigAsk ask-older $(( 30 * 3600 )) human-owner "$rigStamped"
rigAsk ask-unreminded $(( 10 * 60 )) human-owner
rigRemind out
rigAssert "the run succeeds"                               "$rigRc" 0
rigAssert "nothing is posted, however old the ask"         "$( rigPosts ):$( rigHolds "$rigScenarioDir/out" 'REMINDED ' )" 0:no
rigAssert "the summary counts none"                        "$( rigHolds "$rigScenarioDir/out" 'REMIND: reminded=0 threads=0 digests=0 skipped=0 failed=0 held=0 escalated=0' )" yes
rigAssert "nothing is stamped"                             "$( rigField ask-old reminders ):$( rigField ask-old reminder-short ):$( rigField ask-older reminder-short )" "1::"
rigAssert "a reminded ask without a reassessment says so"  "$( rigHolds "$rigScenarioDir/out" "$( rigStillLine ask-old )" ):$( rigHolds "$rigScenarioDir/out" "$( rigStillLine ask-older )" )" yes:yes
rigAssert "an ask not yet reminded gets no such line"      "$( rigHolds "$rigScenarioDir/out" 'REASSESS ask-unreminded' )" no
rigAssert "and none is forwarded"                          "$( rigHolds "$rigScenarioDir/out" 'ESCALAT' )" no

echo "-- 2: --reassess-pending-reply --still-current, and its four refusals --"
rigStart op
rigAsk ask-ok $(( 40 * 60 )) human-owner "$rigStamped"
rigAsk ask-other $(( 40 * 60 )) human-owner "$rigStamped"
rigAsk ask-fresh $(( 10 * 60 )) human-owner
rigAsk ask-nocall $(( 40 * 60 )) human-owner "$rigStamped"
rigRemind before
rigAssert "before it, the REASSESS line stands"            "$( rigHolds "$rigScenarioDir/before" "$( rigStillLine ask-ok )" )" yes
rigOp ok "$rigQuestions" --reassess-pending-reply --team-member "$rigMember" ask-ok --still-current
rigAssert "the owner's call succeeds, and says so"         "$rigRc:$( sed -n 1p "$rigScenarioDir/ok" )" "0:REASSESSED: ask-ok still current"
rigAssert "reassessed-at on the record is the epoch of now" "$( rigField ask-ok reassessed-at | LC_ALL=C awk -v rigWas="$rigNow" '/^[0-9]+$/ && $1 >= rigWas && $1 <= rigWas + 600 { print "epoch" ; }' )" epoch
rigAssert "the other headers stand"                        "$( rigField ask-ok reminders ):$( rigField ask-ok status )" "1:reply-pending"
rigRemind after
rigAssert "after it, no REASSESS line for the ask"         "$( rigHolds "$rigScenarioDir/after" 'REASSESS ask-ok ' ):$( rigHolds "$rigScenarioDir/after" "$( rigStillLine ask-other )" )" no:yes
rigOp unknown "$rigQuestions" --reassess-pending-reply --team-member "$rigMember" ask-nobody --still-current
rigAssert "an unknown id is refused, in one line"          "$( [ "$rigRc" -ne 0 ] && printf refused ):$( rigErrors unknown.err )" refused:1
rigOp fresh "$rigQuestions" --reassess-pending-reply --team-member "$rigMember" ask-fresh --still-current
rigAssert "an ask with no reminder sent yet is refused, in one line" "$( [ "$rigRc" -ne 0 ] && printf refused ):$( rigErrors fresh.err ):$( rigField ask-fresh reassessed-at )" "refused:1:"
rigOp notowner "$rigQuestions" --reassess-pending-reply --team-member "$rigOther" ask-other --still-current
rigAssert "a caller that is not the owner is refused, in one line" "$( [ "$rigRc" -ne 0 ] && printf refused ):$( rigErrors notowner.err ):$( rigField ask-other reassessed-at )" "refused:1:"
rigOp nocall "$rigQuestions" --reassess-pending-reply --team-member "$rigMember" ask-nocall
rigAssert "the call without --still-current is refused, in one line" "$( [ "$rigRc" -ne 0 ] && printf refused ):$( rigErrors nocall.err ):$( rigField ask-nocall reassessed-at )" "refused:1:"

echo "-- 3: reassessed 31 minutes ago, unanswered: one SHORT reminder in the ask's own thread --"
rigStart short
rigAsk ask-short $(( 3 * 3600 )) human-owner "$rigStamped""reassessed-at: $(( rigNow - 31 * 60 ))\n"
rigAsk ask-early $(( 3 * 3600 + 7 )) human-owner "$rigStamped""reassessed-at: $(( rigNow - 10 * 60 ))\n"
rigRemind out
rigAssert "the short reminder is sent, as reminder 2"      "$( rigHolds "$rigScenarioDir/out" 'REMINDED ask-short human-owner thread reminder=2 stages=short' )" yes
rigAssert "one post only: the early one waits"             "$( rigPosts ):$( rigHolds "$rigScenarioDir/out" 'REMINDED ask-early' )" 1:no
rigAssert "it is a reply in the ask's own thread"          "$( rigPostsIn "$( rigTsOf $(( 3 * 3600 )) )" ):$( rigPostsIn "$( rigTsOf $(( 3 * 3600 + 7 )) )" )" 1:0
rigShortPost="$( LC_ALL=C grep -l -F "\"thread_ts\":\"$( rigTsOf $(( 3 * 3600 )) )\"" "$rigScenarioDir"/post.[0-9] | sed -n 1p )"
rigAssert "it names the number and points to the question above" "$( rigHolds "$rigShortPost" 'reminder 2' ):$( rigHolds "$rigShortPost" 'question above' )" yes:yes
rigAssert "it does not quote the question again"           "$( rigHolds "$rigShortPost" 'May the rig keep report' ):$( rigHolds "$rigShortPost" '> ' )" no:no
rigAssert "it tags the asked person"                       "$( rigHolds "$rigShortPost" 'URIGOWNER' )" yes
rigAssert "it is posted as the ask's owner"                "$( cat "$rigScenarioDir/post.1.auth" )" rig-user-token-TESTER
rigAssert "the record keeps the short reminder's stamp, in epoch seconds, and the count" "$( rigField ask-short reminder-short | LC_ALL=C awk -v rigWas="$rigNow" '/^[0-9]+$/ && $1 >= rigWas && $1 <= rigWas + 600 { print "epoch" ; }' ):$( rigField ask-short reminders )" epoch:2
rigRemind again
rigAssert "the next run sends nothing more for it"         "$( rigPosts ):$( rigHolds "$rigScenarioDir/again" 'REMINDED ask-short' ):$( rigHolds "$rigScenarioDir/again" 'REASSESS ask-short' )" 1:no:no

echo "-- 4: answered in its thread in between: no short reminder --"
rigStart short-answered
rigHeldAt=$(( 3 * 3600 ))
rigAsk ask-answered "$rigHeldAt" human-owner "$rigStamped""reassessed-at: $(( rigNow - 31 * 60 ))\n"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"question"},{"ts":"%s","user":"URIGOWNER","thread_ts":"%s","text":"yes, keep it"}],"has_more":false}\n' \
	"$( rigTsOf "$rigHeldAt" )" "$( rigTsOf 600 )" "$( rigTsOf "$rigHeldAt" )" > "$rigScenarioDir/replies.$( rigTsOf "$rigHeldAt" ).json"
rigRemind out
rigAssert "the answer holds the short reminder back"       "$( rigHolds "$rigScenarioDir/out" 'HELD ask-answered human-owner | a reply or a click of its addressee stands in ' ):$( rigPosts )" yes:0
rigAssert "and the count stays"                            "$( rigField ask-answered reminders )" 1

echo "-- 5: the short reminder sent more than two hours ago, unanswered: forwarded once --"
rigStart escalate
rigAsk ask-esc $(( 5 * 3600 )) magic-coordinator "$rigStamped""reassessed-at: $(( rigNow - 3 * 3600 ))\nreminder-short: $(( rigNow - 2 * 3600 - 600 ))\nreminders: 2\n"
rigRemind out
rigAssert "it says it escalated, and to whom"              "$( rigHolds "$rigScenarioDir/out" 'ESCALATED ask-esc human-owner' )" yes
rigAssert "the summary counts it"                          "$( rigHolds "$rigScenarioDir/out" 'escalated=1' )" yes
rigAssert "the record carries the forward's fields"        "$( [ -n "$( rigField ask-esc forward-channel )" ] && printf channel ):$( [ -n "$( rigField ask-esc forward-ts )" ] && printf ts ):$( [ -n "$( rigField ask-esc forward-addressees )" ] && printf who ):$( rigField ask-esc forwarded-by )" "channel:ts:who:magic-coordinator"
rigAssert "and why the tooling forwarded it"               "$( rigField ask-esc forwarded-why )" "unanswered after two reminders"
rigAssert "one post went, the forward to the human-owner"  "$( rigPosts )" 1
rigAssert "the ask stays open"                             "$( rigField ask-esc status )" reply-pending
rigRemind again
rigAssert "a second run forwards nothing"                  "$( rigHolds "$rigScenarioDir/again" 'ESCALATED' ):$( rigPosts ):$( rigHolds "$rigScenarioDir/again" 'escalated=0' )" no:1:yes

echo "-- 5b: the same, answered in its thread in between: nothing is forwarded --"
rigStart escalate-answered
rigAsk ask-esc-answered "$rigHeldAt" magic-coordinator "$rigStamped""reassessed-at: $(( rigNow - 3 * 3600 ))\nreminder-short: $(( rigNow - 2 * 3600 - 600 ))\nreminders: 2\n"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"question"},{"ts":"%s","user":"URIGOWNER","thread_ts":"%s","text":"yes, keep it"}],"has_more":false}\n' \
	"$( rigTsOf "$rigHeldAt" )" "$( rigTsOf 600 )" "$( rigTsOf "$rigHeldAt" )" > "$rigScenarioDir/replies.$( rigTsOf "$rigHeldAt" ).json"
rigRemind out
rigAssert "nothing is forwarded over the answer"           "$( rigHolds "$rigScenarioDir/out" 'ESCALATED' ):$( rigPosts ):$( rigField ask-esc-answered forward-ts )" no:0:
rigAssert "the answer is held, and said"                   "$( rigHolds "$rigScenarioDir/out" 'HELD ask-esc-answered ' )" yes

echo "-- 5c: already forwarded, or addressed to the top: no forward, said once --"
rigStart escalate-none
rigAsk ask-fwd $(( 5 * 3600 )) "$rigOther" "$rigStamped""reassessed-at: $(( rigNow - 3 * 3600 ))\nreminder-short: $(( rigNow - 3 * 3600 ))\nreminders: 2\nforward-channel: DRIGBOTDM\nforward-ts: $( rigTsOf $(( 3 * 3600 + 900 )) )\nforward-addressees: URIGOWNER\nforwarded-by: $rigOther\n"
rigAsk ask-top $(( 5 * 3600 )) human-owner "$rigStamped""reassessed-at: $(( rigNow - 3 * 3600 ))\nreminder-short: $(( rigNow - 3 * 3600 ))\nreminders: 2\n"
rigAsk ask-member $(( 5 * 3600 )) "$rigOther" "$rigStamped""reassessed-at: $(( rigNow - 3 * 3600 ))\nreminder-short: $(( rigNow - 2 * 3600 - 600 ))\nreminders: 2\n"
rigRemind out
rigAssert "an ask to another member is not forwarded, and says why" "$( rigHolds "$rigScenarioDir/out" "ESCALATION-NONE ask-member | it is addressed to $rigOther, and only an ask to the coordinator is forwarded by the tooling" ):$( rigField ask-member forward-ts )" yes:
rigAssert "the forwarded ask is not forwarded again, and says why" "$( rigHolds "$rigScenarioDir/out" 'ESCALATION-NONE ask-fwd | ' ):$( rigHolds "$rigScenarioDir/out" 'ESCALATED' ):$( rigPosts )" yes:no:0
rigAssert "the ask at the top has nowhere higher, and says why"    "$( rigHolds "$rigScenarioDir/out" 'ESCALATION-NONE ask-top | ' )" yes
rigAssert "each says it once, and the record keeps the epoch"      "$( LC_ALL=C grep -c '^ESCALATION-NONE ' "$rigScenarioDir/out" ):$( rigField ask-fwd escalation-none | LC_ALL=C grep -c -E '^[0-9]+$' ):$( rigField ask-top escalation-none | LC_ALL=C grep -c -E '^[0-9]+$' ):$( rigField ask-member escalation-none | LC_ALL=C grep -c -E '^[0-9]+$' )" 3:1:1:1
rigRemind again
rigAssert "the next run does not say it again"             "$( rigHolds "$rigScenarioDir/again" 'ESCALATION-NONE' ):$( rigPosts )" no:0

echo "-- 5d: a forward the operation refuses is final: said once, never tried again --"
rigStart escalate-refused
: > "$rigScenarioDir/post-refuse"
rigAsk ask-refused $(( 5 * 3600 )) magic-coordinator "$rigStamped""reassessed-at: $(( rigNow - 3 * 3600 ))\nreminder-short: $(( rigNow - 2 * 3600 - 600 ))\nreminders: 2\n"
rigRemind out
rigAssert "it is not forwarded, and says what the forward said" "$( rigHolds "$rigScenarioDir/out" 'ESCALATION-NONE ask-refused | the forward could not be posted' ):$( rigHolds "$rigScenarioDir/out" 'ESCALATED' ):$( rigField ask-refused forward-ts )" yes:no:
rigAssert "and the record keeps that it was said" "$( rigField ask-refused escalation-none | LC_ALL=C grep -c -E '^[0-9]+$' )" 1
rm -f "$rigScenarioDir/post-refuse"
rigRemind again
rigAssert "the next run does not try again, nor say it again" "$( rigHolds "$rigScenarioDir/again" 'ESCALAT' ):$( rigPosts )" no:0

echo "-- 7: a change to a question reminded once is its reassessment: both stamps land, and no REASSESS line or short reminder follows --"
rigStart revised
rigAsk ask-rev $(( 3600 )) human-owner "$rigStamped"
rigAsk ask-rev-plain $(( 10 * 60 )) human-owner
rigRemind before
rigAssert "control, before the change: no stamp, and the ask is told to reassess" "$( rigField ask-rev reassessed-at ):$( rigField ask-rev reminder-short ):$( rigHolds "$rigScenarioDir/before" "$( rigStillLine ask-rev )" )" "::yes"
printf '# ❓ Question\n\nMay the rig keep report ask-rev, changed?\n' | rigOp rev1 "$rigTool" --intern-op-pending-reply-revise ask-rev --revision-ts "$( rigTsOf 60 )" --revised-by "$rigMember"
rigAssert "the change is recorded"                         "$rigRc:$( sed -n 1p "$rigScenarioDir/rev1" )" "0:REVISED ask-rev 1"
printf '# ❓ Question\n\nMay the rig keep report ask-rev-plain, changed?\n' | rigOp rev2 "$rigTool" --intern-op-pending-reply-revise ask-rev-plain --revision-ts "$( rigTsOf 60 )" --revised-by "$rigMember"
rigAssert "the ask not reminded yet is changed too"        "$rigRc:$( sed -n 1p "$rigScenarioDir/rev2" )" "0:REVISED ask-rev-plain 1"
rigAssert "the reminded ask holds both stamps, as digits"  "$( rigField ask-rev reassessed-at | LC_ALL=C grep -c -E '^[0-9]+$' ):$( rigField ask-rev reminder-short | LC_ALL=C grep -c -E '^[0-9]+$' )" "1:1"
rigAssert "the one not reminded holds neither"             "$( rigField ask-rev-plain reassessed-at )$( rigField ask-rev-plain reminder-short )" ""
rigRemind after
rigAssert "no REASSESS line for the changed ask, no reminder, no post" "$( rigHolds "$rigScenarioDir/after" 'REASSESS ask-rev ' ):$( rigHolds "$rigScenarioDir/after" 'REMINDED ' ):$( rigPosts )" no:no:0

echo "-- 6: the prefixed stub is the same operation --"
rigStart stub
rigAsk ask-stub-a $(( 40 * 60 )) human-owner "$rigStamped"
rigAsk ask-stub-b $(( 40 * 60 )) human-owner "$rigStamped"
rigOp direct "$rigQuestions" --reassess-pending-reply --team-member "$rigMember" ask-stub-a --still-current
rigDirectRc="$rigRc"
rigOp viastub "$rigTool" --member-pending-reply-reassess --team-member "$rigMember" ask-stub-b --still-current
rigAssert "the stub gives the same status and line"        "$rigDirectRc:$rigRc:$( sed -n 's/ask-stub-a/ID/p' "$rigScenarioDir/direct" ):$( sed -n 's/ask-stub-b/ID/p' "$rigScenarioDir/viastub" )" "0:0:REASSESSED: ID still current:REASSESSED: ID still current"
rigAssert "and the same stamp on its record"               "$( [ -n "$( rigField ask-stub-a reassessed-at )" ] && printf yes ):$( [ -n "$( rigField ask-stub-b reassessed-at )" ] && printf yes )" yes:yes
rigOp stubbad "$rigTool" --member-pending-reply-reassess --team-member "$rigMember" ask-stub-nobody --still-current
rigAssert "and the same refusal"                           "$( [ "$rigRc" -ne 0 ] && printf refused ):$( rigErrors stubbad.err )" refused:1

rigAssert "the fake curl logs a real host as url:, so the count below can fail" "$( RIG_CURL_LOG="$rigTmp/control.log" RIG_SCENARIO="" "$rigTmp/bin/curl" https://control.invalid < /dev/null > /dev/null ; grep -c '^url:' "$rigTmp/control.log" || : )" 1
rigAssert "no request left for a real host"                "$( cat "$rigTmp"/*/curl.log 2>/dev/null | grep -c '^url:' || : )" 0

PATH="$rigSavedPath"
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PENDING REPLY REASSESS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PENDING_REPLY_REASSESS: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
