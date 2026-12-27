#!/usr/bin/env bash
## Behavioural check on the kept indexes of the contacts store, run rather than read, in a team rig built here: rig-clients.kept, one row a rig client with the tiers of its contact, and
## contacts-keys.kept, one row a Slack id, both kept by one function on one pair of stamps: the `wanted` stamp every write of the store touches, and the age of the kept file. Held:
##   1. a lookup by fingerprint answers from the kept index: the row has the client, its contact, its state, the fingerprint, the label, the contact’s tier and its scope tiers; the kept file
##      stands with a stamp line and one row a client, and no file of its making is left beside it
##   2. a lookup reads the record it names and no other: with another client’s record unreadable it answers, and the control, the record read of that client, is refused
##   3. a tier or a scope tier set through --collect-contact shows in the next lookup; a revoke shows in the next lookup
##   4. a record edited in place is seen at the next lookup of its client; a person’s tier edited in place is seen once the age bound MDAT_CONTACTS_INDEX_SECONDS has passed
##   5. the Slack index follows the same rules: a tier edited in place in a person’s record is seen after the bound. A contact who is suspended stands in neither index with a tier, and its mark says so
##   6. an index file that cannot be read is rebuilt once, and the lookup answers; where it cannot be rebuilt either, the lookup is refused and prints no row
##   8. --keyword-holders gives the keywords with the start asked for and no other, each with its contact, from its own kept index; one taken away is gone at the next call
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
rigTmp="$( rigTempDir AgentsContactsIndexKeepCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigHome" "$rigData"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
mkdir -p "$rigWs/.local/agents/members/keeper-x"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
rigIn="" rigEnv=()
rigRun(){ ## words after the tool -- rc in rigRc, stdout in out, stderr in err; the standard input is the file rigIn, else none
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" ${rigEnv[@]+"${rigEnv[@]}"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$@"' rig "$rigTool" "$@" ) \
		> "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}" || rigRc=$?
}
rigSlackIndex(){ ## -- the rows of the Slack index, as the readers of the sender mark take them
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" ${rigEnv[@]+"${rigEnv[@]}"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsQuery.decl.include" ; AgentsToolsContactsQuerySlackIndex' < /dev/null 2> /dev/null )
}
rigFlat(){ LC_ALL=C tr '\t' ' ' < "$1" | LC_ALL=C tr '\n' '/' ; }
rigPrint(){ "$rigKeygen" -l -f "$1" | awk '{ print $2 ; }' ; }
rigEdit(){ ## file, awk program -- the file rewritten in place, so its folder does not move
	awk "$2" "$1" > "$rigTmp/edit" && cat "$rigTmp/edit" > "$1"
}
for rigName in a b ; do "$rigKeygen" -q -t ed25519 -N '' -C "rig-$rigName" -f "$rigTmp/key-$rigName" < /dev/null > /dev/null 2>&1 || rigRefuse "a key could not be made" ; done
rigPrintA="$( rigPrint "$rigTmp/key-a.pub" )" rigPrintB="$( rigPrint "$rigTmp/key-b.pub" )"
rigKept="$rigWs/.local/agents/rig-clients.kept"
rigClients="$rigData/contacts/rig-clients"
rigRun --collect-contact --id ada --name Ada --email ada@example.org --reached-by keeper-x
[ "$rigRc" = 0 ] || rigRefuse "the contact of the rig could not be recorded: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/key-a.pub" rigRun --collect-rig-client --contact ada --workspace "Laptop 2"
rigIn="$rigTmp/key-b.pub" rigRun --collect-rig-client --contact ada --workspace "Desktop"
[ -f "$rigClients/ada-laptop-2.md" ] && [ -f "$rigClients/ada-desktop.md" ] || rigRefuse "the clients of the rig could not be registered"
sleep 1

