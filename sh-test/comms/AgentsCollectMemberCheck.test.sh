#!/usr/bin/env bash
## Behavioural check on whose inbox a collect reads (AgentsToolsCollectKnown and AgentsToolsCollectBlocks, sh-lib/comms/AgentsTools.Collect.decl.include).
## Held: a collect is one member's, so an empty member reads no inbox and never every member's; a named member reads its own notes only.
## Offline: two rig inboxes, each with one collected mail note written by the inbox's owner.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigInclude="$( grep -l '^AgentsToolsCollectKnown()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null | sed -n 1p )"
[ -n "$rigInclude" ] || rigRefuse "no include of the package defines AgentsToolsCollectKnown"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCollectMemberCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigData="$rigWs/.local/agents/team-data-root"
mkdir -p "$rigData" || rigRefuse "the rig could not be made"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

for rigMember in rig-one rig-two ; do
	rigOwnerInboxReady "$rigMember" || rigRefuse "the inbox of $rigMember could not be made"
done
printf -- '---\ntype: note\n---\n\nrig mail one\n' | rigOwnerInboxPut rig-one note-20261201T0000Z-email-u101.md || rigRefuse "the note of rig-one could not be written"
printf -- '---\ntype: note\n---\n\nrig mail two\n' | rigOwnerInboxPut rig-two note-20261201T0000Z-email-u202.md || rigRefuse "the note of rig-two could not be written"
rigCall(){ ## the snippet, run with the include loaded, in the rig's own data root
	MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MMDAPP="$rigWs" bash -c '. "$1" || exit 1 ; . "${1%.decl.include}Blocks.decl.include" || exit 1 ; '"$1" rig-collect "$rigInclude"
}

echo "-- control: a named member reads its own note, and only it --"
rigAssert "rig-one's collect knows its own mail id alone" "$( rigCall 'AgentsToolsCollectKnown mail rig-one' | LC_ALL=C tr -d ' \n' )" "101"
rigAssert "and its blocks count one note" "$( rigCall 'AgentsToolsCollectBlocks mail rig-one "" 10 rigBlocks rigTotal ; printf %s "$rigTotal"' )" "1"

echo "-- an empty member reads no inbox, never every member's --"
rigAssert "a collect with no member knows no mail id" "$( rigCall 'AgentsToolsCollectKnown mail ""' | LC_ALL=C tr -d ' \n' )" ""
rigAssert "and its blocks count none" "$( rigCall 'AgentsToolsCollectBlocks mail "" "" 10 rigBlocks rigTotal ; printf %s "$rigTotal"' )" "0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ COLLECT MEMBER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'COLLECT_MEMBER: OK (%d assertions, offline)\n' "$rigPassCount"
