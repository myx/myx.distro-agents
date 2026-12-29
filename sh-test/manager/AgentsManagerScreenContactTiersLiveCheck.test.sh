#!/usr/bin/env bash
## Behavioural check on the tiers of the Contacts root of the console’s Magic Team block, run rather than read: its per-scope tier table and the page of one contact, both made from the rows
## `--manager-team-data-contacts` already returns (the tier of each contact for the team, and its project and product tiers).
## Held: the page of Contacts carries a table of scope tiers, a row a scope entry with the scope, the contact and the tier, and names no holder derived from them; with no scope tier recorded it carries no such table; a suspended contact has that word for its tier and no scope tier; the page of
## a selected contact says its tier for the team and its tier at each scope; the Holders by scope level of Contacts lists the team and each scope with an entry, and the page of a scope is the table of the holders
## `--manager-team-data-holders <scope>` names, asked once, never the tool of the contacts. The tiers of the first three are read from `--manager-team-data-contacts`, asked once.
## `e` on a contact opens the form of one tier of it; its plan (`--manager-contact-tier ... --plan`) is shown first, and only the word typed whole writes it, by the same operation.
## `k` on a contact opens the form of its keywords: one is typed and given, or one it holds is taken away; its plan (`--manager-contact-keyword ... --plan`) says first what that changes, and Write there writes it; the page of the contact says them.
## Offline: a rig workspace and team-data store of this check’s own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenContactTiersLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigDrive(){ ## tag, keys -- the screen at the Contacts root, the keys pressed there, the frame shown
	rigLiveWhere "$1"
	{
		printf 'turn\nwait list 10\nroot magic-team\nturn\nat magic-team\nturn\n'
		printf 'at @contacts\nwait list 20\nturn\n'
		[ -z "$2" ] || printf 'keys %s\nturn\n' "$2"
		printf 'rowids IDS\nget PAGE\nshow PAGE\n'
	} | rigLiveDrive
}
rigLines(){ ## drive, pattern -- how many lines of the frame of that drive match the pattern, as grep -E reads it
	grep -c -E -- "$2" "$rigTmp/screen-$1.out" || :
}

echo "-- 1. no scope tier recorded: no table of them --"
mkdir -p "$rigStore/contacts/persons" "$rigStore/contacts/organisations"
printf -- '---\ntype: organisation\norganisation-id: acme\ndisplay-name: Acme\ndomain: acme.test\n---\n# Acme\n' > "$rigStore/contacts/organisations/acme.md"
printf -- '---\ntype: contact\ncontact-id: boss\ndisplay-name: Boss\ntier: tier-owner\nscope-tiers: -\n---\n# Boss\n' > "$rigStore/contacts/persons/boss.md"
rigDrive ctnone ""
rigAssert "the page holds the contact and its team tier, and no table of scope tiers" "$( rigLiveHolds ctnone 'tier-owner' ) $( rigLines ctnone 'SCOPE +CONTACT +TIER' )" "yes 0"

