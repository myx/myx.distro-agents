#!/usr/bin/env bash
## Behavioural check on how AgentsToolsContactsTiersTierAskOpen (sh-lib/contacts/AgentsTools.ContactsTiers.decl.include) finds the open ask about one contact's tier:
## it reads the question files in one awk pass and names the first one that stands reply-pending for that contact, that scope and that wording. Held:
##   1. THE INSTRUMENT: a wrapper around AgentsToolsAuthority counts its calls, and a call made here is counted
##   2. THE ANSWERS, one case each: a team ask, a scoped ask, a received ask passed over, another contact, a file with no front matter, a front matter never closed,
##      the first status of a file the one that counts, a contact nobody asked about, a scope nobody asked about
##   3. THE COST: over twelve question files, no call of AgentsToolsAuthority and one awk start
## Offline, in a rig workspace whose question files are its own, shaped as the pending-reply open writes them (the real writer is read back by AgentsContactsTierScopeCheck).
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsTierAskOpenCallsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/questions" "$rigWs/.local/temp" "$rigTmp/shim" || rigRefuse "the rig folders could not be made"
rigAwk="$( PATH=/usr/bin:/bin command -v awk )" || rigRefuse "this machine has no awk"
printf '#!/bin/sh\nprintf "awk\\n" >> "$RIG_LOG"\nexec %s "$@"\n' "$rigAwk" > "$rigTmp/shim/awk" && chmod +x "$rigTmp/shim/awk" || rigRefuse "the awk shim could not be written"
rigQuestion(){ ## file stem, status, request-of, request-scope (may be empty), request-what
	{ printf -- '---\nstatus: %s\nrequest-of: %s\n' "$2" "$3" ; [ -z "$4" ] || printf 'request-scope: %s\n' "$4" ; printf 'request-what: %s\n---\nbody\nstatus: reply-pending\n' "$5" ; } > "$rigWs/.local/questions/$1.md"
}
rigQuestion a1 reply-pending ada "" "the tier of the contact ada"
rigQuestion a2 reply-pending ada rmm2 "the tier of the contact ada for the scope rmm2"
rigQuestion b1 reply-received bob "" "the tier of the contact bob"
rigQuestion b2 reply-pending bob "" "the tier of the contact bob"
rigQuestion c1 reply-pending cy "" "something else"
printf 'no front matter\nstatus: reply-pending\nrequest-of: dee\nrequest-what: the tier of the contact dee\n' > "$rigWs/.local/questions/d1.md"
printf -- '---\nstatus: reply-pending\nrequest-of: eve\nrequest-what: the tier of the contact eve\n' > "$rigWs/.local/questions/e1.md"
printf -- '---\nstatus: reply-pending\nstatus: reply-received\nrequest-of: fay\nrequest-what: the tier of the contact fay\n---\n' > "$rigWs/.local/questions/f1.md"
rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
## One process in the rig, the field reader wrapped to log each call and awk shimmed to log each start, then the program in $1 run.
rigProcess(){ ## program
	: > "$rigTmp/calls.log"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/shim:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDSC_CMD=rig RIG_LOG="$rigTmp/calls.log" \
		bash -c '
			cd "$MMDAPP" && rigLib="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
			. "$rigLib/questions/AgentsTools.Authority.decl.include" && . "$rigLib/contacts/AgentsTools.ContactsTiers.decl.include" || exit 3
			eval "$( declare -f AgentsToolsAuthority | sed "1s/.*/rigOrigAuthority()/" )"
			AgentsToolsAuthority(){ printf "authority\n" >> "$RIG_LOG" ; rigOrigAuthority "$@" ; }
			rigOpen(){ ## contact, scope -- the answer and its status
				local rigOut rigRc=0
				rigOut="$( AgentsToolsContactsTiersTierAskOpen "$@" )" || rigRc=$?
				printf "%s|%s" "$rigOut" "$rigRc"
			}
			'"$1"'
		' rig
}

echo "-- 1. the instrument --"
rigAssert "a call of the field reader made here is counted" "$( rigProcess 'AgentsToolsAuthority "$MMDAPP/.local/questions/a1.md" status > /dev/null ; grep -c authority "$RIG_LOG"' )" "1"

echo "-- 2. the answers --"
rigAssert "a team ask is named" "$( rigProcess 'rigOpen ada ""' )" "a1|0"
rigAssert "a scoped ask is named, and not the team one" "$( rigProcess 'rigOpen ada rmm2' )" "a2|0"
rigAssert "a received ask is passed over for the pending one of the same contact" "$( rigProcess 'rigOpen bob ""' )" "b2|0"
rigAssert "an ask of another wording is not it" "$( rigProcess 'rigOpen cy ""' )" "|1"
rigAssert "a file with no front matter is not an ask" "$( rigProcess 'rigOpen dee ""' )" "|1"
rigAssert "a front matter that is never closed still holds its fields" "$( rigProcess 'rigOpen eve ""' )" "e1|0"
rigAssert "the first status of a file is the one that counts" "$( rigProcess 'rigOpen fay ""' )" "f1|0"
rigAssert "a contact nobody asked about has no open ask" "$( rigProcess 'rigOpen zed ""' )" "|1"
rigAssert "a scope nobody asked about has no open ask" "$( rigProcess 'rigOpen ada zz' )" "|1"

echo "-- 3. the cost --"
for rigNumber in 1 2 3 4 5 6 7 8 9 10 11 12 ; do rigQuestion "n$rigNumber" reply-pending "other$rigNumber" "" "the tier of the contact other$rigNumber" ; done
rigAssert "over twenty question files, none of them its own, no call of the field reader and one awk start" \
	"$( rigProcess 'rigOpen nobody "" > /dev/null ; printf "%s %s" "$( grep -c authority "$RIG_LOG" )" "$( grep -c -x awk "$RIG_LOG" )"' )" "0 1"

if [ "$rigFail" -gt 0 ] ; then
	echo "⛔ CONTACTS TIER ASK OPEN CALLS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
echo "CONTACTS_TIER_ASK_OPEN_CALLS: OK ($rigPass assertions, offline)"
