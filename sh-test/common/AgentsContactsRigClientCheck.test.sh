#!/usr/bin/env bash
## Behavioural check on the rig side of a rig-client key, run rather than read: the records of `contacts/rig-clients/`, one a workspace
## installation, written, read and revoked by the DistroAgentsContacts operations, in a team rig built here (its data root, its HOME, the
## real tooling and the real ssh-keygen). Held:
##   1. --collect-rig-client --contact <id> --workspace <label> [--access <text>] [--note <text>], with the one public key line on the
##      standard input, writes <id>-<label slug>.md: the front matter fields and a log, state `active`, the fingerprint ssh-keygen gives, the
##      key type and key without its comment, mode 644; prints `RIG-CLIENT: <client-id> created`. The person record is not touched
##   2. a contact holds any number: a second key under another label reads back beside the first
##   3. refused, with nothing written: the same fingerprint again, the same client id with another key, a line that is no one ssh-ed25519
##      key, a key given as a word of the call, a contact that is not recorded
##   4. --find-rig-client by fingerprint and by client id answers one row, with the tier and the scope tiers of the contact, and rc 1 with none; --all-rig-clients, one row a client, narrowed by
##      --contact; --rig-client-record prints the record whole
##   5. --revoke-rig-client sets `state: revoked`, keeps the record, logs it, and says `unchanged` the second time; a client that is not recorded
##      is refused
##   6. registering and revoking are the human-owner’s: a member’s session is refused and writes nothing; a workspace that keeps no team data
##      writes no client
##   7. each of the five operations has its syntax line and its help entry
## Offline; only the rig’s own tree is written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
rigKeygen="$( PATH=/usr/bin:/bin command -v ssh-keygen )" || rigRefuse "this machine has no ssh-keygen"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsRigClientCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigHome" "$rigData"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in keeper-x magic-coordinator human-owner ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
rigMode="team-rig" rigAs="" rigIn=""
rigRun(){ ## words after the tool -- rc in rigRc, stdout in out, stderr in err; the standard input is the file rigIn, else none
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE="$rigMode" HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" ${rigAs:+MDAT_SPAWN_AGENT="$rigAs"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$@"' rig "$rigTool" "$@" ) \
		> "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}" || rigRc=$?
}
rigFlat(){ LC_ALL=C tr '\t' ' ' < "$1" | LC_ALL=C tr '\n' '/' ; }
rigMode644(){ stat -f '%Lp' "$1" 2> /dev/null || stat -c '%a' "$1" ; }
rigCount(){ ls "$rigData/contacts/rig-clients" 2> /dev/null | LC_ALL=C grep -c '\.md$' || : ; }
rigField(){ ## client id, field -- its front matter value
	sed -n "s/^$2: //p" "$rigData/contacts/rig-clients/$1.md" 2> /dev/null
}
rigPrint(){ "$rigKeygen" -l -f "$1" | awk '{ print $2 ; }' ; }
for rigName in a b c d ; do "$rigKeygen" -q -t ed25519 -N '' -C "rig-$rigName" -f "$rigTmp/key-$rigName" < /dev/null > /dev/null 2>&1 || rigRefuse "a key could not be made" ; done
rigIn="" rigRun --collect-contact --id ada --name Ada --email ada@example.org --reached-by keeper-x
[ "$rigRc" = 0 ] || rigRefuse "the contact of the rig could not be recorded: $( cat "$rigTmp/err" )"
rigPersonSum="$( cksum "$rigData/contacts/persons/ada.md" )"
rigPrintA="$( rigPrint "$rigTmp/key-a.pub" )" ; rigPrintB="$( rigPrint "$rigTmp/key-b.pub" )"
rigLineA="$( LC_ALL=C cut -d ' ' -f 1-2 "$rigTmp/key-a.pub" )"

