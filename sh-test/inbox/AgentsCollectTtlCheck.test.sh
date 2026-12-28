#!/usr/bin/env bash
## Behavioural check on the gap of a collected source (AgentsToolsCollectOne, sh-lib/comms/AgentsTools.Collect.decl.include), at unit level: the
## decision function is called directly, in a child bash with the include loaded, with a fake reader for each source and a state folder of this
## check's own. No thread pass, no operation, no curl, no mailbox, no rig distro.
## Held:
##   A. a source obeys its gap on every outcome: a failed read is not read again inside the gap, for Trello and for mail; a failure keeps the
##      last success time and sets the time of the try; a source read after its gap, or forced, is read; a source that succeeded is not read
##      again inside its gap
##   B. a Trello credential that Trello refuses is a state: one failed line, then a wait of 600 s that doubles up to 21600 s, no read before it
##      ends unless forced, a good read clears it, any other failure sets none of it, and the credential is in no line and no file
## Offline: every tree is this rig's own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigInclude="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.Collect.decl.include"
[ -f "$rigInclude" ] || rigRefuse "the collect include is not at the origin: $rigInclude"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCollectTtlCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigFix="$rigTmp/fix" ; rigState="$rigWs/.local/agents/collect"
mkdir -p "$rigState" "$rigWs/.local/temp" "$rigFix" "$rigTmp/data" || rigRefuse "the rig could not be made"
rigSecret="rig-trello-token-SECRET-0001"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## What the child bash defines after the include: the lock, the reader of the Trello notifications and the mail collector. Each read is one
## line in a file of $FIX_DIR. A mode file says what the next read does: `ok` (the default), `down` (a failure that is no refusal) or, for
## Trello, `refused` (rc 22, `error: 401` and the line `TRELLO_HTTP_STATUS=401` on the reader's standard error, with the credential in the text) or
## `nomarker` (rc 22 and `error: 401` but no status line).
cat > "$rigTmp/stubs.include" <<'RIGSTUBS'
AgentsToolsLocalLock(){ :; }
AgentsToolsLocalLockTakeInto(){ printf -v "$1" '%s' "$MMDAPP/.local/rig-lock" ; }
AgentsToolsLocalLockGive(){ :; }
AgentsToolsMemberCommsTrello(){ ## member
	printf 'read\n' >> "$FIX_DIR/trello.reads"
	case "$( cat "$FIX_DIR/trello.mode" 2> /dev/null )" in
		refused) echo "curl: (22) The requested URL returned error: 401 token=$RIG_SECRET" >&2 ; echo "TRELLO_HTTP_STATUS=401" >&2 ; return 22 ;;
		nomarker) echo "curl: (22) The requested URL returned error: 401" >&2 ; return 22 ;;
		forbidden) echo "curl: (22) The requested URL returned error: 403" >&2 ; echo "TRELLO_HTTP_STATUS=403" >&2 ; return 22 ;;
		reworded) echo "curl: (22) The server refused the request" >&2 ; echo "TRELLO_HTTP_STATUS=401" >&2 ; return 22 ;;
		textonly) echo "curl: (22) The requested URL returned error: 401" >&2 ; echo "TRELLO_HTTP_STATUS=500" >&2 ; return 22 ;;
		down) echo "curl: (7) could not connect" >&2 ; return 7 ;;
		*) printf '[]\n' ;;
	esac
}
AgentsToolsCollectMail(){ ## member, since
	printf 'read\n' >> "$FIX_DIR/mail.reads"
	agentsCollectNew=0
	case "$( cat "$FIX_DIR/mail.mode" 2> /dev/null )" in
		down) agentsCollectWhy="the rig mailbox is down" ; return 1 ;;
	esac
	return 0
}
RIGSTUBS

