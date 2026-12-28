#!/usr/bin/env bash
## Behavioural check on the kept inquiry-routing recency lookup: after a recent inbox
## note from a member, the first inquiry warms the lookup and a later inquiry to the
## same member routes without walking the sender's inbox. Every call is a real
## --upsert-inbox-inquiry through the dispatcher, against this rig's temp store only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsInboxRecentSenderLookupCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data" rigSkills="$rigTmp/skills"
mkdir -p "$rigTmp/ws/.local" "$rigTmp/home" "$rigTmp/bin" \
	"$rigSkills/rig-member" "$rigSkills/rig-target" "$rigSkills/magic-coordinator" || exit 1
rigFindReal="$( command -v find 2> /dev/null )" || rigRefuse "no find on PATH"
cat > "$rigTmp/bin/find" <<RIGFIND
#!/bin/sh
printf '%s\n' "\$*" >> "\$RIG_FIND_LOG"
exec "$rigFindReal" "\$@"
RIGFIND
chmod +x "$rigTmp/bin/find" || exit 1
: > "$rigTmp/find.calls"
rigPass=0 rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigOp(){ ## result file, op and arguments...
	local opOut="$1" ; shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigTmp/ws" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" ${RIG_AGENT:+MDAT_SPAWN_AGENT="$RIG_AGENT"} \
		RIG_TMP="$rigTmp" RIG_FN="$rigFn" RIG_FIND_LOG="$rigTmp/find.calls" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$HOME" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$opOut" 2>&1
	printf '%s' "$?" > "$opOut.rc"
}
rigFindsOnInbox(){ LC_ALL=C grep -c -F -- "$rigData/inboxes/rig-member" "$rigTmp/find.calls" 2> /dev/null || : ; }
rigInOwn(){ [ -f "$rigData/inboxes/$1/incoming/$2" ] && printf yes || printf no ; }

mkdir -p "$rigData/inboxes/rig-member/incoming" || exit 1
printf -- '---\ntype: note\nfrom: rig-target\n---\n\nrecent\n' \
	> "$rigData/inboxes/rig-member/incoming/note-20261228T0400Z-rig-recent.md" || exit 1
printf 'a self note, exercising the real inbox writer\n' | RIG_AGENT=rig-member rigOp "$rigTmp/note" \
	--upsert-inbox-note --team-member rig-member note-20261228T0400Z-rig-self.md
rigAssert "the recent note from rig-target is in rig-member's inbox" "$( rigInOwn rig-member note-20261228T0400Z-rig-recent.md )" yes
rigAssert "the real inbox writer left its recency stamp" "$( [ -f "$rigTmp/ws/.local/agents/inbox-recent-senders.rig-member.stamp" ] && printf yes || printf no )" yes

rigOne=inquiry-20261228T0401Z-rig-route-one.md
rigTwo=inquiry-20261228T0402Z-rig-route-two.md
printf 'a direct question\n' | RIG_AGENT=rig-member rigOp "$rigTmp/q1" \
	--upsert-inbox-inquiry rig-target "$rigOne"
rigAssert "the first inquiry to a recent sender succeeds" "$( cat "$rigTmp/q1.rc" )" 0
rigAssert "it is routed directly to rig-target's inbox" "$( rigInOwn rig-target "$rigOne" )" yes

## The first route may warm a kept lookup. The second must use it, not walk.
: > "$rigTmp/find.calls"
printf 'another direct question\n' | RIG_AGENT=rig-member rigOp "$rigTmp/q2" \
	--upsert-inbox-inquiry rig-target "$rigTwo"
rigAssert "the second inquiry to the recent sender succeeds" "$( cat "$rigTmp/q2.rc" )" 0
rigAssert "it is still routed directly to rig-target's inbox" "$( rigInOwn rig-target "$rigTwo" )" yes
rigAssert "the warm routing makes no find over the sender's inbox" "$( rigFindsOnInbox )" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ INBOX RECENT SENDER LOOKUP CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'INBOX_RECENT_SENDER_LOOKUP: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