echo "-- 1. a key registered --"
rigIn="$rigTmp/key-a.pub" rigRun --collect-rig-client --contact ada --workspace "Laptop 2" --access "board read" --note "first machine"
rigAssert "the call ends 0 and says: created" "$rigRc $( rigFlat "$rigTmp/out" )" "0 RIG-CLIENT: ada-laptop-2 created/"
rigAssert "the record has the fingerprint ssh-keygen gives, the key type and key without the comment, and state active" "$( rigField ada-laptop-2 fingerprint ) | $( rigField ada-laptop-2 public-key ) | $( rigField ada-laptop-2 state )" "$rigPrintA | $rigLineA | active"
rigAssert "it names its contact, its workspace label, its access and its note, and who added it" "$( rigField ada-laptop-2 client-id ) $( rigField ada-laptop-2 contact-id ) | $( rigField ada-laptop-2 workspace ) | $( rigField ada-laptop-2 access ) | $( rigField ada-laptop-2 note ) | $( rigField ada-laptop-2 added-by | LC_ALL=C cut -c1-5 )" "ada-laptop-2 ada | Laptop 2 | board read | first machine | user-"
rigAssert "the record is type rig-client, has a log with the registration, and is mode 644" "$( rigField ada-laptop-2 type ) $( grep -c -F -- '## Log' "$rigData/contacts/rig-clients/ada-laptop-2.md" ) $( grep -c -E -- '^- .* -- registered' "$rigData/contacts/rig-clients/ada-laptop-2.md" ) $( rigMode644 "$rigData/contacts/rig-clients/ada-laptop-2.md" )" "rig-client 1 1 644"
rigAssert "the record holds nothing of the private key" "$( grep -c -F -e 'PRIVATE KEY' -e "$( LC_ALL=C sed -n 2p "$rigTmp/key-a" )" "$rigData/contacts/rig-clients/ada-laptop-2.md" || : )" "0"
rigAssert "the person record is as it was" "$( cksum "$rigData/contacts/persons/ada.md" )" "$rigPersonSum"

echo "-- 2. a contact holds any number --"
rigIn="$rigTmp/key-b.pub" rigRun --collect-rig-client --contact ada --workspace "Desktop"
rigAssert "a second key under another label is created, and both records stand" "$rigRc $( rigFlat "$rigTmp/out" ) $( rigCount )" "0 RIG-CLIENT: ada-desktop created/ 2"
rigRun --all-rig-clients --contact ada
rigAssert "the rows of the contact name both, a row each" "$rigRc $( LC_ALL=C sort "$rigTmp/out" | LC_ALL=C cut -f 1-4 | tr '\t\n' ' /' )" "0 rig-client ada-desktop ada active/rig-client ada-laptop-2 ada active/"

echo "-- 3. refused, with nothing written --"
rigIn="$rigTmp/key-a.pub" rigRun --collect-rig-client --contact ada --workspace "Third"
rigAssert "the same fingerprint again is refused" "$rigRc $( rigCount ) $( [ -e "$rigData/contacts/rig-clients/ada-third.md" ] && echo made || echo none )" "1 2 none"
rigIn="$rigTmp/key-d.pub" rigRun --collect-rig-client --contact ada --workspace "Laptop 2"
rigAssert "the same client id with another key is refused, and the first key stands" "$rigRc $( rigCount ) $( rigField ada-laptop-2 fingerprint )" "1 2 $rigPrintA"
printf '%s\n%s\n' "$( cat "$rigTmp/key-c.pub" )" "$( cat "$rigTmp/key-d.pub" )" > "$rigTmp/two-lines"
rigIn="$rigTmp/two-lines" rigRun --collect-rig-client --contact ada --workspace "Fourth"
rigAssert "two lines on the standard input are refused" "$rigRc $( rigCount )" "1 2"
printf 'ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC7 rsa-key\n' > "$rigTmp/rsa-line"
rigIn="$rigTmp/rsa-line" rigRun --collect-rig-client --contact ada --workspace "Fifth"
rigAssert "a key that is not ssh-ed25519 is refused" "$rigRc $( rigCount )" "1 2"
rigIn="" rigRun --collect-rig-client --contact ada --workspace "Sixth"
rigAssert "no line on the standard input is refused" "$rigRc $( rigCount )" "1 2"
rigIn="$rigTmp/key-c.pub" rigRun --collect-rig-client --contact ada --workspace "Seventh" "$rigLineA"
rigAssert "a key given as a word of the call is refused: a key is read from the standard input only" "$rigRc $( rigCount )" "1 2"
rigIn="$rigTmp/key-c.pub" rigRun --collect-rig-client --contact nobody --workspace "Eighth"
rigAssert "a contact that is not recorded is refused, and says to record it first" "$rigRc $( rigCount ) $( grep -c -F -- 'is not recorded' "$rigTmp/err" )" "1 2 1"