echo "-- 1. the index answers --"
rigIn="" rigRun --find-rig-client "$rigPrintA"
rigAssert "a lookup by fingerprint: the client, its contact, its state, the fingerprint, the label, the tier and the scope tiers of the contact" "$rigRc $( rigFlat "$rigTmp/out" )" "0 rig-client ada-laptop-2 ada active $rigPrintA Laptop 2 - -/"
rigAssert "the kept index stands: a stamp line, then a row a client" "$( head -n 1 "$rigKept" 2> /dev/null | grep -c -E '^stamp:[0-9]+ fields:' || : ) $( awk 'NR > 1 && $0 != ""' "$rigKept" 2> /dev/null | awk 'END { print NR ; }' )" "1 2"
rigAssert "no file of its making is left beside it" "$( ls "$rigWs/.local/agents" | grep -c -F 'rig-clients.kept.' || : )" "0"

echo "-- 2. a lookup reads the record it names and no other --"
chmod 000 "$rigClients/ada-desktop.md"
rigRun --find-rig-client "$rigPrintA"
rigAssert "with the other client’s record unreadable, the lookup answers" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 1-3 )" "0 rig-client ada-laptop-2 ada"
rigRun --rig-client-record ada-desktop
rigAssert "control: the read of that record is refused, so the unreadable file is one a walk would meet" "$rigRc" "1"
chmod 644 "$rigClients/ada-desktop.md"

echo "-- 3. a tier, a revoke --"
rigRun --collect-contact --id ada --tier tier-client --scope-tier rmm2=tier-admin --reached-by keeper-x
rigAssert "the tier call is the human-owner’s at the console and ends 0" "$rigRc" "0"
rigRun --find-rig-client "$rigPrintA"
rigAssert "a tier and a scope tier set through --collect-contact are in the next lookup" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 4-9 )" "0 active $rigPrintA Laptop 2 tier-client rmm2=tier-admin/"
rigRun --revoke-rig-client ada-desktop
rigRun --find-rig-client "$rigPrintB"
rigAssert "a revoke through the operation is in the next lookup" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 1-4 )" "0 rig-client ada-desktop ada revoked"

echo "-- 4. an edit in place --"
sleep 1
rigRun --find-rig-client "$rigPrintA"
rigEdit "$rigClients/ada-laptop-2.md" '$0 == "state: active" { print "state: revoked" ; next ; } { print ; }'
rigRun --find-rig-client "$rigPrintA"
rigAssert "a client record edited in place is seen at the next lookup of that client" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 1-4 )" "0 rig-client ada-laptop-2 ada revoked"
rigEnv=(MDAT_CONTACTS_INDEX_SECONDS=2)
sleep 1
rigRun --find-rig-client "$rigPrintB"
rigEdit "$rigData/contacts/persons/ada.md" '$0 == "tier: tier-client" { print "tier: tier-owner" ; next ; } { print ; }'
sleep 3
rigRun --find-rig-client "$rigPrintB"
rigAssert "a person’s tier edited in place is seen once the age bound has passed" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 7-8 )" "0 tier-owner rmm2=tier-admin/"

echo "-- 5. the Slack index --"
rigEnv=()
rigRun --collect-contact --id bob --name Bob --slack rigteam:UBOB000001 --tier tier-contact --reached-by keeper-x
rigAssert "a contact with a Slack id is recorded" "$rigRc" "0"
sleep 1
rigAssert "the Slack index has the id, with the tier of the record" "$( rigSlackIndex | LC_ALL=C cut -f 1,3 | tr '\t' ' ' )" "UBOB000001 tier-contact"
rigEnv=(MDAT_CONTACTS_INDEX_SECONDS=2)
rigEdit "$rigData/contacts/persons/bob.md" '$0 == "tier: tier-contact" { print "tier: tier-admin" ; next ; } { print ; }'
sleep 3
rigAssert "a tier edited in place is seen once the age bound has passed" "$( rigSlackIndex | LC_ALL=C cut -f 1,3 | tr '\t' ' ' )" "UBOB000001 tier-admin"
rigEnv=()
rigRun --collect-contact --id bob --suspended yes --scope-tier rmm2=tier-client --reached-by keeper-x
sleep 1
rigAssert "a suspended contact has the lowest tier there, no scope tier, and a mark that says it" "$( rigSlackIndex | LC_ALL=C cut -f 2-4 | tr '\t' '|' )" "Bob, no organisation, contact bob, suspended|tier-moot|-"
rigRun --collect-contact --id ada --suspended yes --reached-by keeper-x
rigRun --find-rig-client "$rigPrintB"
rigAssert "and the row of its rig client no tier either" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 7-8 )" "0 - -/"
rigRun --collect-contact --id ada --suspended no --reached-by keeper-x

