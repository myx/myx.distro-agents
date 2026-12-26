#!/usr/bin/env bash
## Behavioural check on the fan-out of a scoped tier ask, run rather than read, in a rig: a scoped ask goes to every contact that holds
## tier-owner at the scope, one top-level message in each of their own conversations, and to the configured owner always. Each owner's
## conversation is reached through the client-* member its record names (AgentsToolsCommsContactRoute), never by dropping the team label.
## A contact with no route, or with no Slack id to read its answer by, is left out and named. The record keeps one `holder:` line a thread: `<contact> <member> <conversation> <thread-ts> <account>`. Held:
##   1. a scope with two contact owners opens one ask whose record carries a holder line for each of them
##   2. each owner's message goes to that owner's resolved conversation, not the asking member's own team
##   3. the configured owner is always asked too, and a holder with no route or no Slack id is named and left out
##   4. an owner's word in its own thread settles the ask and writes the scope
## Offline: the fake curl answers every request, so nothing here reaches Slack.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigPackage/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" ] || rigRefuse "the fake curl fixture is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsTierAskOwnersCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data" rigBin="$rigTmp/bin"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigHome" "$rigData/contacts/persons" "$rigBin"
cp "$rigPackage/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigBin/curl" && chmod +x "$rigBin/curl" || rigRefuse "the fake curl could not be put in the rig"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_WORKSPACE_DOMAIN=ndms\nCLIENT_SLACK_BOT_TOKEN=rig-bot-token-CLIENT\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in keeper-x client-nrt magic-coordinator human-owner ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
printf 'CLIENT_SLACK_BOT_TOKEN=rig-bot-token-CLIENT\nSLACK_WORKSPACE_DOMAIN=nrt\n' > "$rigWs/.local/.agents/client-nrt.agent.env"
printf '%s\n' 'client-nrt 🔧 Rig Client rignrt' > "$rigWs/.local/agents/team-members-names.registry"
RIG_CURL_LOG="$rigTmp/curl.log" RIG_SCENARIO="$rigTmp"
export RIG_CURL_LOG RIG_SCENARIO
: > "$RIG_CURL_LOG"
rigRun(){ ## result prefix, tool, words... -- rc in rigRc
	local runOut="$1" runTool="$2" ; shift 2
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigBin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" RIG_CURL_LOG="$RIG_CURL_LOG" RIG_SCENARIO="$RIG_SCENARIO" \
		${rigAs:+MDAT_SPAWN_AGENT="$rigAs"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$@"' rig "$runTool" "$@" ) \
		> "$runOut.out" 2> "$runOut.err" < /dev/null
	rigRc=$?
}
rigContact(){ ## result prefix, words after --collect-contact
	local contactOut="$1" ; shift
	rigRun "$contactOut" "$rigTool" --collect-contact "$@"
}
rigHas(){ ## fixed text, file -- how many lines of the file hold it
	grep -c -F -- "$1" "$2" 2> /dev/null || :
}
rigCount(){ ## regex, file -- how many lines match it
	grep -c -E -- "$1" "$2" 2> /dev/null || :
}
rigPosts(){ ## -- how many messages the fake Slack was asked to post
	grep -c '^chat.postMessage$' "$RIG_CURL_LOG" 2> /dev/null || :
}
## The owners are seeded through the store's own writer (--collect-contact), run as the human-owner console, so the
## records take the writer's normalised form and its coordinate validation.
rigAs=""
rigContact "$rigTmp/seed-own1" --id own1 --tier tier-admin --slack nrt:UAAA00011 --slack-conversation nrt:DAAA00011 --reached-by client-nrt
rigContact "$rigTmp/seed-own1s" --id own1 --scope-tier farm=tier-owner --reached-by client-nrt
rigContact "$rigTmp/seed-own2" --id own2 --tier tier-client --slack nrt:UAAA00022 --slack-conversation nrt:DAAA00022 --reached-by client-nrt
rigContact "$rigTmp/seed-own2s" --id own2 --scope-tier farm=tier-owner --reached-by client-nrt
rigContact "$rigTmp/seed-own3" --id own3 --name "Own Three" --tier tier-owner --reached-by client-nrt
rigContact "$rigTmp/seed-own3s" --id own3 --scope-tier farm=tier-owner --reached-by client-nrt
rigContact "$rigTmp/seed-own4" --id own4 --tier tier-client --slack-conversation nrt:DAAA00044 --reached-by client-nrt
rigContact "$rigTmp/seed-own4s" --id own4 --scope-tier farm=tier-owner --reached-by client-nrt
rigContact "$rigTmp/seed-tgt" --id tgt --name "Target" --tier tier-contact --reached-by client-nrt
rigAs=""

