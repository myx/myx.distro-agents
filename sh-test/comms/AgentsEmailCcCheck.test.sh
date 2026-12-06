#!/usr/bin/env bash
## Behavioural check on --email-send's cc list: an address given behind --cc goes into the
## message's own Cc field and into the envelope, never into To, and it passes the same
## outbound contact gate a To address passes. Drives the real send path with
## AGENTS_EMAIL_SEND_BUILD_ONLY=true, so the finished message is read and nothing is delivered.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigTool="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"

. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsEmailCcCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin"

## A fake curl that is never meant to run at all -- unlike the Slack
## fixture's canned-response fake, this one's only job is to prove curl was
## never reached. Any call it logs fails the check outright, below.
cat > "$rigTmp/bin/curl" <<'RIGCURL'
#!/bin/sh
printf 'curl invoked: %s\n' "$*" >> "$RIG_CURL_LOG"
exit 7
RIGCURL
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

## The sender's own identity, under this rig's skillset root: `--email-send --team-member keeper-myx` reads
## the member's folder there, and the rig is the only place that member exists. Exported, so
## every call this check makes resolves it the same way.
mkdir -p "$rigWs/.local/agents/members/keeper-myx"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigWs/.local/agents/members/keeper-myx/keeper-myx.basic.md"
MDAT_SKILLSET_ROOT="$rigWs/.local/agents/members" ; export MDAT_SKILLSET_ROOT

printf 'EMAIL_USER=rig@example.com\nEMAIL_APP_PASSWORD=rig-app-password\nEMAIL_SMTP_HOST=smtp.rig.invalid\nEMAIL_SMTP_PORT=587\n' \
	> "$rigWs/.local/.agents/keeper-myx.agent.env"

## The send's outbound contact gate (AgentsToolsContactAssertKnown) refuses a
## recipient that is not a coordinate of a contact the sender holds, before the
## build-only exit. The rig's recipient is such a contact (the contacts store,
## F7.10), under the store this rig derives: no MDAT_DATA_ROOT is carried, so it
## is $MMDAPP/.local/agents/team-data-root.
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-contacts.include.sh" || exit 1
rigContactSeed "$rigWs/.local/agents/team-data-root" keeper-myx rig-test - test@example.com

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## Whether $1 (a captured message) contains the literal substring $2.
rigHas(){
	case "$1" in *"$2"*) printf yes ;; *) printf no ;; esac
}
## Whether $2 appears in $1 strictly before $3 (both present, in that order).
rigOrder(){
	case "$1" in *"$2"*"$3"*) printf yes ;; *) printf no ;; esac
}
## How many times the literal substring $2 occurs in $1.
rigCount(){
	printf '%s' "$1" | LC_ALL=C grep -o -- "$2" | LC_ALL=C grep -c . || :
}

## Sends one message through the real path, build-only (never reaches curl):
rigContactSeed "$rigWs/.local/agents/team-data-root" keeper-myx rig-second - second@example.com
rigContactSeed "$rigWs/.local/agents/team-data-root" keeper-myx rig-copy - copy@example.com

## One send through the real path, build-only: every argument after the member as given, the body on stdin.
rigSendRaw(){
	local out=""
	out="$( cd "$rigWs" && env -u MDAT_DATA_ROOT MDAT_TEAM_MEMBER=keeper-myx RIG_CURL_LOG="$rigTmp/curl-calls" AGENTS_EMAIL_SEND_BUILD_ONLY=true \
		MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --email-send --team-member keeper-myx "$@" 2>"$rigTmp/stderr" )" \
		|| { printf 'send-failed: %s' "$( grep ERROR "$rigTmp/stderr" | sed -n 1p )" ; return 0 ; }
	printf '%s' "$out"
}
## One send with the subject and the body in their usual places: the arguments before the subject as given.
rigSendArgs(){ ## subject, then every argument that stands before the first `--`
	local subject="$1" ; shift
	rigSendRaw "$@" -- "$subject" -- --from-stdin
}
## The one header line of that name in a built message, its value alone.
rigHeader(){ ## message, header name
	printf '%s\n' "$1" | LC_ALL=C sed -n "s/^$2: //p" | LC_ALL=C sed -n 1p
}

