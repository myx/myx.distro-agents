#!/usr/bin/env bash
## Behavioural check on where the authority sweep tells a person what to reply (AgentsToolsAuthorityRequestTell): an ask of
## the human-owner is answered in his own direct conversation, so a tell for it is posted there and nowhere else; an ask
## that stands in any other conversation, a client's channel among them, gets no tell posted into that conversation.
## Held, with the send replaced by a recorder:
##   1. an ask of the human-owner in a channel conversation: nothing is sent, and the record keeps no told stamp
##   2. an ask of the human-owner in his direct conversation, named by its D id or by his U id: the tell is sent there, once
##   3. control: an ask of a member in a team channel is told as before
##   and the tell's words name no permission answer, so a readback is not told to reply allow-once
## Offline: the send is a recorder script given as BASH; no network is reached.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigInclude="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.Authority.include"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "not found: $rigInclude"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsAuthorityTellPlaceCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/ws/.local" || rigRefuse "could not create the rig workspace"
## The recorder: every send the tell makes lands as one line naming its target.
printf '#!/bin/sh\nprintf "%%s\\n" "$4" >> "%s/sends"\ncat >> "%s/sent-text"\n' "$rigTmp" "$rigTmp" > "$rigTmp/recorder"
chmod +x "$rigTmp/recorder"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRecord(){ ## file, channel, address-to
	printf -- '---\nstatus: reply-pending\nowner: magic-coordinator\nkind: readback\naddress-to: %s\nchannel: %s\nthread-ts: 1796038388.839819\nquestion-ts: 1796056160.386809\n---\n' "$3" "$2" > "$1"
}
rigTell(){ ## record file -- one tell, with the recorder as the send
	: > "$rigTmp/sends" ; : > "$rigTmp/sent-text"
	( cd "$rigTmp/ws" && MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$1" || exit 1 ; BASH="$2" ; AgentsToolsAuthorityRequestTell "$3" unclear 1796294586.108349' rig "$rigInclude" "$rigTmp/recorder" "$1" ) > "$rigTmp/tell.out" 2>&1
}
rigSends(){ LC_ALL=C grep -c . "$rigTmp/sends" 2> /dev/null || : ; }
rigTold(){ LC_ALL=C sed -n 's/^told-unclear: //p' "$1" ; }

echo "-- 1. an ask of the human-owner in a channel conversation --"
rigRecord "$rigTmp/r1.md" C0C4DLJJ4F7 human-owner
rigTell "$rigTmp/r1.md"
rigAssert "nothing is sent into that conversation"           "$( rigSends )" "0"
rigAssert "and the record keeps no told stamp"               "$( rigTold "$rigTmp/r1.md" )" ""

echo "-- 2. an ask of the human-owner in his direct conversation --"
rigRecord "$rigTmp/r2.md" D0C4XUKBBQE human-owner
rigTell "$rigTmp/r2.md"
rigAssert "the tell is sent there, once"                     "$( rigSends ):$( LC_ALL=C head -1 "$rigTmp/sends" )" "1:D0C4XUKBBQE:1796038388.839819"
rigAssert "and a readback is told with no permission answer" "$( LC_ALL=C grep -c -E 'allow-once|allow-session' "$rigTmp/sent-text" || : )" "0"

echo "-- 2b. an ask of the human-owner in his direct conversation named by his user id --"
rigRecord "$rigTmp/r2b.md" URIGOWNER human-owner
rigTell "$rigTmp/r2b.md"
rigAssert "the tell is sent there, once"                     "$( rigSends ):$( LC_ALL=C head -1 "$rigTmp/sends" )" "1:URIGOWNER:1796038388.839819"

echo "-- 3. control: an ask of a member in a team channel --"
rigRecord "$rigTmp/r3.md" C0BJ49W7ZCM magic-coordinator
rigTell "$rigTmp/r3.md"
rigAssert "it is told as before"                             "$( rigSends ):$( LC_ALL=C head -1 "$rigTmp/sends" )" "1:C0BJ49W7ZCM:1796038388.839819"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ AUTHORITY TELL PLACE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'AUTHORITY_TELL_PLACE: OK (%d assertions, offline)\n' "$rigPassCount"