rigCall(){ ## snippet -- run in a child bash with the include and the stubs loaded, its standard output in $rigTmp/out
	MDLT_ORIGIN="$MDLT_ORIGIN" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigTmp/data" FIX_DIR="$rigFix" RIG_SECRET="$rigSecret" MDAT_COLLECT_LOCK_TRIES=1 \
		bash -c '. "$1" || exit 1 ; . "${1%.decl.include}StaleReport.decl.include" || exit 1 ; . "$2" || exit 1 ; agentsCollectDefer=yes ; '"$1" rig-collect "$rigInclude" "$rigTmp/stubs.include" > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigMode(){ ## kind, mode -- what the next reads of that source do
	printf '%s\n' "$2" > "$rigFix/$1.mode"
}
rigRc="" rigLine=""
rigCollect(){ ## kind, member, force -- one call of the decision function: its status in rigRc, its line in rigLine
	rigCall "AgentsToolsCollectOne $1 $2 ${3:-no} \"\" yes ; echo \"RC=\$?\" ; echo \"LINE=\$agentsCollectLine\""
	rigRc="$( sed -n 's/^RC=//p' "$rigTmp/out" )" ; rigLine="$( sed -n 's/^LINE=//p' "$rigTmp/out" )"
}
rigReads(){ ## kind -- the reads made so far
	if [ -f "$rigFix/$1.reads" ] ; then wc -l < "$rigFix/$1.reads" | LC_ALL=C tr -d '[:space:]' ; else printf 0 ; fi
}
rigKey(){ ## kind, member, key -- the value of a key of a source's state
	awk -v wantKey="$3" '$1 == wantKey { sub( /^[^ ]+ ?/, "" ) ; print ; exit ; }' "$rigState/$1.$2.state" 2> /dev/null
}
rigNum(){ ## kind, member, key -- the value of a key as a number, 0 for none
	local numValue="$( rigKey "$1" "$2" "$3" )"
	printf '%s' "${numValue:-0}"
}
rigSet(){ ## kind, member, key, value -- a key of a source's state set by the include's own function
	rigCall "AgentsToolsCollectStateSet $1 $2 $3 $4"
}
rigAge(){ ## kind, member, seconds -- the last success and the last try of a source moved back from now
	local ageStamp=$(( $( date +%s ) - $3 ))
	rigCall "AgentsToolsCollectStateSet $1 $2 checked-at $ageStamp tried-at $ageStamp"
}
rigFresh(){ ## kind -- a clean start: no reads counted, no mode
	rm -f "$rigFix/$1.reads" "$rigFix/$1.mode"
}

echo "-- A0. a key set in the state of a source is read back --"
rigFresh trello
rigSet trello rig-a0 checked-at 12345
rigAssert "the reader of the include gives the value that was set" "$( rigCall 'AgentsToolsCollect trello rig-a0 checked-at' ; cat "$rigTmp/out" )" "12345"
rigAssert "and the state file is named <kind>.<member>.state" "$( ls "$rigState" | LC_ALL=C tr '\n' ' ' )" "trello.rig-a0.state "

echo "-- A1. a Trello source that fails is read once inside its gap, however often it is called --"
rigFresh trello ; rigMode trello down
rigCollect trello rig-a1 ; rigFirst="$rigRc" ; rigCollect trello rig-a1 ; rigSecond="$rigRc" ; rigSecondLine="$rigLine" ; rigCollect trello rig-a1 ; rigThird="$rigRc"
rigAssert "three calls with no force read the source once" "$( rigReads trello )" "1"
rigAssert "the first call fails with 3, the next two are inside the gap and return 0" "$rigFirst:$rigSecond:$rigThird" "3:0:0"
case "$rigSecondLine" in *": fresh ("*) rigAssert "the second call says the source is fresh" fresh fresh ;; *) rigAssert "the second call says the source is fresh" "$rigSecondLine" "collect: trello:rig-a1: fresh (...)" ;; esac

