#!/usr/bin/env bash
## Behavioural check on the console’s pages that show who holds what, run rather than read, against the REAL dispatcher: the ask records on Pending Questions, the tiers per product on Products, the workspace and
## machine of a session, and the grants of one contact or one session.
## Held: Pending Questions lists each open ask with its scope, holders, answers so far and quorum state, read by the console operation `--manager-pending-reply-read`; its filter box keeps the asks of a scope, a contact or a
## product and shows the closed ones with who answered; the page of a selected ask says the same of it. Products carries a table of tiers per product, a row a contact, from `--manager-product-list`. A session list names
## the workspace and the machine of each session. `G` on a contact or a session opens a box of its grants from `--manager-grants-read`.
## `X` on a contact takes one of its standing grants back by `--revoke-permission`, and the others stay.
## Offline: a rig workspace and team-data store of this check’s own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenAuthorityViewsLiveCheck )" || exit 1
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
rigDrive(){ ## tag, driver lines on standard input -- the screen driven by them, its page read and shown at the end
	rigLiveWhere "$1"
	{
		printf 'turn\nwait list 10\n'
		cat
		printf 'get PAGE\nshow PAGE\n'
	} | rigLiveDrive
}
rigLines(){ ## drive, pattern -- how many lines of the frame of that drive match the pattern, as grep -E reads it
	grep -c -E -- "$2" "$rigTmp/screen-$1.out" || :
}
rigRecord(){ ## folder, id, front matter lines -- one ask record of the store named
	mkdir -p "$1" || rigRefuse "the records folder could not be made: $1"
	{ printf -- '---\n' ; printf '%s\n' "$3" ; printf -- '---\n\n# Ask\n\nMay I?\n' ; } > "$1/$2.md" || rigRefuse "a record of the rig could not be written: $2"
}

mkdir -p "$rigStore/contacts/persons" "$rigStore/contacts/organisations" "$rigStore/contacts/products" "$rigTmp/bin" "$rigWs/source/myx/proj.one"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$rigCommon" > "$rigTmp/bin/myx.common" ; chmod +x "$rigTmp/bin/myx.common"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: magic-team:product:alpha\n' > "$rigWs/source/myx/proj.one/project.inf"
printf -- '---\ntype: organisation\norganisation-id: acme\ndisplay-name: Acme\ndomain: acme.test\n---\n# Acme\n' > "$rigStore/contacts/organisations/acme.md"
printf -- '---\ntype: contact\ncontact-id: ada\ndisplay-name: Ada\ntier: tier-admin\nscope-tiers: alpha=tier-owner\n---\n# Ada\n' > "$rigStore/contacts/persons/ada.md"
printf -- '---\ntype: contact\ncontact-id: eve\ndisplay-name: Eve\nscope-tiers: alpha=tier-client\n---\n# Eve\n' > "$rigStore/contacts/persons/eve.md"
printf -- '---\ntype: product\nproduct-id: alpha\nname: Alpha\n---\n# Product: alpha\n' > "$rigStore/contacts/products/alpha.md"
rigNow="$( date '+%Y-%m-%d %H:%M %z' )"
rigRecord "$rigWs/.local/questions" ask-open "status: reply-pending
kind: decision
owner: magic-tester
address-to: human-owner
asked-at: $rigNow
request-scope: alpha
request-of: eve
holder: ada keeper-x D1 1.2 UA
holder: eve keeper-x D2 1.3 UB
holder-answer: ada yes $rigNow"
rigRecord "$rigWs/.local/questions" ask-done "status: reply-received
kind: decision
owner: magic-tester
address-to: human-owner
asked-at: $rigNow
request-scope: beta
request-of: ada
holder: ada keeper-x D1 1.4 UA
answered-by: ada
verdict: no
answered-at: $rigNow"

echo "-- 1. the ask records on Pending Questions --"
rigDrive pdopen <<'DRIVE'
at @pending
wait list 20
wait also 20
turn
DRIVE
rigAssert "the records were read by the console operation, with no filter" "$( rigLiveCalls '^--manager-pending-reply-read$' pdopen )" "1"
rigAssert "a table of the records, headed with scope, holders, answers and quorum" "$( rigLines pdopen 'SCOPE +HOLDERS +ANSWERS +QUORUM' )" "1"
rigAssert "the open ask: its scope, its holders, the answer so far and its quorum" "$( rigLines pdopen 'alpha +ada, eve +ada yes +open 1/2' )" "1"
rigAssert "the closed ask is not among the open ones" "$( rigLines pdopen ' beta ' )" "0"

rigDrive pdpage <<'DRIVE'
at @pending
wait list 20
wait also 20
turn
select ask-open
turn 2
DRIVE
rigAssert "the page of the selected ask says its scope, holders, answers and quorum" \
	"$( rigLines pdpage 'scope +alpha' ) $( rigLines pdpage 'holders +ada, eve' ) $( rigLines pdpage 'answers +ada yes' ) $( rigLines pdpage 'quorum +open 1/2' )" "1 1 1 1"

