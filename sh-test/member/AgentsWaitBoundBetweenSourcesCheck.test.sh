#!/usr/bin/env bash
## Behavioural check on a bound inside a round (AgentsTools.MemberWait.include, "A ROUND READS EVERY SOURCE IT HOLDS").
## A bound decides when a wait RETURNS, never which sources its round reads (): a round reads every

## source it holds, an arrival found early included, and a probe that cannot finish inside the bound is handed to the task
## wrapper and named in WAIT-NEVER-READ. Held, with two Slack threads, the first of the round made slow by a fake curl that
## sleeps 3 s when it answers that thread's history (the call a wait's Slack probe makes), the second quick, both with news:
##   1. a bound of 1 s (under 2 s a probe is read in line, never handed to the task wrapper, so its time is its own) and a
##      first probe of 3 s that finds news: RECEIVED with both arrivals, the source after the slow
##      one read too, nothing named in WAIT-NEVER-READ, and the slow thread's history call took its 3 s, so the instrument ran
##   2. control, the probe quick: both sources arrive, nothing is named in WAIT-NEVER-READ
##   3. a zero bound reads every source once, slow probe or not: both arrive
##   4. a quiet round past the bound (no news in either thread) still reads the source after the slow one: nothing is named

## Offline: a Slack-shaped fake curl first on PATH, logging and answering every call; every tree is this rig's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitBoundBetweenSourcesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
## The fake Slack: every call is logged. A thread's history carries a message, unless the scenario has its `quiet` flag; the
## history of a thread whose name holds SLOW sleeps 3 s first where the scenario has its `slow` flag, and says in slow.took how
## many seconds that call took by its own clock, since the wall clock of a wait under load is noise.
cat > "$rigTmp/bin/curl" <<'EOF'
#!/usr/bin/env bash
set -u
cat > /dev/null
rigChannel=""
for rigArg in "$@" ; do
	case "$rigArg" in
		channel@*) rigChannel="$( cat "${rigArg#channel@}" 2> /dev/null )" ;;
		channel=*) rigChannel="${rigArg#channel=}" ;;
	esac
done
case " $* " in
	*api/auth.test*) printf '{"ok":true,"user_id":"URIGSELF1","user":"rig-self"}\n' ;;
	*api/conversations.info*) printf '{"ok":true,"channel":{"id":"%s","is_im":false,"is_mpim":false}}\n' "${rigChannel:-CRIG00001}" ;;
	*api/conversations.open*) printf '{"ok":true,"channel":{"id":"DRIGOWNER1"}}\n' ;;
	*api/conversations.history*)
		case "$rigChannel" in
			*SLOW*)
				rigBegan="$( date +%s )"
				[ ! -f "$RIG_SCENARIO/slow" ] || sleep 3
				printf '%s\n' $(( $( date +%s ) - rigBegan )) >> "$RIG_SCENARIO/slow.took"
			;;
		esac
		if [ -f "$RIG_SCENARIO/quiet" ] ; then
			printf '{"ok":true,"messages":[],"has_more":false}\n'
		else
			printf '{"ok":true,"messages":[{"ts":"%s.000101","user":"URIGOWNER","text":"RIG-NEWS"}],"has_more":false}\n' "$( date +%s )"
		fi
	;;
	*api/conversations.replies*) printf '{"ok":true,"messages":[],"has_more":false}\n' ;;
	*api/conversations.list*) printf '{"ok":true,"channels":[],"response_metadata":{"next_cursor":""}}\n' ;;
	*api/users.info*) printf '{"ok":true,"user":{"id":"URIGOWNER","name":"rig-owner"}}\n' ;;
	*api/search.messages*) printf '{"ok":true,"messages":{"total":0,"paging":{"count":100,"total":0,"page":1,"pages":1},"matches":[]}}\n' ;;
	*api/reactions.*) printf '{"ok":true}\n' ;;
	*) printf '{"ok":false,"error":"rig_unhandled"}\n' ;;