echo "-- 1. a scope with two contact owners opens one ask with a holder line each --"
rigAs=client-nrt
rigContact "$rigTmp/sc1" --id tgt --scope-tier farm=tier-client
rigAssert "the scope call asks, and writes no tier" "$rigRc" "1"
rigAsk="$( sed -n $'s/^ASKED\t//p' "$rigTmp/sc1.out" | LC_ALL=C cut -f3 )"
cp "$rigWs/.local/questions/$rigAsk.md" "$rigTmp/record" 2> /dev/null || :
rigAssert "the record carries a holder line for own1 and own2" "$( rigCount '^holder: own1 ' "$rigTmp/record" ) $( rigCount '^holder: own2 ' "$rigTmp/record" )" "1 1"
rigAssert "each holder line carries the member, the conversation the post landed in, the ts and the account" "$( rigCount '^holder: own1 client-nrt client:CRIG00001 [0-9.]+ UAAA00011$' "$rigTmp/record" ) $( rigCount '^holder: own2 client-nrt client:CRIG00001 [0-9.]+ UAAA00022$' "$rigTmp/record" )" "1 1"
rigAssert "the record carries no holder line for the contact with no conversation" "$( rigCount '^holder: own3 ' "$rigTmp/record" )" "0"

echo "-- 2. each owner's message goes to that owner's resolved conversation --"
rigAssert "own1 and own2 each got one message in their own conversation" "$( cat "$RIG_SCENARIO"/post.* 2> /dev/null | grep -c '"channel":"UAAA00011"' ) $( cat "$RIG_SCENARIO"/post.* 2> /dev/null | grep -c '"channel":"UAAA00022"' )" "1 1"

echo "-- 3. the configured owner is always asked too --"
rigAssert "the configured owner's conversation is asked too" "$( cat "$RIG_SCENARIO"/post.* 2> /dev/null | grep -c '"channel":"URIGOWNER"' )" "1"
rigAssert "three asks in all: the two owners and the configured owner" "$( rigPosts )" "3"
rigAssert "a holder with no conversation is named and left out" "$( rigHas 'names no address to ask it by' "$rigTmp/sc1.err" )" "1"
rigAssert "a holder with no Slack id is named and left out, with no holder line" "$( rigHas 'records no Slack id to read its answer by' "$rigTmp/sc1.err" ) $( rigCount '^holder: own4 ' "$rigTmp/record" )" "1 0"

echo "-- 4. an owner's word in its own thread settles the ask --"
rigOwnTs="$( sed -n 's/^holder: own2 [^ ]* [^ ]* \([^ ]*\) .*/\1/p' "$rigTmp/record" )"
rigOneTs="$( sed -n 's/^holder: own1 [^ ]* [^ ]* \([^ ]*\) .*/\1/p' "$rigTmp/record" )"
## own1 stands first in the record and answers later than own2, both in one poll: the earlier answer is the ruling.
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"Set the tier of the contact tgt for the scope farm?"},{"ts":"1700000800.000001","user":"UAAA00011","text":"tier-admin","thread_ts":"%s"}]}' "$rigOneTs" "$rigOneTs" > "$RIG_SCENARIO/replies.$rigOneTs.json"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGBOT01","text":"Set the tier of the contact tgt for the scope farm?"},{"ts":"1700000700.000001","user":"UAAA00022","text":"tier-client","thread_ts":"%s"}]}' "$rigOwnTs" "$rigOwnTs" > "$RIG_SCENARIO/replies.$rigOwnTs.json"
rigAs=""
rigRun "$rigTmp/v1" "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-pending-reply-collect --ended
rigAssert "own2's word in its own thread settles the ask and writes the scope" "$rigRc $( sed -n 's/^scope-tiers: //p' "$rigData/contacts/persons/tgt.md" )" "0 farm=tier-client"
rigClosed="$( grep -rl "^request-scope: farm" "$rigWs/.local/questions" "$rigWs/.local/agents/pending" 2> /dev/null | head -n 1 )"
rigAssert "the earlier of two owners in one poll is named as the one who answered" "$( sed -n 's/^answered-by: //p' "$rigClosed" )" "own2"
rigAssert "the record keeps each holder answer the poll saw, one line each, with its time" "$( rigCount '^holder-answer: own1 tier-admin [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9:]{5} [+-][0-9]{4}$' "$rigClosed" ) $( rigCount '^holder-answer: own2 tier-client [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9:]{5} [+-][0-9]{4}$' "$rigClosed" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ CONTACTS TIER ASK OWNERS CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'CONTACTS_TIER_ASK_OWNERS: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