## The subject has to be reachable before anything is asserted about it.
rigPlain="$( printf '%s\n' 'Smoke test line.' | rigSendArgs 'Smoke subject' test@example.com )"
case "$rigPlain" in *'MIME-Version: 1.0'*) : ;; *) rigRefuse "no built message reached stdout at all, so no case below would be measured: $rigPlain" ;; esac

echo "-- a send with no cc is as it was --"
rigAssert "it carries its To field" "$( rigHeader "$rigPlain" To )" 'test@example.com'
rigAssert "and no Cc field" "$( rigCount "$rigPlain" '^Cc: ' )" 0

echo "-- two To addresses and one cc, each in its own field --"
rigMsg="$( printf '%s\n' 'Smoke test line.' | rigSendArgs 'Smoke subject' test@example.com second@example.com --cc copy@example.com )"
rigAssert "the To field holds the two To addresses" "$( rigHeader "$rigMsg" To )" 'test@example.com,second@example.com'
rigAssert "the Cc field holds the cc address" "$( rigHeader "$rigMsg" Cc )" 'copy@example.com'
rigAssert "the cc address is not in the To field" "$( rigHas "$( rigHeader "$rigMsg" To )" 'copy@example.com' )" no

echo "-- several cc addresses, each behind its own --cc --"
rigMsg="$( printf '%s\n' 'Smoke test line.' | rigSendArgs 'Smoke subject' test@example.com --cc copy@example.com --cc second@example.com )"
rigAssert "the Cc field holds both, in the order given" "$( rigHeader "$rigMsg" Cc )" 'copy@example.com,second@example.com'

echo "-- a cc address passes the same contact gate a To address passes --"
rigMsg="$( printf '%s\n' 'Smoke test line.' | rigSendArgs 'Smoke subject' test@example.com --cc stranger@example.com )"
rigAssert "an unknown cc address is refused, and no message is built" "$( rigHas "$rigMsg" 'MIME-Version: 1.0' )" no

echo "-- a --cc with no address is refused --"
rigMsg="$( printf '%s\n' 'Smoke test line.' | rigSendArgs 'Smoke subject' test@example.com --cc )"
rigAssert "it names the missing value" "$( rigHas "$rigMsg" '--cc value missing' )" yes

echo "-- a body flag right after the subject ends the subject, as the second -- does --"
rigMsg="$( printf '%s\n' 'Stdin body line.' | rigSendRaw test@example.com -- 'Flag subject' --from-stdin )"
rigAssert "--from-stdin is no word of the subject" "$( rigHeader "$rigMsg" Subject )" 'Flag subject'
rigAssert "and the body is the text on stdin" "$( rigHas "$rigMsg" 'Stdin body line.' )" yes
printf '%s\n' 'File body line.' > "$rigTmp/body.md"
rigMsg="$( rigSendRaw test@example.com -- 'File subject' --from-file "$rigTmp/body.md" < /dev/null )"
rigAssert "--from-file is no word of the subject" "$( rigHeader "$rigMsg" Subject )" 'File subject'
rigAssert "and the body is the text of the file" "$( rigHas "$rigMsg" 'File body line.' )" yes

echo "-- an empty body is refused --"
rigMsg="$( printf '' | rigSendRaw test@example.com -- 'Empty subject' -- --from-stdin )"
rigAssert "it names the empty body, and no message is built" "$( rigHas "$rigMsg" 'the body is empty' ):$( rigHas "$rigMsg" 'MIME-Version: 1.0' )" yes:no

if [ -s "$rigTmp/curl-calls" ] ; then
	rigRefuse "curl was invoked during an offline check: $( cat "$rigTmp/curl-calls" )"
fi

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ EMAIL CC CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'EMAIL_CC: OK (%d assertions, offline, curl never reached)\n' "$rigPassCount"