rigDrive pdclosed <<'DRIVE'
at @pending
wait list 20
wait also 20
turn
keys S
turn
keys TAB TAB TAB SPACE ENTER
turn
wait also 20
turn
DRIVE
rigAssert "the box asked for the closed records, once" "$( rigLiveCalls '^--manager-pending-reply-read --closed$' pdclosed )" "1"
rigAssert "a closed ask reads with who answered and its quorum" "$( rigLines pdclosed 'beta +ada +ada no +closed 1/1' )" "1"

rigDrive pdscope <<'DRIVE'
at @pending
wait list 20
wait also 20
turn
keys S
turn
keys b e t a ENTER
turn
wait also 20
turn
DRIVE
rigAssert "a scope typed in the box is the option of the call" "$( rigLiveCalls '^--manager-pending-reply-read --scope beta$' pdscope )" "1"
rigAssert "with nothing open at that scope the page says no record meets the filter" "$( rigLiveHolds pdscope 'No ask record meets the filter.' )" "yes"

echo "-- 2. the tiers per product on Products --"
rigDrive prtiers <<'DRIVE'
root magic-team
turn
at magic-team
turn
at @products
wait list 20
wait also 20
turn
DRIVE
rigAssert "the tiers were read by the console operation" "$( rigLiveCalls '^--manager-product-list$' prtiers )" "1"
rigAssert "a table of the tiers, a row a contact of a product" "$( rigLines prtiers 'PRODUCT +CONTACT +TIER +VIA' )" "1"
rigAssert "each contact by its tier at the product and where it comes from" "$( rigLines prtiers 'alpha +ada +tier-owner +product' ) $( rigLines prtiers 'alpha +eve +tier-client +product' )" "1 1"

echo "-- 3. the workspace and the machine of a session --"
rigLiveSession rig-live-1
rigDrive sessions <<'DRIVE'
at @activity active-sessions
wait sessions 120
turn 3
DRIVE
rigAssert "the table of sessions is headed with workspace and machine" "$( rigLines sessions 'MEMBERS +WORKSPACE +MACHINE' )" "1"
rigAssert "the session names the workspace of its run" "$( rigLines sessions 'ws-live-rig' )" "1"

echo "-- 4. the grants of a contact and of a session --"
( cd "$rigWs" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" \
	bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd ada "contact:Read:/rig/x/**:human-owner:20261223T000000Z" "/rig/x/**"' ) > /dev/null \
	|| rigRefuse "the grant of the rig could not be written"
rigDrive grcontact <<'DRIVE'
root magic-team
turn
at magic-team
turn
at @contacts
waitrows 4 20
select ada
turn
keys G
turn
wait plan 20
turn
DRIVE
rigAssert "G on a contact asked the grants of that contact, once" "$( rigLiveCalls '^--manager-grants-read contact ada$' grcontact )" "1"
rigAssert "the box holds the grant: tool, target and holder" "$( rigLiveHolds grcontact '/rig/x/**' ) $( rigLiveHolds grcontact 'contact:ada' )" "yes yes"

rigDrive grsession <<'DRIVE'
at @activity active-sessions
wait sessions 120
turn 3
select rig-live-1
turn 2
keys G
turn
wait plan 20
turn
DRIVE
rigAssert "G on a session asked the grants of that session, once" "$( rigLiveCalls '^--manager-grants-read session rig-live-1$' grsession )" "1"
rigAssert "a session with no grant says so" "$( rigLiveHolds grsession 'No grant is held.' )" "yes"

echo "-- 5. a grant of a contact is taken back --"
( cd "$rigWs" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" \
	bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd ada "contact:Edit:/rig/x/**:human-owner:20261223T000000Z" "/rig/x/**"' ) > /dev/null \
	|| rigRefuse "the second grant of the rig could not be written"
rigDrive grrevoke <<'DRIVE'
root magic-team
turn
at magic-team
turn
at @contacts
waitrows 4 20
select ada
turn
keys X
turn
wait plan 20
turn
get opened
keys DOWN ENTER
wait action 30
get done
DRIVE
rigAssert "X on a contact offers its grants to pick from, and none is picked" "$( rigLiveHolds grrevoke 'Read /rig/x/**' ) $( rigLiveHolds grrevoke 'nothing picked yet' )" "yes yes"
rigAssert "the one picked is taken back by one call that names its tool and target" "$( rigLiveCalls '^--revoke-permission --contact ada --tool Read --target /rig/x/' grrevoke )" "1"
rigAssert "the record keeps the other grant alone" "$( grep '^allows:' "$rigStore/contacts/persons/ada.md" )" "allows: contact:Edit:/rig/x/**:human-owner:20261223T000000Z"
rigAssert "the screen says what was taken back" "$( rigLiveHolds grrevoke 'taken back: Read /rig/x/**' )" "yes"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN AUTHORITY VIEWS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_AUTHORITY_VIEWS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