echo "-- A2. the same for a mail source --"
rigFresh mail ; rigMode mail down
rigCollect mail rig-a2 ; rigCollect mail rig-a2 ; rigCollect mail rig-a2
rigAssert "three calls with no force read the mailbox once" "$( rigReads mail )" "1"

echo "-- A3. a failure keeps the last success time and sets the time of the try --"
rigFresh trello ; rigMode trello ok
rigCollect trello rig-a3
rigAge trello rig-a3 400
rigOldChecked="$( rigKey trello rig-a3 checked-at )"
rigMode trello down
rigCollect trello rig-a3
rigAssert "the state says the read failed" "$( rigKey trello rig-a3 result )" "failed"
rigAssert "the last success time is the old one" "$( rigKey trello rig-a3 checked-at )" "$rigOldChecked"
rigAssert "the time of the try is the time of the call" "$( [ "$( rigNum trello rig-a3 tried-at )" -ge "$(( $( date +%s ) - 5 ))" ] && echo now || echo old )" "now"

echo "-- A4. a source past its gap is read, and a forced call is read at once --"
rigFresh trello ; rigMode trello down
rigCollect trello rig-a4
rigAge trello rig-a4 400
rigCollect trello rig-a4
rigAssert "a failed source whose gap has passed is read again" "$( rigReads trello )" "2"
rigCollect trello rig-a4 yes
rigAssert "a forced call reads inside the gap" "$( rigReads trello )" "3"

echo "-- A5. a source that succeeded is not read again inside its gap --"
rigFresh trello ; rigMode trello ok
rigCollect trello rig-a5 ; rigFirst="$rigRc" ; rigCollect trello rig-a5
rigAssert "one read, and both calls return 0" "$( rigReads trello ):$rigFirst:$rigRc" "1:0:0"

echo "-- B1. a refused credential is one failed line and a wait --"
rigFresh trello ; rigMode trello refused
rigCollect trello rig-b1
rigAssert "the first call fails with 3 and says why, once" "$rigRc:$rigLine" "3:collect: trello:rig-b1: failed -- Trello refused the credential (HTTP 401), so the member's TRELLO_KEY or TRELLO_TOKEN is expired or wrong"
rigAssert "the state holds auth bad and a first wait of 600" "$( rigKey trello rig-b1 auth ):$( rigKey trello rig-b1 wait )" "bad:600"
rigAssert "the retry time is about 600 s from now" "$( [ "$( rigNum trello rig-b1 retry-at )" -ge "$(( $( date +%s ) + 590 ))" ] && [ "$( rigNum trello rig-b1 retry-at )" -le "$(( $( date +%s ) + 610 ))" ] && echo ok || echo off )" "ok"
rigAssert "a pass backs off a source whose retry time is ahead" "$( rigCall 'AgentsToolsCollectBackoff trello rig-b1 ; echo "RC=$?"' ; sed -n 's/^RC=//p' "$rigTmp/out" )" "0"

echo "-- B2. before the retry time no read is made, though the gap has passed --"
rigAge trello rig-b1 500
rigCollect trello rig-b1
rigAssert "no read, status 0, and the line says the credential is refused" "$( rigReads trello ):$rigRc:${rigLine%%next try in*}" "1:0:collect: trello:rig-b1: fresh (credential refused, "

echo "-- B3. a forced read that is refused again doubles the wait, and the wait stops at 21600 --"
rigCollect trello rig-b1 yes
rigAssert "a read is made, status 0, the line says still refused, the wait is 1200" "$( rigReads trello ):$rigRc:${rigLine%%next try in*}:$( rigKey trello rig-b1 wait )" "2:0:collect: trello:rig-b1: fresh (credential still refused, :1200"
rigSet trello rig-b1 wait 20000
rigCollect trello rig-b1 yes
rigAssert "a wait past the cap is held at 21600" "$( rigKey trello rig-b1 wait )" "21600"

