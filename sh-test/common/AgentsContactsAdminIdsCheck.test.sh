#!/usr/bin/env bash
## Behavioural check on the contacts store's answer to the holding duty (AgentsToolsContactsQueryAdminIds, AgentsTools.ContactsQuery.decl.include, its `admin-ids` mode in
## AgentsContactsIndex.awk): the Slack accounts of the contacts of the tier-admin tier or above, and of no lower tier. The records are written by the store's own
## collect call, as the human-owner makes it. Held, over a rig store of four contacts:
##   1. A tier-admin contact's account and a tier-owner contact's account are answered, one a line.
##   2. REFUSING ROWS: a tier-client contact's account and a tier-contact contact's account are not.
##   3. A store with no contact answers nothing, and ends 0.
##   4. A contact who is suspended is not answered, whatever its tier.
## Red where the function is not there: the call ends in a missing function and answers nothing.
## Offline: the rig's own workspace and store, no Slack call is made.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsAdminIdsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigWs/.local/agents/members/human-owner" "$rigHome" "$rigData" || exit 1
printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_CHANNEL_MAGIC_TEAM=CRIG00001\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf -- '---\nname: human-owner\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/human-owner/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/human-owner/human-owner.basic.md"
rigEnv(){ ## the words to run, as a program of the rig, under the member given
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SPAWN_AGENT=human-owner "$@"
}
rigAdminIds(){ ## -- the accounts the store answers, space separated, or `missing` where the function is not there; a failed read ends the check
	local adminOut adminRc=0
	adminOut="$( rigEnv bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsQuery.decl.include" || exit 3 ; type AgentsToolsContactsQueryAdminIds > /dev/null 2>&1 || { echo missing ; exit 0 ; } ; AgentsToolsContactsQueryAdminIds' < /dev/null 2> "$rigTmp/admin.err" )" || adminRc=$?
	[ "$adminRc" = 0 ] || rigRefuse "the read of the admin accounts ended $adminRc: $( cat "$rigTmp/admin.err" )"
	rigAdminList="${adminOut//$'\n'/ }"
}

echo "-- 3. an empty store answers nothing --"
rigAdminIds
rigAssert "no contact, no account" "$rigAdminList" ""
echo "-- 1, 2. the admin and the owner are answered, the lower tiers are not --"
for rigWord in "tier-admin UADMIN001" "tier-owner UOWNER002" "tier-client UCLIENT03" "tier-contact UCONTACT4" ; do
	set -- $rigWord
	rigEnv bash "$rigTool" --collect-contact --id "c-$1" --name "C $1" --tier "$1" --slack "rig:$2" > "$rigTmp/collect.out" 2>&1 < /dev/null || rigRefuse "the store could not record the contact $1: $( tail -2 "$rigTmp/collect.out" )"
done
rigAdminIds
rigAssert "the accounts of the tier-admin and tier-owner contacts, and no other" "$rigAdminList" "UADMIN001 UOWNER002"
echo "-- 4. nor is one who is suspended --"
rigEnv bash "$rigTool" --collect-contact --id c-tier-admin --suspended yes > "$rigTmp/collect.out" 2>&1 < /dev/null || echo "  the contact was not suspended: $( tail -1 "$rigTmp/collect.out" )"
rigAdminIds
rigAssert "the account of the owner alone" "$rigAdminList" "UOWNER002"

if [ "$rigFails" -ne 0 ] ; then
	printf 'CONTACTS ADMIN IDS: FAILED, %d of %d assertions red\n' "$rigFails" "$(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'CONTACTS ADMIN IDS: OK (%d assertions, offline)\n' "$rigPasses"