echo "-- 2. scope tiers recorded: a table of them, a row each --"
printf -- '---\ntype: contact\ncontact-id: ada\ndisplay-name: Ada\ntier: tier-admin\nscope-tiers: rmm2=tier-client,farm=tier-owner\n---\n# Ada\n' > "$rigStore/contacts/persons/ada.md"
printf -- '---\ntype: contact\ncontact-id: eve\ndisplay-name: Eve\nscope-tiers: rmm2=tier-admin\n---\n# Eve\n' > "$rigStore/contacts/persons/eve.md"
( set +u ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRecord.decl.include" ; AgentsToolsContactsRecordPersonRead none || : ; crId=zoe crName=Zoe crSuspended=yes crTier=tier-owner crScopeTiers=yard=tier-client ; AgentsToolsContactsRecordPersonText ) > "$rigStore/contacts/persons/zoe.md"
rigDrive ctrows ""
rigAssert "the page holds one table of scope tiers, headed SCOPE, CONTACT and TIER" "$( rigLines ctrows 'SCOPE +CONTACT +TIER' )" "1"
rigAssert "a row a scope entry, in the order of the scopes then of the contacts: the scope, the contact, the tier" \
	"$( rigLines ctrows 'farm +Ada +tier-owner' ) $( rigLines ctrows 'rmm2 +Ada +tier-client' ) $( rigLines ctrows 'rmm2 +Eve +tier-admin' )" "1 1 1"
rigAssert "a contact with no scope tier has its one row of the people table, and none in the table of scope tiers" "$( rigLines ctrows 'Boss +- +- +tier-owner' ) $( rigLines ctrows 'Boss +tier-owner +-' )" "1 0"
rigAssert "a suspended contact has that word for its tier, and no scope of it is there" "$( rigLines ctrows 'Zoe +- +- +suspended +-' ) $( rigLines ctrows 'yard' )" "1 0"
rigAssert "the page asked the operation of the real dispatcher once, and no other operation about contacts" "$( rigLiveCalls '^--manager-team-data-contacts$' ctrows ) $( rigLiveCalls 'contact|holder|tier' ctrows )" "1 1"

echo "-- 3. the page of one contact: its tier for the team and at each scope --"
rigDrive ctpage "DOWN DOWN DOWN DOWN"
rigAssert "the selected row is Ada" "$( rigLiveVal PAGE selected ctpage )" "ada"
rigAssert "its page says its tier for the team, and its tier at each scope" \
	"$( rigLines ctpage 'team tier +tier-admin' ) $( rigLines ctpage 'tier at farm +tier-owner' ) $( rigLines ctpage 'tier at rmm2 +tier-client' )" "1 1 1"
rigAssert "its page names no tier of Eve: a contact’s page is its own" "$( rigLines ctpage 'tier at rmm2 +tier-admin' )" "0"
rigAssert "the page asked no further operation to show the contact" "$( rigLiveCalls '^--manager-team-data-contacts$' ctpage )" "1"

rigDriveHolders(){ ## tag, keys -- the screen at the holders of Contacts, the keys pressed there, the frame shown once the read of the selected scope has come
	rigLiveWhere "$1"
	{
		printf 'turn\nwait list 10\nroot magic-team\nturn\nat magic-team\nturn\n'
		printf 'at @contacts holders\nwait list 20\nturn\nrowids IDS\n'
		[ -z "$2" ] || printf 'keys %s\nturn\nwait focus 20\nturn\n' "$2"
		printf 'get PAGE\nshow PAGE\n'
	} | rigLiveDrive
}

echo "-- 4. the holders of a scope: the one rule, read by the console operation --"
rigDriveHolders hdscopes ""
rigAssert "the holders level lists the team and each scope a contact holds an entry for, by name" "$( sed -n 's/^IDS=//p' "$rigTmp/screen-hdscopes.out" | sed -n 1p )" ".. team farm rmm2"
rigDriveHolders hdscope "DOWN DOWN DOWN"
rigAssert "the selected row is rmm2" "$( rigLiveVal PAGE selected hdscope )" "rmm2"
rigAssert "its page is a table of holders headed HOLDER, TIER and VIA, a row a contact that holds there, by the entry of the scope" \
	"$( rigLines hdscope 'HOLDER +TIER +VIA' ) $( rigLines hdscope 'ada +tier-client +rmm2' ) $( rigLines hdscope 'boss +tier-owner +team' ) $( rigLines hdscope 'eve +tier-admin +rmm2' )" "1 1 1 1"
rigAssert "the page asked the holders operation of the real dispatcher for that scope once, and never the tool of the contacts" "$( rigLiveCalls '^--manager-team-data-holders rmm2$' hdscope ) $( rigLiveCalls 'contact-holders' hdscope )" "1 0"
rigDriveHolders hdteam "DOWN"
rigAssert "the team: the contacts that hold at least tier-contact for the team, and no entry of a scope" "$( rigLines hdteam 'ada +tier-admin +team' ) $( rigLines hdteam 'boss +tier-owner +team' ) $( rigLines hdteam 'eve +tier' )" "1 1 0"

echo "-- 5. a tier written from the page: the plan is read first, and the word typed whole writes it --"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
rigDriveWrite(){ ## tag, keys pressed in the plan's dialog
	rigLiveWhere "$1"
	{
		printf 'turn\nwait list 10\nroot magic-team\nturn\nat magic-team\nturn\n'
		printf 'at @contacts\nwait list 20\nturn\nselect ada\nturn\n'
		printf 'keys e\nturn\nget FORM\n'
		printf 'keys f a r m TAB UP SPACE ENTER\nturn\nwait plan 120\nturn 3\nget PLAN\nshow PLAN\n'
		printf 'keys %s\nturn 3\nwait action 120\nwait list 20\nturn 4\nget DONE\nshow DONE\n' "$2"
	} | rigLiveDrive
}
rigDriveWrite twempty "ENTER"
rigAssert "e on a contact opens the form of its tier" "$( rigLiveVal FORM dialog twempty )" "contact-tier:scope|"
rigAssert "its plan is read from the dispatcher and shown before anything is written" "$( rigLiveCalls '^--manager-contact-tier ada --scope-tier farm=tier-client --plan$' twempty ) $( rigLines twempty '^PLAN[|].*farm +tier-owner +-> +tier-client' )" "1 1"
rigAssert "Enter with no word typed writes nothing" "$( rigLiveCalls '^--manager-contact-tier ada --scope-tier farm=tier-client$' twempty ) $( grep -c '^scope-tiers: rmm2=tier-client,farm=tier-owner$' "$rigStore/contacts/persons/ada.md" )" "0 1"
rigDriveWrite twyes "y e s ENTER"
rigAssert "the word yes and Enter asks for the write once" "$( rigLiveCalls '^--manager-contact-tier ada --scope-tier farm=tier-client$' twyes )" "1"
rigAssert "and the record holds the tier" "$( grep -c '^scope-tiers: rmm2=tier-client,farm=tier-client$' "$rigStore/contacts/persons/ada.md" )" "1"

echo "-- 6. the keywords of a contact: read, given and taken on its page --"
rigRoleBrings(){ ## role, keyword -- a setting of the rig, by the store's own writer
	( set +u ; export MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigStore" crKeywords=""
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRecord.decl.include" && AgentsToolsContactsRecord rig \
			&& . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRole.decl.include" && AgentsToolsContactsRoleWrite rig "$1" "$2" give ) || rigRefuse "the setting of $1 could not be written"
}
rigDriveWord(){ ## tag, keys pressed in the form, keys pressed in its plan where one comes -- the form of the keywords of Ada, its plan, and the page once the write has come back
	rigLiveWhere "$1"
	{
		printf 'turn\nwait list 10\nroot magic-team\nturn\nat magic-team\nturn\n'
		printf 'at @contacts\nwait list 20\nturn\nselect ada\nturn\nshow BEFORE\n'
		printf 'keys k\nturn\nget FORM\nshow FORM\n'
		printf 'keys %s\nturn 3\n' "$2"
		[ -z "${3:-}" ] || printf 'wait plan 120\nturn 3\nget PLAN\nshow PLAN\nkeys %s\nturn 3\n' "$3"
		printf 'wait action 120\nwait list 20\nturn 4\nget DONE\nshow DONE\n'
	} | rigLiveDrive
}
rigRoleBrings role:care role:reader
rigDriveWord kwnone "ENTER"
rigAssert "k on a contact opens the form of its keywords" "$( rigLiveVal FORM dialog kwnone )" "contact-keyword:keyword|"
rigAssert "a contact with no keyword has no line of them, and with no keyword typed nothing is written" "$( rigLines kwnone '^BEFORE[|].*keywords' ) $( rigLiveCalls '^--manager-contact-keyword' kwnone )" "0 0"
rigDriveWord kwleft "r o l e : c a r e ENTER" "ESC"
rigAssert "the plan of the keyword typed is read, and says what comes with it" "$( rigLiveCalls '^--manager-contact-keyword ada give role:care --plan$' kwleft ) $( rigLiveVal PLAN dialog kwleft | cut -d: -f1 ) $( rigLines kwleft '^PLAN[|].*role:reader +comes too' )" "1 contact-keyword-plan 1"
rigAssert "Esc there writes nothing" "$( rigLiveCalls '^--manager-contact-keyword ada give role:care$' kwleft ) $( grep -c '^keywords:' "$rigStore/contacts/persons/ada.md" )" "0 0"
rigDriveWord kwplain "l o g i n : a d a ENTER" "ESC"
rigAssert "a keyword that brings nothing says so" "$( rigLines kwplain '^PLAN[|].*Nothing else changes by it' ) $( rigLines kwplain '^PLAN[|].*comes too' )" "1 0"
rigDriveWord kwbad "a SPACE b ENTER" "ENTER"
rigAssert "a plan that is refused says why, and Write writes nothing" "$( rigLines kwbad '^PLAN[|].*Nothing is written: ' ) $( rigLiveCalls '^--manager-contact-keyword ada give a b$' kwbad ) $( rigLiveVal DONE dialog kwbad | cut -d: -f1 )" "1 0 contact-keyword-plan"
rigDriveWord kwgive "r o l e : c a r e ENTER" "ENTER"
rigAssert "the keyword typed is given by one call" "$( rigLiveCalls '^--manager-contact-keyword ada give role:care$' kwgive ) $( grep -c '^keywords: role:care$' "$rigStore/contacts/persons/ada.md" )" "1 1"
rigDriveWord kwboth "r o l e : n i g h t TAB DOWN SPACE ENTER"
rigAssert "a keyword typed while another is chosen to be taken away writes nothing, and the form stays" "$( rigLiveCalls '^--manager-contact-keyword' kwboth ) $( grep -c '^keywords: role:care$' "$rigStore/contacts/persons/ada.md" ) $( rigLiveVal DONE dialog kwboth | cut -d: -f1 )" "0 1 contact-keyword"
rigDriveWord kwtake "TAB DOWN SPACE ENTER" "ENTER"
rigAssert "the page of the contact says its keywords, and the form offers to take each away" "$( rigLines kwtake '^BEFORE[|].*keywords +role:care' ) $( rigLines kwtake '^FORM[|].*Take away role:care' )" "1 1"
rigAssert "its plan says what goes with it" "$( rigLines kwtake '^PLAN[|].*role:reader +goes too' )" "1"
rigAssert "the one chosen is taken away by one call" "$( rigLiveCalls '^--manager-contact-keyword ada take role:care$' kwtake ) $( grep -c '^keywords:' "$rigStore/contacts/persons/ada.md" )" "1 0"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN CONTACT TIERS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_CONTACT_TIERS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