echo "-- B4. a good read after the retry time clears the state --"
rigMode trello ok
rigSet trello rig-b1 retry-at 1
rigAge trello rig-b1 500
rigCollect trello rig-b1
rigAssert "the source is read, status 0, and no auth, wait or retry time stays" "$rigRc:$( rigKey trello rig-b1 auth )$( rigKey trello rig-b1 wait )$( rigKey trello rig-b1 retry-at ):$( rigKey trello rig-b1 result )" "0::ok"

echo "-- B5. a failure that is no refusal sets none of it --"
rigFresh trello ; rigMode trello down
rigCollect trello rig-b5
rigAssert "status 3, the reader's own text, no auth, no wait, no retry time" "$rigRc:${rigLine#*failed -- }:$( rigKey trello rig-b5 auth )$( rigKey trello rig-b5 wait )$( rigKey trello rig-b5 retry-at )" "3:the unread notifications could not be read (rc 7):"

echo "-- B7. a first refusal after an earlier plain failure fails with 3 and says why, as any first refusal --"
rigFresh trello ; rigMode trello down
rigCollect trello rig-b7
rigMode trello refused ; rigAge trello rig-b7 500
rigCollect trello rig-b7
rigAssert "status 3 and the failed line, not the still-refused line" "$rigRc:${rigLine%%(HTTP*}" "3:collect: trello:rig-b7: failed -- Trello refused the credential "
rigAssert "the state holds auth bad and a first wait of 600" "$( rigKey trello rig-b7 auth ):$( rigKey trello rig-b7 wait )" "bad:600"

echo "-- B8. rc 22 with the text of a 401 and no status line is no refusal --"
rigFresh trello ; rigMode trello nomarker
rigCollect trello rig-b8
rigAssert "status 3, the reader's own text, no auth, no wait, no retry time" "$rigRc:${rigLine#*failed -- }:$( rigKey trello rig-b8 auth )$( rigKey trello rig-b8 wait )$( rigKey trello rig-b8 retry-at )" "3:the unread notifications could not be read (rc 22):"

echo "-- B9. a refusal is read from the status number, not from the wording of curl --"
rigFresh trello ; rigMode trello reworded
rigCollect trello rig-b9
rigAssert "a reworded message with the status 401 is a refusal: status 3, auth bad" "$rigRc:$( rigKey trello rig-b9 auth )" "3:bad"
rigMode trello textonly
rigCollect trello rig-b9x
rigAssert "the words error: 401 with the status 500 are no refusal: status 3, no auth" "$rigRc:$( rigKey trello rig-b9x auth ):${rigLine#*failed -- }" "3::the unread notifications could not be read (rc 22)"

echo "-- B10. the line names the status Trello gave --"
rigFresh trello ; rigMode trello forbidden
rigCollect trello rig-b10
rigAssert "a 403 says HTTP 403, with status 3 and auth bad" "$rigRc:${rigLine%%, so the member*}:$( rigKey trello rig-b10 auth )" "3:collect: trello:rig-b10: failed -- Trello refused the credential (HTTP 403):bad"

echo "-- B11. the reader of the notifications gives the status as a number on its standard error --"
rigAssert "the curl call of the reader carries the write-out word" "$( WANT_TEXT="-w '%{stderr}TRELLO_HTTP_STATUS=%{http_code}" awk 'index( $0, ENVIRON["WANT_TEXT"] ) { hitCount++ ; } END { print hitCount + 0 ; }' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/trello/AgentsTools.MemberCommsTrello.decl.include" )" "1"

echo "-- B6. the credential is in no line, no state and no output --"
rigAssert "the token the refused read printed is in none of them" "$( grep -r -l -F "$rigSecret" "$rigTmp/out" "$rigTmp/err" "$rigState" 2> /dev/null | wc -l | LC_ALL=C tr -d '[:space:]' )" "0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ COLLECT TTL CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'COLLECT_TTL: OK (%d assertions, offline)\n' "$rigPassCount"