echo "-- 4. reads --"
rigRun --find-rig-client "$rigPrintA"
rigAssert "by fingerprint: one row, the client, its contact, its state, the fingerprint, the label, and the tier and scope tiers of the contact, `-` with none" "$rigRc $( rigFlat "$rigTmp/out" )" "0 rig-client ada-laptop-2 ada active $rigPrintA Laptop 2 - -/"
rigRun --find-rig-client ada-desktop
rigAssert "by client id: one row" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 1-3 )" "0 rig-client ada-desktop ada"
rigRun --find-rig-client "SHA256:not-a-registered-fingerprint"
rigAssert "a fingerprint that is not there answers rc 1 and prints nothing" "$rigRc $(( $( wc -c < "$rigTmp/out" ) ))" "1 0"
rigRun --all-rig-clients
rigAssert "all clients: one row each" "$rigRc $( awk 'END { print NR ; }' "$rigTmp/out" )" "0 2"
rigRun --rig-client-record ada-laptop-2
rigAssert "the record is printed whole, as the file stands" "$rigRc $( cmp -s "$rigTmp/out" "$rigData/contacts/rig-clients/ada-laptop-2.md" && echo same )" "0 same"
rigRun --rig-client-record no-such-client
rigAssert "a client that is not recorded is refused" "$rigRc" "1"

echo "-- 5. revoked --"
rigRun --revoke-rig-client ada-laptop-2 --note "laptop lost"
rigAssert "the call ends 0 and says: revoked" "$rigRc $( rigFlat "$rigTmp/out" )" "0 RIG-CLIENT: ada-laptop-2 revoked/"
rigAssert "the state is revoked, the record and its key stand, and the log says it" "$( rigField ada-laptop-2 state ) $( rigField ada-laptop-2 fingerprint ) $( grep -c -E -- '^- .* -- revoked' "$rigData/contacts/rig-clients/ada-laptop-2.md" )" "revoked $rigPrintA 1"
rigRun --find-rig-client "$rigPrintA"
rigAssert "a lookup still finds it, and shows revoked" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 1-3 )" "0 rig-client ada-laptop-2 ada"
rigAssert "the row says revoked" "$( LC_ALL=C cut -f 4 "$rigTmp/out" )" "revoked"
rigRun --revoke-rig-client ada-laptop-2
rigAssert "a second revoke says unchanged and ends 0" "$rigRc $( rigFlat "$rigTmp/out" )" "0 RIG-CLIENT: ada-laptop-2 unchanged/"
rigRun --revoke-rig-client no-such-client
rigAssert "a client that is not recorded is refused" "$rigRc" "1"
rigAssert "the other key is still active" "$( rigField ada-desktop state )" "active"

echo "-- 6. who may, and where --"
rigAs="keeper-x"
rigIn="$rigTmp/key-c.pub" rigRun --collect-rig-client --contact ada --workspace "Member"
rigAssert "a member’s session registers nothing: refused, and the human-owner’s is named" "$rigRc $( rigCount ) $( grep -c -F -- 'human-owner' "$rigTmp/err" )" "1 2 1"
rigRun --revoke-rig-client ada-desktop
rigAssert "a member’s session revokes nothing: refused, the key stays active" "$rigRc $( rigField ada-desktop state )" "1 active"
rigAs=""
rigMode="just-agents"
rigIn="$rigTmp/key-c.pub" rigRun --collect-rig-client --contact ada --workspace "Elsewhere"
rigAssert "a workspace that keeps no team data writes no client" "$rigRc $( rigCount ) $( [ -e "$rigData/contacts/rig-clients/ada-elsewhere.md" ] && echo made || echo none )" "1 2 none"
rigMode="team-rig"
rigIn="$rigTmp/key-c.pub" rigRun --collect-rig-client --contact ada --workspace "Elsewhere"
rigAssert "control: the same call in a team rig, by the console, writes it" "$rigRc $( rigCount ) $( [ -e "$rigData/contacts/rig-clients/ada-elsewhere.md" ] && echo made || echo none )" "0 3 made"

echo "-- 7. the help pair --"
rigBad=""
for rigOp in --collect-rig-client --revoke-rig-client --find-rig-client --all-rig-clients --rig-client-record ; do
	grep -q -F -- "DistroAgentsContacts.fn.sh $rigOp [--team-member <team-member>]" "$rigPackage/sh-lib/help/Help.DistroAgentsTools.exec.include" || rigBad="$rigBad [syntax $rigOp]"
	LC_ALL=C grep -q -E -- "^[[:space:]]+$rigOp( |\$)" "$rigPackage/sh-lib/help/Help.DistroAgentsContacts.help.md" || rigBad="$rigBad [help $rigOp]"
done
rigAssert "each of the five has its syntax line and its help entry" "${rigBad:- all paired}" " all paired"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
