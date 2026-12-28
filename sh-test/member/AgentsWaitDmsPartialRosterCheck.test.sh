#!/usr/bin/env bash
## Behavioural check on a Wait over dms: while one identity's conversation list keeps failing (sh-lib/wait/AgentsTools.MemberWaitDms.decl.include,
## AgentsTools.MemberWaitStore.exec.include).
## Holds:
##   1. the DMs of the listed identity are delivered, once: the next Wait does not wake on the same messages again
##   2. the list being partial, the dms pointer does not advance: once it lists whole, an older message of the unlisted conversation is returned
## Offline: a Slack-shaped fake curl first on PATH, and every tree is the rig's own. No request leaves the machine.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="rig-member"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitDmsPartialRosterCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws"
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigWs/.local/.agents" "$rigWs/.local/temp" \
	"$rigWs/.local/agents/sessions" "$rigWs/.local/agents/members" "$rigTmp/skills/$rigMember" "$rigTmp/data/board"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.armed.md"
## The bot identity's list fails until the file `whole` exists; each identity has one DM, the bot's one older than the user's.
cat > "$rigTmp/bin/curl" <<'EOF'
#!/usr/bin/env bash
## The form values come as name@file, so each is read in.
rigSent="$* $( cat )"
for rigWord in "$@" ; do case "$rigWord" in *@/*) rigSent="$rigSent ${rigWord%%@*}=$( cat "${rigWord#*@}" )" ;; esac ; done
case "$rigSent" in
	*api/auth.test*) printf '{"ok":true,"user_id":"URIGSELF1","user":"rig-self"}\n' ;;
	*api/users.info*) printf '{"ok":true,"user":{"id":"URIGOWNER","name":"rig-owner"}}\n' ;;
	*api/conversations.list*rig-bot-token*|*rig-bot-token*api/conversations.list*)
		if [ -f "${0%/bin/curl}/whole" ] ; then printf '{"ok":true,"channels":[{"id":"DRIGBOT001","is_im":true,"user":"URIGOWNER"}]}\n'
		else printf '{"ok":false,"error":"rig_list_down"}\n' ; fi ;;
	*api/conversations.list*) printf '{"ok":true,"channels":[{"id":"DRIGUSER01","is_im":true,"user":"URIGOWNER"}]}\n' ;;
	*api/conversations.history*channel=DRIGUSER01*) printf '{"ok":true,"messages":[{"ts":"1700000200.000001","user":"URIGOWNER","text":"rig newer listed message <@URIGSELF1>"}],"has_more":false}\n' ;;
	*api/conversations.history*channel=DRIGBOT001*) printf '{"ok":true,"messages":[{"ts":"1700000100.000001","user":"URIGOWNER","text":"rig older unlisted message <@URIGSELF1>"}],"has_more":false}\n' ;;
	*) printf '{"ok":false,"error":"rig_unhandled"}\n' ;;
esac
EOF
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH" ; export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-MEMBER\n' > "$rigWs/.local/.agents/$rigMember.agent.env"
printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember"
printf '%s=URIGSELF1=rig-self=Rig Self=rig-self\n' "$rigMember" > "$rigWs/.local/.agents/slack-mention-ids.cache"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
## One Wait of the session over its DMs; the kept check times and the kept roster go first, so every Wait lists and reads.
rigWait(){ ## result name, further words
	local rigName="$1" ; shift
	rm -f "$rigWs/.local/agents/sessions/rig-dms-partial/dms-roster.$rigMember" "$rigWs/.local/agents/sessions/rig-dms-partial/wait/"*probed*
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD -u MDAT_COMMS_CACHE_ONLY -u MDAT_COMMS_CACHE_PULLER \
		MDAT_WAIT_CACHE_ONLY=false MDAT_SLACK_THREAD_CACHE_SECONDS=0 MDAT_WAIT_REMIND=off MDAT_SLACK_READ_BOUND_SECONDS=5 HOME="$rigTmp/home" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		python3 -I -B "$rigTest/check-fixtures/rig-exec.py" --alarm 40 -- bash "$rigTool" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id rig-dms-partial \
		--wait-timeout 0 "$@" --wait-source "dms:$rigMember" ) > "$rigTmp/$rigName.out" 2> "$rigTmp/$rigName.err" < /dev/null || :
}
rigSeen(){ ## result name -- the result line, then whether the newer and the older message are in it
	printf '%s:%s:%s' "$( sed -n 's/^WAIT-RESULT: //p' "$rigTmp/$1.out" )" "$( grep -c -F 'rig newer listed' "$rigTmp/$1.out" )" "$( grep -c -F 'rig older unlisted' "$rigTmp/$1.out" )"
}

rigWait first --wait-since-utime 1700000000.000000
rigWait again
: > "$rigTmp/whole"
rigWait whole
rigAssert "the listed DM is delivered while the other list fails" "$( rigSeen first )" "RECEIVED:1:0"
rigAssert "the next Wait does not wake on the same messages again" "$( rigSeen again )" "TIMEOUT:0:0"
rigAssert "once listed whole, the older message of the unlisted DM is returned" "$( rigSeen whole | cut -d: -f1,3 )" "RECEIVED:1"

if [ "$rigFailCount" -ne 0 ] ; then
	for rigF in first again whole ; do printf '  == %s\n' "$rigF" ; head -c 900 "$rigTmp/$rigF.out" ; head -c 600 "$rigTmp/$rigF.err" ; done
	echo "⛔ WAIT DMS PARTIAL ROSTER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_DMS_PARTIAL_ROSTER: OK (%d assertions, offline)\n' "$rigPassCount"
