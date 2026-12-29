#!/usr/bin/env bash
## Behavioural check on the console's writes of a contact's tiers and keywords, run rather than read, against a rig workspace built here:
## `--manager-contact-tier <id> [--tier <t>] [--scope-tier <scope>=<tier>]... [--plan]` and `--manager-contact-keyword <id> give|take <keyword> [--plan]`.
## Held: a row `tier <team or scope> <tier now> <tier asked>` for each tier named; with `--plan` nothing is written; without it the record holds the new tiers, its `reached-by` is as it was and its log names who wrote.
## Who may write: the human-owner's console account. Refused, rc 1, nothing written and nothing asked: any other account, with `--plan` too; a rig client's session and a member's session (the family's own rule);
## a contact nobody recorded; a word that is no tier; a scope that is no scope word; no tier at all.
## Offline; only the rig's own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerContactTierCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/sessions" "$rigTmp/home" "$rigData/contacts/persons" || rigRefuse "the rig could not be made"
rigAcct="$( id -un )"
rigOwnerIs(){ ## account
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$1" > "$rigWs/.local/.agents/magic-team.agent.env"
}
rigPerson(){ ## id, tier, scope tiers, organisation -- written by the store's own writer
	( set +u ; . "$rigPackage/sh-lib/contacts/AgentsTools.ContactsRecord.decl.include" ; AgentsToolsContactsRecordPersonRead none || : ; crId="$1" crName="$1" crTier="$2" crScopeTiers="$3" crOrg="$4" crReached=keeper-x ; AgentsToolsContactsRecordPersonText ) > "$rigData/contacts/persons/$1.md" || rigRefuse "the record of $1 could not be written"
}
rigPerson ada tier-client "farm=tier-client" ""
rigPerson fay "" "-" acme
mkdir -p "$rigWs/.local/agents/sessions/s-farm"
( set +u ; MMDAPP="$rigWs" ; . "$rigPackage/sh-lib/rig/AgentsTools.RigSession.decl.include" ; rssCarrier=ssh rssState=authenticated rssIdentity=contact:t-farm rssOpened=2026-12-24T10:00:00Z ; AgentsToolsRigSessionWrite s-farm ) || rigRefuse "the rig client's session could not be written"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigSessionId="" rigMember="" rigInject=""
rigRun(){ ## words... -- one dispatcher call as a clean child of the workspace: rc in rigRc, stdout in out, stderr in err
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" ${rigSessionId:+MDAT_SESSION_ID="$rigSessionId"} ${rigMember:+MDAT_SPAWN_AGENT="$rigMember"} ${rigInject:+contactsConsoleWriter="$rigInject"} \
		bash "$rigTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigRoleBrings(){ ## role, keyword -- a setting of the rig, by the store's own writer
	( set +u ; export MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" crKeywords=""
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRecord.decl.include" && AgentsToolsContactsRecord rig \
			&& . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRole.decl.include" && AgentsToolsContactsRoleWrite rig "$1" "$2" give ) || rigRefuse "the setting of $1 could not be written"
}
rigOut(){ tr '\t\n' ' |' < "$rigTmp/out" ; }
rigField(){ ## id, key -- the value of one front matter line, or a hyphen
	local fieldValue
	fieldValue="$( sed -n "s/^$2: //p" "$rigData/contacts/persons/$1.md" )"
	printf '%s\n' "${fieldValue:--}"
}
rigSums(){ ( cd "$rigData" && find . -type f -exec cksum {} + | LC_ALL=C sort | cksum ) ; }
rigAsked(){ ## -- how many ask records and pending questions there are
	find "$rigWs/.local/questions" -type f -name '*.md' 2> /dev/null | wc -l | tr -d ' '
}
rigRefused(){ ## what, words... -- rc 1, nothing on stdout, an error said, nothing changed, nothing asked
	local refusedWhat="$1" refusedBefore
	shift
	refusedBefore="$( rigSums )"
	rigRun "$@"
	rigAssert "$refusedWhat" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" ) $( [ "$( rigSums )" = "$refusedBefore" ] && printf same || printf changed ) $( rigAsked )" "1 0 1 same 0"
}

rigOwnerIs "$rigAcct"
echo "-- 1. the plan of the human-owner: the rows, and nothing written --"
rigBefore="$( rigSums )"
rigRun --manager-contact-tier ada --tier tier-admin --scope-tier farm=tier-owner --scope-tier rmm2=tier-contact --plan
rigAssert "a row a tier named: team or scope, the tier now, the tier asked" "$rigRc $( rigOut )" "0 tier team tier-client tier-admin|tier farm tier-client tier-owner|tier rmm2 tier-client tier-contact|"
rigAssert "the plan wrote nothing" "$( rigSums )" "$rigBefore"
rigRun --manager-contact-tier fay --scope-tier farm=tier-client --plan
rigAssert "a member of an organisation with no tier stands at tier-contact" "$rigRc $( rigOut )" "0 tier farm tier-contact tier-client|"

echo "-- 2. the write: the record holds the tiers, its reached-by stays, its log names who wrote --"
rigRun --manager-contact-tier ada --tier tier-admin --scope-tier farm=tier-owner
rigAssert "the rows, then the contact updated" "$rigRc $( rigOut )" "0 tier team tier-client tier-admin|tier farm tier-client tier-owner|CONTACT: ada updated|"
rigAssert "the record holds both tiers, and reached-by is as it was" "$( rigField ada tier ) $( rigField ada scope-tiers ) $( rigField ada reached-by )" "tier-admin farm=tier-owner keeper-x"
rigAssert "the log names the person at the console" "$( grep -c -- "-- user-$rigAcct -- changed: tier (was: tier-client), scope-tier farm (was: tier-client)" "$rigData/contacts/persons/ada.md" )" "1"

echo "-- 3. who may not: nothing written, nothing asked --"
rigOwnerIs "someone-else-rig"
rigRefused "a console account that is not the owner's writes no tier" --manager-contact-tier ada --tier tier-client
rigRefused "and is shown no plan of one" --manager-contact-tier ada --scope-tier farm=tier-client --plan
rigOwnerIs "$rigAcct"

echo "-- 4. a rig client's session is refused by the family, one that owns the scope too; its way is --collect-contact --"
rigSessionId=s-farm
rigRun --manager-contact-tier ada --scope-tier farm=tier-contact
rigAssert "a rig client's session writes nothing here" "$rigRc $( grep -c "the console's own" "$rigTmp/err" ) $( rigField ada scope-tiers )" "1 1 farm=tier-owner"
rigSessionId=""

echo "-- 5. refused --"
rigRefused "a contact nobody recorded is not made" --manager-contact-tier nobody --tier tier-client
rigRefused "a word that is no tier" --manager-contact-tier ada --tier gold
rigRefused "a scope that is no scope word" --manager-contact-tier ada --scope-tier 'a b=tier-client'
rigRefused "no tier at all" --manager-contact-tier ada --plan
rigRefused "another option" --manager-contact-tier ada --note words
rigMember=magic-coordinator
rigRun --manager-contact-tier ada --tier tier-client
rigAssert "a member's session is refused: the operation is the console's" "$rigRc $( rigField ada tier )" "1 tier-admin"

rigMember=""
echo "-- 6. a keyword of a contact, given and taken --"
rigRun --manager-contact-keyword ada give login:ada
rigAssert "a keyword is given, and reached-by is as it was" "$rigRc $( rigOut ) $( rigField ada keywords ) $( rigField ada reached-by )" "0 CONTACT: ada updated| login:ada keeper-x"
rigAssert "the log names the person at the console" "$( grep -c -- "-- user-$rigAcct -- changed: keywords (was: none)" "$rigData/contacts/persons/ada.md" )" "1"
rigRun --manager-contact-keyword ada give role:care
rigAssert "a second one stands beside it" "$rigRc $( rigField ada keywords )" "0 login:ada, role:care"
rigRun --manager-team-data-contacts
rigAssert "the row of the contact ends with its keywords, and that of one with none with a hyphen" "$( awk -F'\t' '$1 == "contact" { printf "%s=%s|", $2, $8 ; }' "$rigTmp/out" )" "ada=login:ada, role:care|fay=-|"
rigRoleBrings role:night role:reader
rigRoleBrings role:care role:reader
rigBefore="$( rigSums )"
rigRun --manager-contact-keyword ada take role:care --plan
rigAssert "the plan of one that is taken: what goes with it" "$rigRc $( rigOut )" "0 change role role:reader held - role:reader |"
rigRun --manager-contact-keyword ada give role:night --plan
rigAssert "the plan of one that brings what is held already is empty" "$rigRc $( rigOut )" "0 "
rigRun --manager-contact-keyword fay give role:night --plan
rigAssert "the plan of one that is given: what comes with it" "$rigRc $( rigOut )" "0 change role role:reader - held role:reader |"
rigAssert "a plan wrote nothing" "$( rigSums )" "$rigBefore"
rigRun --manager-contact-keyword ada take login:ada
rigAssert "one is taken, and the other stays" "$rigRc $( rigOut ) $( rigField ada keywords )" "0 CONTACT: ada updated| role:care"
rigRefused "a contact nobody recorded is not made" --manager-contact-keyword nobody give login:ada
rigRefused "a word that is no keyword" --manager-contact-keyword ada give 'a b'
rigRefused "an act that is neither give nor take" --manager-contact-keyword ada drop role:care
rigRefused "no keyword at all" --manager-contact-keyword ada give
rigRefused "an empty keyword" --manager-contact-keyword ada take ''
rigRefused "a word after the keyword" --manager-contact-keyword ada give role:one role:two
rigRefused "a word after the plan" --manager-contact-keyword ada give role:one --plan role:two
rigRefused "the plan of a contact nobody recorded" --manager-contact-keyword nobody give role:one --plan
rigRefused "the plan of a word that is no keyword" --manager-contact-keyword ada give 'a b' --plan
rigOwnerIs "someone-else-rig"
rigRefused "a console account that is not the owner's gives no keyword" --manager-contact-keyword ada give role:night
rigRefused "and is shown no plan of one" --manager-contact-keyword ada give role:night --plan
rigOwnerIs "$rigAcct"
rigMember=magic-coordinator
rigRun --manager-contact-keyword ada give role:night
rigAssert "a member's session is refused: the operation is the console's" "$rigRc $( rigField ada keywords )" "1 role:care"

echo "-- 7. the console's writer is never taken from the environment: a member's collect stays the member's --"
rigMember=keeper-y rigInject=user-forged rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRun --collect-contact --id ada --note words
rigAssert "the member is in reached-by and the log names the member" "$rigRc $( rigField ada reached-by | grep -c keeper-y ) $( grep -c -- '-- keeper-y -- note: words' "$rigData/contacts/persons/ada.md" ) $( grep -c user-forged "$rigData/contacts/persons/ada.md" )" "0 1 1 0"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER CONTACT TIER CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_CONTACT_TIER: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