echo "-- 6. an index that cannot be read --"
sleep 1
chmod 000 "$rigKept"
rigRun --find-rig-client "$rigPrintA"
rigAssert "an unreadable index file is rebuilt, and the lookup answers" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 1-3 ) $( [ -r "$rigKept" ] && echo readable || echo unreadable )" "0 rig-client ada-laptop-2 ada readable"
chmod 000 "$rigKept"
chmod 555 "$rigWs/.local/agents"
rigRun --find-rig-client "$rigPrintA"
rigAssert "where it cannot be rebuilt either, the lookup is refused and prints no row" "$rigRc $(( $( wc -c < "$rigTmp/out" ) ))" "1 0"
chmod 755 "$rigWs/.local/agents"

echo "-- 7. a hit forks nothing once the clock is read --"
mkdir -p "$rigTmp/shim" "$rigTmp/hit"
for rigCommand in date awk ; do
	rigReal="$( PATH=/usr/bin:/bin command -v "$rigCommand" )" || rigRefuse "this machine has no $rigCommand"
	printf '#!/bin/sh\nprintf "%s\\n" >> "%s/fork.log"\nexec %s "$@"\n' "$rigCommand" "$rigTmp" "$rigReal" > "$rigTmp/shim/$rigCommand" && chmod +x "$rigTmp/shim/$rigCommand" || rigRefuse "a command shim could not be written"
done
printf 'stamp:%s fields:rig\nrow-a\nrow-b\n' "$( date +%s )" > "$rigTmp/hit/kept"
: > "$rigTmp/fork.log"
rigHits="$( cd "$rigTmp" && env -i PATH="$rigTmp/shim:/usr/bin:/bin" MMDAPP="$rigWs" bash -c '. "$1" ; AgentsToolsContactsIndexKeep "$2" /nonexistent.awk rig ; AgentsToolsContactsIndexKeep "$2" /nonexistent.awk rig ; AgentsToolsContactsIndexKeep "$2" /nonexistent.awk rig' rig "$rigHere/contacts/AgentsTools.ContactsIndexKeep.decl.include" "$rigTmp/hit/kept" | LC_ALL=C tr '\n' '/' )"
rigAssert "three hits in one process answer the rows each time" "$rigHits" "row-a/row-b/row-a/row-b/row-a/row-b/"
rigAssert "no awk was run, and the clock was read once at most" "$( grep -c -x awk "$rigTmp/fork.log" || : ) $( grep -c -x date "$rigTmp/fork.log" || : )" "0 1"

echo "-- 8. the keywords --"
rigRun --collect-contact --id ada --keyword x:user-id:1007 --keyword 'y:x:user-id:9' --reached-by keeper-x
rigRun --collect-contact --id bob --keyword x:other --keyword x:user-id:1010 --reached-by keeper-x
sleep 1
rigRun --keyword-holders x:user-id:
rigAssert "the keywords with that start, each with its contact and the name" "$rigRc $( rigFlat "$rigTmp/out" )" "0 x:user-id:1007 ada Ada/x:user-id:1010 bob Bob/"
rigAssert "they stand in their own kept index, a row a keyword" "$( awk 'NR > 1' "$rigWs/.local/agents/contacts-keywords.kept" 2> /dev/null | wc -l | tr -d ' ' )" "4"
rigRun --collect-contact --id bob --drop-keyword x:user-id:1010 --reached-by keeper-x
rigRun --keyword-holders x:user-id:
rigAssert "a keyword taken away is gone at the next call" "$rigRc $( rigFlat "$rigTmp/out" )" "0 x:user-id:1007 ada Ada/"
rigRun --keyword-holders x.user
rigAssert "the start is text and no pattern, and none that fits is no failure" "$rigRc $( rigFlat "$rigTmp/out" )" "0 "
rigRun --keyword-holders ""
rigAssert "no start is refused" "$rigRc" "1"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