esac
EOF
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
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
rigWs="$rigTmp/ws" rigScenario="$rigTmp/scenario" rigMember="rig-member"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/members" "$rigWs/.local/agents/sessions" "$rigScenario" "$rigTmp/home" "$rigTmp/data/board" "$rigTmp/skills/$rigMember"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf 'rig\n' > "$rigTmp/skills/$rigMember/$rigMember.armed.md"
printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-MEMBER\n' > "$rigWs/.local/.agents/$rigMember.agent.env"
printf '%s=URIGSELF1=rig-self=Rig Self=rig-self\n' "$rigMember" > "$rigWs/.local/.agents/slack-mention-ids.cache"
## One Wait over the two Slack threads, the slow one first; the scenario flags are on where yes is given.
rigWait(){ ## result name, bound seconds, slow (yes or no), quiet (yes or no)
	local waitRc=0
	rm -f "$rigScenario/slow" "$rigScenario/quiet" "$rigScenario/slow.took"
	[ "$3" != yes ] || : > "$rigScenario/slow"
	[ "$4" != yes ] || : > "$rigScenario/quiet"
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_THREAD HOME="$rigTmp/home" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigScenario" MDAT_WAIT_REMIND=off MDAT_SLACK_THREAD_CACHE_SECONDS=0 \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigTool" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "rig-between-$1" --wait-source slack:CRIGAAASLOW01 --wait-source slack:CRIGZZZNEWS02 --wait-timeout "$2" --wait-poll-interval 1 ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null 4> /dev/null || waitRc=$?
	printf '%s' "$waitRc" > "$rigTmp/$1.rc"
}
rigResult(){ ## result name -- the outcome word of its WAIT-RESULT line, or none
	local resultWord
	resultWord="$( LC_ALL=C sed -n 's/^WAIT-RESULT: \([A-Z]*\).*/\1/p' "$rigTmp/$1.out" | head -1 )"
	printf '%s' "${resultWord:-none}"
}
rigNeverRead(){ ## result name -- the WAIT-NEVER-READ line, or none
	local neverLine
	neverLine="$( LC_ALL=C sed -n 's/^WAIT-NEVER-READ: //p' "$rigTmp/$1.out" | head -1 )"
	printf '%s' "${neverLine:-none}"
}

rigArrivals(){ ## result name -- the sources that arrived, in order, space separated
	LC_ALL=C sed -n 's/^# arrived on: //p' "$rigTmp/$1.out" | LC_ALL=C tr '\n' ' ' | LC_ALL=C sed 's/ $//'
}
echo "-- 1. a bound that passes in the first probe, which found something: the source after it is read too --"
rigWait w1 1 yes no
rigAssert "RECEIVED, ending 0, with both arrivals"                "$( rigResult w1 ):$( cat "$rigTmp/w1.rc" ):$( rigArrivals w1 )" "RECEIVED:0:slack:CRIGAAASLOW01 slack:CRIGZZZNEWS02"
rigAssert "nothing is named as never read"                        "$( rigNeverRead w1 )" "none"
rigAssert "the slow probe took its 3 s, so a slow probe was measured" "$( [ "$( LC_ALL=C sort -n "$rigScenario/slow.took" 2> /dev/null | tail -1 )" -ge 3 ] 2> /dev/null && printf slow || printf quick )" "slow"
echo "-- 2. control, the probe quick: both sources arrive --"
rigWait w2 1 no no
rigAssert "RECEIVED with both, nothing named as never read"       "$( rigResult w2 ):$( rigArrivals w2 ):$( rigNeverRead w2 )" "RECEIVED:slack:CRIGAAASLOW01 slack:CRIGZZZNEWS02:none"
echo "-- 3. a zero bound reads every source once, slow probe or not --"
rigWait w3 0 yes no
rigAssert "RECEIVED with both, nothing named as never read"       "$( rigResult w3 ):$( rigArrivals w3 ):$( rigNeverRead w3 )" "RECEIVED:slack:CRIGAAASLOW01 slack:CRIGZZZNEWS02:none"
echo "-- 4. a quiet round past the bound still reads the sources at its tail --"
rigWait w4 1 yes yes
rigAssert "TIMEOUT, nothing named as never read"                  "$( rigResult w4 ):$( rigNeverRead w4 )" "TIMEOUT:none"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT BOUND BETWEEN SOURCES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_BOUND_BETWEEN_SOURCES: OK (%d assertions, offline)\n' "$rigPassCount"