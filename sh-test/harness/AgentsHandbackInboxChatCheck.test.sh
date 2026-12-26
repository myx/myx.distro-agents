#!/usr/bin/env bash
## A handback that no chat takes goes to an inbox. It is kept in the run's own session chat too, which a caller that waits on the run reads
## (--apply-tool review). Through the real PostHandback tool, a fake curl that opens no socket, a run that reports to a member with no live session.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigHarness="$rigPackage/sh-lib/harness/AgentsUniversalHarness.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin: $rigHarness"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHandbackInboxChatCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/skills/rig-helper" "$rigTmp/skills/magic-coordinator" "$rigTmp/data" \
	"$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents/spawned/child-folder" "$rigTmp/ws/.local/agents/sessions/rig-review-session"
printf 'rig-helper\n' > "$rigTmp/skills/rig-helper/rig-helper.basic.md"
printf 'magic-coordinator\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.basic.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf -- '---\nspawn-id: rig-review-run\nsession-id: rig-review-session\nparent-spawn-id: none\nreports-to: magic-coordinator\nowner: rig-helper\n---\n' \
	> "$rigTmp/ws/.local/agents/spawned/child-folder/rig-review-run.spawn.md"
cp "$rigPackage/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing"
chmod +x "$rigTmp/bin/curl"
mkdir -p "$rigTmp/scenario"

( cd "$rigTmp/ws" && printf '{"outcome":"rig verdict body\\nVERDICT: PASS"}' | env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SESSION_THREAD \
	PATH="$rigTmp/bin:/usr/bin:/bin" RIG_SCENARIO="$rigTmp/scenario" RIG_CURL_LOG="$rigTmp/curl.log" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDAT_DATA_ROOT="$rigTmp/data" MDAT_SESSION_ID=rig-review-session MDAT_SPAWN_SESSION_ID=rig-review-run MDAT_SPAWN_AGENT=rig-helper MDAT_SKILLSET_ROOT="$rigTmp/skills" \
	bash "$rigHarness" --intern-tool PostHandback > "$rigTmp/tool.out" 2> "$rigTmp/tool.err" )

grep -q 'Sent to the inbox of' "$rigTmp/tool.out" || { cat "$rigTmp/tool.out" "$rigTmp/tool.err" >&2 ; rigRefuse "the handback did not go to an inbox, so the case is not reached" ; }
rigKept="$( env MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$1" ; AgentsToolsSessionChatLastBodyOf rig-review-session rig-helper' _ "$rigPackage/sh-lib/session/AgentsTools.SessionChat.decl.include" )"
case "$rigKept" in
	*'rig verdict body'*'VERDICT: PASS'*) printf 'HANDBACK_INBOX_CHAT: OK (2 assertions, offline)\n' ;;
	*) printf '  FAIL  the handback is read from the run’s chat\n        got:  %s\n' "${rigKept:-nothing}" ; echo "⛔ HANDBACK INBOX CHAT CHECK FAILED" >&2 ; exit 1 ;;
esac
