#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
##
## Behavioural check that the ingest's cut-off keeps its history read short of the page cap
## (task-20261124T1845Z-comms-reader-page-cap-never-drains).
## Held:
##   1. A folder holding a state and no pointer reads in ONE call, and the message after its floor is stored.
##   2. THE CONTROL: with neither a state nor a pointer the same fake pages into the cap and the pass fails. This arm stands for a
##      first-ever read, the one folder state no live machine carries today.
## Offline: a Slack-shaped fake curl of this check's own, first on PATH. It answers any history read carrying `oldest` with
## one last page, and any read without `oldest` with a further cursor, so a read with no cut-off is the one the cap stops.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
## A RIG INHERITS ITS RUNNER'S SESSION, and this check must read none of it.
for rigDrop in ${!MDAT_SPAWN_@} MDAT_SESSION_ID MDAT_SESSION_THREAD MDAT_CONVERSATION_THREADS MDAT_WAIT_REMIND harnessSessionId harnessAgent CLAUDE_CODE_SESSION_ID ; do
	unset "$rigDrop" 2> /dev/null || :
done
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCommsIngestPastCapCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigScn="$rigTmp/scn"
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigWs/.local/.agents" "$rigScn" "$rigTmp/skills/keeper-rig"
printf 'keeper-rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.basic.md"
printf 'SLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-RIG\n' > "$rigWs/.local/.agents/keeper-rig.agent.env"
## A Slack-shaped fake curl. Each form travels as `name@<file>`, the file holding the value, so the floor is read from the call.
cat > "$rigTmp/bin/curl" <<'FAKE'
#!/usr/bin/env bash
rigMethod="" rigChannel="" rigOldest="" rigValue=""
for rigArg in "$@" ; do
	case "$rigArg" in
		https://slack.com/api/*) rigMethod="${rigArg#https://slack.com/api/}" ; rigMethod="${rigMethod%%\?*}" ;;
	esac
done
for rigArg in "$@" ; do
	case "$rigArg" in
		*@*) rigForm="${rigArg%%@*}" rigFile="${rigArg#*@}" rigValue=""
			IFS= read -r rigValue 2> /dev/null < "$rigFile" || :
			case "$rigForm" in
				oldest) rigOldest="$rigValue" ;;
				channel) rigChannel="$rigValue" ;;
			esac
		;;
	esac
done
printf '%s %s %s\n' "$rigMethod" "${rigChannel:--}" "${rigOldest:--}" >> "$RIG_SCN/floors"
cat > /dev/null || exit 1
case "$rigMethod" in
	auth.test) printf '{"ok":true,"user_id":"URIGSELF1","bot_id":"BRIGBOT1"}\n' ;;
	conversations.info) printf '{"ok":true,"channel":{"id":"CRIG00001","is_im":false,"is_mpim":false}}\n' ;;
	conversations.history)
		if [ -n "$rigOldest" ] ; then
			printf '{"ok":true,"messages":[{"ts":"1796450000.000001","user":"URIGOTHER","text":"RIG-AFTER-FLOOR"}],"has_more":false,"response_metadata":{"next_cursor":""}}\n'
		else
			printf '{"ok":true,"messages":[{"ts":"1796450000.000001","user":"URIGOTHER","text":"RIG-AFTER-FLOOR"}],"has_more":true,"response_metadata":{"next_cursor":"rig-more"}}\n'
		fi
	;;
	conversations.replies) printf '{"ok":true,"messages":[],"has_more":false}\n' ;;
	conversations.list) printf '{"ok":true,"channels":[],"response_metadata":{"next_cursor":""}}\n' ;;
	*) printf '{"ok":false,"error":"rig_unhandled"}\n' ;;
esac
FAKE
chmod +x "$rigTmp/bin/curl"
[ "$( PATH="$rigTmp/bin:$PATH" command -v curl )" = "$rigTmp/bin/curl" ] || { echo "⛔ ERROR: the fake curl is not first on its PATH, so this check would issue real requests" >&2 ; exit 1 ; }
## THE SUBJECT IS FOUND BY ITS FUNCTION, never by a fixed folder: a moved or renamed include fails here instead of testing nothing.
rigInclude="$( grep -l '^AgentsToolsCommsIngestCommsIngestSlack()' "$rigOrigin"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -n "$rigInclude" ] && [ "$( printf '%s\n' "$rigInclude" | grep -c . )" = 1 ] || { echo "⛔ ERROR: exactly one include should define AgentsToolsCommsIngestCommsIngestSlack, found: ${rigInclude:-none}" >&2 ; exit 1 ; }
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One pass of the ingest, in its own workspace with its own fake Slack. It hands no folder: the ingest resolves the folder of
## that channel itself, so the folder the rig plants is the one it reads.
rigIngest(){
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		"MMDAPP=$rigWs" "MDLT_ORIGIN=$rigOrigin" "MDLT_OPTION=--run-from-path $rigOrigin" "MDAT_SKILLSET_ROOT=$rigTmp/skills" \
		"MDAT_DATA_ROOT=$rigScn/data" "RIG_SCN=$rigScn" "MDAT_SPAWN_AGENT=keeper-rig" "MDAT_COMMS_EVENT_ID_IDLE_SECONDS=3" \
		bash -c '. "$1" ; AgentsToolsCommsIngestCommsIngestSlack keeper-rig CRIG00001' _ "$rigInclude" ) > "$rigScn/ingest.out" 2> "$rigScn/ingest.err"
}
rigHistoryCalls(){
	awk '$1 == "conversations.history" { callCount++ ; } END { print callCount + 0 ; }' "$rigScn/floors" 2> /dev/null
}
rigReset(){
	rm -rf "$rigWs/.local/cache/comms/slack/slack-CRIG00001" ; mkdir -p "$rigWs/.local/cache/comms/slack/slack-CRIG00001" || return 1
	: > "$rigScn/floors"
}

echo "-- 1. a folder with a state and no pointer reads in one call, and what it read is stored --"
rigReset
rigOwnerCommsState keeper-rig false CRIG00001 - 'slack-conversation CRIG00001 keeper-rig false' || { echo "⛔ ERROR: the cache folder could not be seeded" >&2 ; exit 1 ; }
rigIngest ; rigRc=$?
rigAssert "the pass ran" "$rigRc" 0
rigAssert "it read the history once, not page after page" "$( rigHistoryCalls )" 1
rigAssert "and the message after its floor is in the store" "$( awk 'FNR == 1 { fileCount++ ; } END { print fileCount + 0 ; }' "$rigWs/.local/cache/comms/slack/slack-CRIG00001"/*/events.txt 2> /dev/null )" 1
rigAssert "no page cap was reached" "$( awk 'BEGIN { capCount = 0 ; } /page cap/ { capCount++ ; } END { print capCount + 0 ; }' "$rigScn/ingest.err" 2> /dev/null )" 0

echo "-- 2. control: a folder holding neither cut-off walks the same conversation into the page cap --"
rigReset
rigIngest ; rigRc=$?
rigAssert "the pass failed rather than reporting a short read" "$rigRc" 1
rigAssert "and the fake did page, so arm 1's single call means something" "$( [ "$( rigHistoryCalls )" -gt 1 ] && printf 1 || printf 0 )" 1
rigAssert "the cap is what stopped it" "$( awk 'BEGIN { capCount = 0 ; } /stopped at the page cap/ { capCount++ ; } END { print capCount + 0 ; }' "$rigScn/ingest.err" 2> /dev/null )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ COMMS INGEST PAST CAP CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'COMMS_INGEST_PAST_CAP: OK (%d assertions, offline)\n' "$rigPassCount"
