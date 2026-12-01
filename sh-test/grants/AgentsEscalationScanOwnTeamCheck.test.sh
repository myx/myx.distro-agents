#!/usr/bin/env bash
## Behavioural check of the permission escalation scan's reach (--intern-op-permission-escalation-input-scan): it lists the asks of its
## own workspace and of every known workspace that keeps the same team store, and never those of a workspace with a store of its own,
## which is another team's. The asks are opened by their own operation, the team store named by the settings operation. Offline.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin: $rigTool"
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsEscalationScanOwnTeamCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
mkdir -p "$rigTmp/home/.agents/magic-team" "$rigTmp/skills" "$rigTmp/bin" "$rigTmp/scenario" || rigRefuse "the rig folders could not be made"
for rigName in ws-a ws-b ws-c ws-d ; do
	mkdir -p "$rigTmp/$rigName/.local/agents/pending" "$rigTmp/$rigName/.local/.agents" || rigRefuse "the workspace $rigName could not be made"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/$rigName/.local/.agents/magic-team.agent.env"
done
## The machine knows the four workspaces, as the places registry of the rig's HOME lists them.
printf 'ws-b\t%s\nws-c\t%s\nws-d\t%s\n' "$rigTmp/ws-b" "$rigTmp/ws-c" "$rigTmp/ws-d" > "$rigTmp/home/.agents/magic-team/directories.registry"
## Nothing here should reach Slack; the Slack-shaped fake curl is first on PATH in case anything tries.
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
rigOp(){ ## workspace, team store, output name, op, arguments... (stdin passes through)
	local opWs="$1" opData="$2" opName="$3" ; shift 3
	( cd "$opWs" && env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID MDAT_WORKSPACE_MODE=team-rig PATH="$rigTmp/bin:$PATH" \
		RIG_SCENARIO="$rigTmp/scenario" RIG_CURL_LOG="$rigTmp/scenario/curl.log" HOME="$rigTmp/home" MMDAPP="$opWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" ${opData:+MDAT_DATA_ROOT="$opData"} bash "$rigTool" "$@" ) > "$rigTmp/$opName.out" 2> "$rigTmp/$opName.err" \
		|| rigRefuse "the $1 of $opName failed: $( cat "$rigTmp/$opName.err" )"
}
rigStoreA="$rigTmp/ws-a/.local/agents/team-data-root"
mkdir -p "$rigStoreA" "$rigTmp/ws-b/.local/agents/team-data-root" || rigRefuse "the team stores could not be made"
## ws-c keeps ws-a's team store, named by the settings operation.
rigOp "$rigTmp/ws-c" "" store-c --agents-config-option magic-coordinator --upsert TEAM_DATA_DIRECTORY "$rigStoreA"
## ws-d keeps it too, its path written with a closing slash.
rigOp "$rigTmp/ws-d" "" store-d --agents-config-option magic-coordinator --upsert TEAM_DATA_DIRECTORY "$rigStoreA/"
rigAskIn(){ ## workspace name: a permission ask addressed to the escalation routine, opened by its own operation; prints its id
	printf 'May the rig run write its report?\n' | rigOp "$rigTmp/$1" "" "ask-$1" --intern-op-pending-reply-open magic-tester --to magic-team \
		--address-to permission-escalation.routine --kind permission --session-id "rig-session-$1"
	head -1 "$rigTmp/ask-$1.out"
}
rigAskA="$( rigAskIn ws-a )" ; rigAskB="$( rigAskIn ws-b )" ; rigAskC="$( rigAskIn ws-c )" ; rigAskD="$( rigAskIn ws-d )"
[ -n "$rigAskA" ] && [ -n "$rigAskB" ] && [ -n "$rigAskC" ] && [ -n "$rigAskD" ] || rigRefuse "an ask was not opened"
rigOp "$rigTmp/ws-a" "$rigStoreA" scan --intern-op-permission-escalation-input-scan magic-coordinator
rigListed(){ ## pending id -- yes where the scan lists its ask
	case "$( cat "$rigTmp/scan.out" )" in *"## permission ask $1"*) printf yes ;; *) printf no ;; esac
}
rigAssert "control: the scan lists its own workspace's ask" "$( rigListed "$rigAskA" )" yes
rigAssert "it lists the ask of a workspace that keeps the same team store" "$( rigListed "$rigAskC" )" yes
rigAssert "and of one that names that store with a closing slash" "$( rigListed "$rigAskD" )" yes
rigAssert "it never lists the ask of a workspace with a store of its own" "$( rigListed "$rigAskB" )" no

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ ESCALATION SCAN OWN TEAM CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'ESCALATION_SCAN_OWN_TEAM: OK (%d assertions, offline)\n' "$rigPass"
