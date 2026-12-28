#!/usr/bin/env bash
## Behavioural check on a cache-only Wait over a thread the comms cache never held (AgentsTools.MemberWaitRound.decl.include):
## the thread is unread in that Wait and in the next one of the session, whose kept check time must not stand for a read.
## Holds:
##   1. cache-only, never pulled: both Waits name the thread in WAIT-NEVER-READ
##   2. control, read from the service: neither Wait names it, the second one checking it inside its TTL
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
rigTmp="$( rigTempDir AgentsWaitNeverPulledCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws"
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigWs/.local/.agents" "$rigWs/.local/temp" \
	"$rigWs/.local/agents/sessions" "$rigWs/.local/agents/members" "$rigTmp/skills/$rigMember" "$rigTmp/data/board"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.armed.md"
cat > "$rigTmp/bin/curl" <<'EOF'
#!/usr/bin/env bash
cat > /dev/null
case " $* " in
	*api/conversations.replies*) printf '{"ok":true,"messages":[{"ts":"1700000001.000101","user":"URIGSELF1","text":"the thread"}],"has_more":false}\n' ;;
	*api/auth.test*) printf '{"ok":true,"user_id":"URIGSELF1","user":"rig-self"}\n' ;;
	*api/users.info*) printf '{"ok":true,"user":{"id":"URIGOWNER","name":"rig-owner"}}\n' ;;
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
rigThread="slack:CRIGTHREAD01:1700000001.000101:conversation"
## One Wait of a session over the one thread; no poll interval is named, so the kept check times hold.
rigWait(){ ## result name, session, cache-only (true|false)
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD -u MDAT_COMMS_CACHE_ONLY -u MDAT_COMMS_CACHE_PULLER \
		MDAT_WAIT_CACHE_ONLY="$3" MDAT_WAIT_REMIND=off MDAT_SLACK_READ_BOUND_SECONDS=1 HOME="$rigTmp/home" \
		MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		python3 -I -B "$rigTest/check-fixtures/rig-exec.py" --alarm 40 -- bash "$rigTool" --wait-for-input --team-member "$rigMember" --wait-once --wait-session-id "$2" \
		--wait-timeout 1 --wait-since-utime 1700000001.000101 --wait-source "$rigThread" ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null || :
}
rigNamed(){ ## result name -- the result line, then whether the thread is named never read
	printf '%s:%s' "$( sed -n '1s/^WAIT-RESULT: //p' "$rigTmp/$1.out" )" "$( sed -n 's/^WAIT-NEVER-READ: //p' "$rigTmp/$1.out" | grep -c -F -- "[$rigThread]" )"
}

echo "-- 1. cache-only, a thread never pulled: unread in this Wait and in the next --"
rigWait missFirst rig-never-pulled-miss true
rigWait missNext rig-never-pulled-miss true
rigAssert "the first Wait names the thread never read" "$( rigNamed missFirst )" "TIMEOUT:1"
rigAssert "the next Wait of the session names it too" "$( rigNamed missNext )" "TIMEOUT:1"
echo "-- 2. control, the thread is read: no Wait names it --"
rigWait readFirst rig-never-pulled-read false
rigWait readNext rig-never-pulled-read false
rigAssert "the first Wait reads the thread" "$( rigNamed readFirst )" "TIMEOUT:0"
rigAssert "the next Wait, inside the thread's TTL, does not name it" "$( rigNamed readNext )" "TIMEOUT:0"

if [ "$rigFailCount" -ne 0 ] ; then
	for rigF in missFirst missNext readFirst readNext ; do printf '  == %s\n' "$rigF" ; head -c 700 "$rigTmp/$rigF.out" ; head -c 400 "$rigTmp/$rigF.err" ; done
	echo "⛔ WAIT NEVER PULLED CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_NEVER_PULLED: OK (%d assertions, offline)\n' "$rigPassCount"
