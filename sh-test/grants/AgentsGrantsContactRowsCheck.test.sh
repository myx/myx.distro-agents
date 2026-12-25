#!/usr/bin/env bash
## Behavioural check on the rows of a contact in the grants index (AgentsToolsGrantsMemberRows, sh-lib/grants/AgentsTools.Grants.decl.include).
## The index names a team member in every row, a bare name that cannot carry a colon, so a grantee `contact:<id>` has no row in it and the
## rig gate asked for them on every call of a contact (AgentsToolsPermissionStandingDenied). Held:
##   1. A CONTACT HAS NO ROWS, and the index is not asked for: the index ensure is never called for the name.
##   2. A TEAM MEMBER IS READ AS BEFORE: the index ensure is called, and the rows are exactly the member's rows.
##   3. A NAME THAT ONLY STARTS LIKE A CONTACT (`contactor`) is a member name and is read as in 2.
## Offline, on a rig index; the index ensure is stubbed and counts its calls, so only the rows' read is measured.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigInclude="$( grep -l -E '^AgentsToolsGrantsMemberRows\(\)[{]' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include 2> /dev/null )"
case "$rigInclude" in ''|*$'\n'*) rigRefuse "AgentsToolsGrantsMemberRows is defined in no one include of sh-lib/*/: ${rigInclude:-none}" ;; esac
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsGrantsContactRowsCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$rigInclude" || rigRefuse "the grants include does not load"
type AgentsToolsGrantsMemberRows > /dev/null 2>&1 || rigRefuse "AgentsToolsGrantsMemberRows is not in $rigInclude"
rigIndex="$rigTmp/grants.index"
## The index freshness is the generator's own question: here the rig's index is the current one, and every call of it is logged.
AgentsToolsGrantsIndexEnsure(){ printf 'called\n' >> "$rigTmp/ensure.log" ; agentsGrantsIndexFile="$rigIndex" ; agentsGrantsIndexText="" ; return 0 ; }
printf 'rig-alpha\tread\t/rig/a/**\t/rig/a/*\tstanding\n' > "$rigIndex"
printf 'contactor\tread\t/rig/c/**\t/rig/c/*\tstanding\n' >> "$rigIndex"
printf '*\tread\t/rig/all/**\t/rig/all/*\tstanding\n' >> "$rigIndex"

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigCalls(){ ## the number of index ensure calls since the last reset
	if [ -s "$rigTmp/ensure.log" ] ; then wc -l < "$rigTmp/ensure.log" | LC_ALL=C tr -d ' ' ; else printf '0' ; fi
}

echo "-- 1. a contact has no rows and the index is not asked for --"
: > "$rigTmp/ensure.log"
rigGot="$( AgentsToolsGrantsMemberRows "$rigTmp" contact:rig-person )"
rigAssert "the index ensure was not called" "$( rigCalls )" "0"
rigAssert "there are no rows" "$rigGot" ""

echo "-- 2. a team member is read as before --"
: > "$rigTmp/ensure.log"
rigGot="$( AgentsToolsGrantsMemberRows "$rigTmp" rig-alpha )"
rigAssert "the index ensure was called once" "$( rigCalls )" "1"
rigAssert "the rows are the member's rows" "$rigGot" "$( printf 'read\t/rig/a/**\t/rig/a/*\tstanding' )"

echo "-- 3. a name that only starts like a contact is a member --"
: > "$rigTmp/ensure.log"
rigGot="$( AgentsToolsGrantsMemberRows "$rigTmp" contactor )"
rigAssert "the index ensure was called once" "$( rigCalls )" "1"
rigAssert "the rows are the member's rows" "$rigGot" "$( printf 'read\t/rig/c/**\t/rig/c/*\tstanding' )"

if [ "$rigFail" -gt 0 ] ; then
	echo "⛔ GRANTS CONTACT ROWS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
echo "GRANTS_CONTACT_ROWS: OK ($rigPass assertions, offline)"
