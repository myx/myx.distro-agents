#!/usr/bin/env bash
## Behavioural check on the session a rig client’s connection is, run rather than read, in a team rig built here with two registered clients. No network. Held:
##   1. a new connection makes a new session, a folder of the sessions store with the record `rig-client.session`: state `connected`, its carrier, and an identity that holds nothing; the
##      acting member of a call in that session is that identity, never empty, while a call from no session (a human at the console) still acts as nobody
##   2. before the proof every call of the session is `unauthenticated`
##   3. authenticated by a registered, active client: the state is `authenticated` with its client, contact and fingerprint, and the identity is `contact:<id>`, which is no human-owner
##   4. a revoke of the client ends the live session at its next call: `revoked`, the state `closed`, the end mark of the session written, and the identity of a closed session is still a word.
##      A contact who is suspended ends its live session the same way, with `unauthenticated`, and that session does not come back when the contact is let in again
##   5. a second authenticated session of one client supersedes the first: the first answers `superseded` at its next call and is closed, the second goes on
##   6. refused, and the session as it was: an unknown client, a revoked client, a session already authenticated, a session already closed
##   7. no record of any state has an empty identity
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
rigTmp="$( rigTempDir AgentsRigSessionCheck )" || exit 1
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
rigIn=""
rigEnv(){ ## words -- the call as a clean child of the rig, its standard input the file rigIn, else none; rigSession, where set, is the session the call runs in
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" ${rigSession:+MDAT_SESSION_ID="$rigSession"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
}
rigSessionFn(){ ## function and words -- the session file sourced first
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigSession.decl.include" && "$@"' rig "$@"
}
rigActing(){ ## -- the acting member of a call in the session rigSession
	rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.ActingMember.decl.include" && AgentsToolsActingMember'
}
rigRecord(){ ## session, key -- a value of its record
	sed -n "s/^$2: //p" "$rigWs/.local/agents/sessions/$1/rig-client.session" 2> /dev/null
}
rigCode(){ ## words -- the answer and its rc: <rc>|<answer>
	local codeOut codeRc=0
	codeOut="$( rigSessionFn "$@" )" || codeRc=$?
	printf '%s|%s' "$codeRc" "$codeOut"
}
for rigName in a b ; do "$rigKeygen" -q -t ed25519 -N '' -C "rig-$rigName" -f "$rigTmp/key-$rigName" < /dev/null > /dev/null 2>&1 || rigRefuse "a key could not be made" ; done
rigEnv bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --reached-by keeper-x > /dev/null || rigRefuse "the contact of the rig could not be recorded: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/key-a.pub" rigEnv bash "$rigTool" --collect-rig-client --contact ada --workspace "Laptop 2" > /dev/null || rigRefuse "a client could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/key-b.pub" rigEnv bash "$rigTool" --collect-rig-client --contact ada --workspace "Desktop" > /dev/null || rigRefuse "a client could not be registered: $( cat "$rigTmp/err" )"
rigIn=""

echo "-- 1. a new connection --"
rigOne="$( rigSessionFn AgentsToolsRigSession ssh )"
rigAssert "the session id is a lowercase UUID" "$( printf '%s' "$rigOne" | grep -c -E '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' || : )" "1"
rigAssert "its record: connected, its carrier, and an identity that is a word" "$( rigRecord "$rigOne" state ) $( rigRecord "$rigOne" carrier ) $( rigRecord "$rigOne" identity )" "connected ssh rig-client-unauthenticated"
rigSession="$rigOne"
rigAssert "a call in that session acts as that identity" "$( rigActing )" "rig-client-unauthenticated"
rigSession=""
rigAssert "a call from no session, a human at the console, acts as nobody" "$( rigActing )" ""
rigTwo="$( rigSessionFn AgentsToolsRigSession ssh )"
rigAssert "a second connection is a second session" "$( [ -n "$rigTwo" ] && [ "$rigTwo" != "$rigOne" ] && echo another )" "another"

echo "-- 2. before the proof --"
rigAssert "a call of the session: unauthenticated" "$( rigCode AgentsToolsRigSessionRequest "$rigOne" )" "1|unauthenticated"

echo "-- 3. authenticated --"
rigAssert "the proof of a registered client: ok" "$( rigCode AgentsToolsRigSessionAuthenticate "$rigOne" ada-laptop-2 )" "0|ok contact:ada"
rigAssert "its record: authenticated, the client, the contact, the fingerprint and the identity" "$( rigRecord "$rigOne" state ) $( rigRecord "$rigOne" client-id ) $( rigRecord "$rigOne" contact-id ) $( rigRecord "$rigOne" fingerprint | grep -c -E '^SHA256:' ) $( rigRecord "$rigOne" identity )" "authenticated ada-laptop-2 ada 1 contact:ada"
rigSession="$rigOne"
rigAssert "a call in the session acts as the contact, and the contact is no human-owner" "$( rigActing ) $( rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionHolds.decl.include" ; AgentsToolsPermissionIsHumanOwner contact:ada && echo owner || echo not-owner' )" "contact:ada not-owner"
rigSession=""
rigAssert "a call of the session: its identity" "$( rigCode AgentsToolsRigSessionRequest "$rigOne" )" "0|ok contact:ada"

