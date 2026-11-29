#!/usr/bin/env bash
## Behavioural check on --dismiss-owed-reply (sh-lib/member/AgentsTools.OpDismissOwedReply.include): an owed reply closed with a reason
## and no send. Held: 1. the line leaves the store and the reason is kept; 2. another owed line stays; 3. refused with no reason, and for
## an address the member does not owe. Red before the change: the operation does not exist.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsSession.fn.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOwedReplyDismissCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigStore="$rigWs/.local/agents/schedule/owed/keeper-rig"
mkdir -p "${rigStore%/*}" "$rigTmp/home" "$rigTmp/skills/keeper-rig" || exit 1
printf 'rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.basic.md"
printf '1794216500\tslack:C0RIG0001:1794216240.000100\tUPERSON1\tWhere does it go?\n1794216500\tslack:D0RIG0002:1794216420.000100\tUPERSON3\tcan you look?\n' > "$rigStore"
rigPassCount=0 rigFailCount=0
rigAssert(){ if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 )) ; else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 )) ; fi ; }
rigRun(){ rigRc=0 ; ( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_WORKSPACE_MODE=team-rig MDAT_SPAWN_AGENT=keeper-rig bash "$rigTool" --dismiss-owed-reply "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" || rigRc=$? ; }
rigRun slack:C0RIG0001:1794216240.000100 --reason "a commit notice, no answer owed"
rigAssert "1. dismissed: rc 0, the line gone, the reason kept" "$rigRc $( LC_ALL=C grep -c C0RIG0001 "$rigStore" ) $( LC_ALL=C grep -c 'a commit notice, no answer owed' "$rigStore.dismissed" 2> /dev/null )" "0 0 1"
rigAssert "2. the other owed line stays" "$( LC_ALL=C grep -c D0RIG0002 "$rigStore" )" 1
rigRun slack:D0RIG0002:1794216420.000100
rigAssert "3. refused with no reason, the line kept" "$rigRc $( LC_ALL=C grep -c D0RIG0002 "$rigStore" )" "1 1"
rigRun slack:C0RIG0009:1.000 --reason "none owed"
rigAssert "3. refused for an address not owed, naming it" "$rigRc $( LC_ALL=C grep -c 'owes no reply at slack:C0RIG0009:1.000' "$rigTmp/err" )" "1 1"
[ "$rigFailCount" = 0 ] || { echo "⛔ OWED REPLY DISMISS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1 ; }
printf 'OWED_REPLY_DISMISS: OK (%d assertions, offline)\n' "$rigPassCount"