echo "-- 4. a revoke --"
rigEnv bash "$rigTool" --revoke-rig-client ada-laptop-2 > /dev/null
rigAssert "the next call of the live session: revoked" "$( rigCode AgentsToolsRigSessionRequest "$rigOne" )" "1|revoked"
rigAssert "the session is closed for that reason, and its end mark is written" "$( rigRecord "$rigOne" state ) $( rigRecord "$rigOne" closed-reason ) $( grep -c -E '^(ended-at|reason): ' "$rigWs/.local/agents/sessions/$rigOne/ended" 2> /dev/null || : )" "closed revoked 2"
rigSession="$rigOne"
rigAssert "a closed session still acts as a word" "$( rigActing )" "rig-client-closed"
rigSession=""
rigHeld="$( rigSessionFn AgentsToolsRigSession wss )"
rigCode AgentsToolsRigSessionAuthenticate "$rigHeld" ada-desktop > /dev/null
for rigWord in yes no ; do
	rigEnv bash "$rigTool" --collect-contact --id ada --suspended "$rigWord" --reached-by keeper-x > /dev/null
	rigAssert "the live session of a contact, once suspended: $rigWord" "$( rigCode AgentsToolsRigSessionRequest "$rigHeld" ) $( rigRecord "$rigHeld" state ) $( rigRecord "$rigHeld" closed-reason )" "1|unauthenticated closed refused"
done

echo "-- 5. a second session of one client --"
rigThree="$( rigSessionFn AgentsToolsRigSession wss )"
rigFour="$( rigSessionFn AgentsToolsRigSession wss )"
rigCode AgentsToolsRigSessionAuthenticate "$rigThree" ada-desktop > /dev/null
rigAssert "the second proof of the same client: ok" "$( rigCode AgentsToolsRigSessionAuthenticate "$rigFour" ada-desktop )" "0|ok contact:ada"
rigAssert "the first session answers superseded at its next call, and is closed" "$( rigCode AgentsToolsRigSessionRequest "$rigThree" ) $( rigRecord "$rigThree" state ) $( rigRecord "$rigThree" closed-reason )" "1|superseded closed superseded"
rigAssert "the second goes on" "$( rigCode AgentsToolsRigSessionRequest "$rigFour" )" "0|ok contact:ada"

echo "-- 6. refused, the session as it was --"
rigFive="$( rigSessionFn AgentsToolsRigSession ssh )"
rigAssert "an unknown client" "$( rigCode AgentsToolsRigSessionAuthenticate "$rigFive" no-such-client ) $( rigRecord "$rigFive" state )" "1|refused connected"
rigAssert "a revoked client" "$( rigCode AgentsToolsRigSessionAuthenticate "$rigFive" ada-laptop-2 ) $( rigRecord "$rigFive" state )" "1|revoked connected"
rigAssert "a session already authenticated, by another client" "$( rigCode AgentsToolsRigSessionAuthenticate "$rigFour" ada-laptop-2 ) $( rigRecord "$rigFour" client-id )" "1|refused ada-desktop"
rigAssert "a session already closed" "$( rigCode AgentsToolsRigSessionAuthenticate "$rigOne" ada-desktop ) $( rigRecord "$rigOne" state )" "1|refused closed"
rigAssert "a session that is no session" "$( rigCode AgentsToolsRigSessionRequest 00000000-0000-0000-0000-000000000000 )" "1|unauthenticated"

echo "-- 7. an identity in every record --"
rigBad=""
for rigId in "$rigOne" "$rigTwo" "$rigThree" "$rigFour" "$rigFive" ; do
	[ -n "$( rigRecord "$rigId" identity )" ] || rigBad="$rigBad [$rigId]"
done
rigAssert "no record has an empty identity" "${rigBad:- every record has one}" " every record has one"

echo "-- 8. what the identity may not do --"
rigEnv bash "$rigTool" --collect-contact --id zed --name Zed --email zed@example.org --tier tier-owner --reached-by keeper-x > /dev/null
rigAssert "control: the same call at the console writes the contact and its tier" "$( sed -n 's/^tier: //p' "$rigData/contacts/persons/zed.md" 2> /dev/null )" "tier-owner"
rigSession="$rigFour"
rigEnv bash "$rigTool" --collect-contact --id yan --name Yan --email yan@example.org --tier tier-owner --reached-by keeper-x > /dev/null
rigAssert "inside a rig client’s session, the contact writes no contact and no tier" "$( [ -e "$rigData/contacts/persons/yan.md" ] && echo written || echo none )" "none"
rigIn="$rigTmp/key-a.pub" rigEnv bash "$rigTool" --collect-rig-client --contact ada --workspace "Third" > /dev/null
rigAssert "nor registers a key: the registering is the human-owner’s, and the identity is none" "$( ls "$rigData/contacts/rig-clients" | grep -c -F 'ada-third' || : )" "0"
rigSession="" rigIn=""

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
