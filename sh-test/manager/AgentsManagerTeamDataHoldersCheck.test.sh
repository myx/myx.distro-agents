#!/usr/bin/env bash
## Behavioural check on the read-only operation of the console’s Contacts store that names who holds a tier at a scope, run rather than read, against a rig workspace built here:
## `--manager-team-data-holders [<scope>]`.
## Held: the store’s row (`store holders present <count> <scope or team>`), then a row for each contact that holds at least tier-contact there (`holder <contact id> <its highest tier there> <team or the scope>`), in the order of
## the ids; the rows are those of the one holds rule (`--contact-holders`), so a contact whose own entry for the scope is lower than its team tier stands at the lower, a member of an organisation with no tier of its own holds
## tier-contact, and a contact at tier-moot holds none; the word `team`, or no word, is the team; a store that is not there says so in its one row, rc 0. Refused in one line, rc 1, nothing on stdout: a word that is no scope word.
## Only a read: no file of the team data is made, changed or removed. Offline; only the rig’s own tree is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerTeamDataHoldersCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigSkills="$rigTmp/skills" ; rigStore="$rigTmp/store" ; rigBare="$rigTmp/store-bare"
mkdir -p "$rigWs/.local/.agents" "$rigHome" "$rigSkills/keeper-rig" "$rigStore/contacts/persons" "$rigBare"
printf -- '---\nname: keeper-rig\n---\n# keeper-rig\n' > "$rigSkills/keeper-rig/SKILL.md"
printf 'armed\n' > "$rigSkills/keeper-rig/keeper-rig.basic.md"
rigPerson(){ ## id, tier, scope tiers, organisation
	{ printf -- '---\ntype: contact\ncontact-id: %s\ndisplay-name: %s\n' "$1" "$1" ; [ -z "$2" ] || printf 'tier: %s\n' "$2" ; printf 'scope-tiers: %s\n' "$3" ; [ -z "$4" ] || printf 'organisation: %s\n' "$4" ; printf -- '---\n# %s\n' "$1" ; } > "$rigStore/contacts/persons/$1.md"
}
rigPerson boss tier-owner "-" ""
rigPerson ada tier-admin "rmm2=tier-client,myx/proj.one=tier-owner" ""
rigPerson fay "" "-" acme
rigPerson dee tier-moot "-" ""

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigRun(){ ## data root, words... -- one dispatcher call from the rig workspace; rc in rigRc, stdout in out, stderr in err
	local runData="$1" ; shift
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_DATA_ROOT="$runData" \
		bash "$rigTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigOut(){ ## -- the last stdout, TAB written as a space, a line a `|`
	tr '\t\n' ' |' < "$rigTmp/out"
}
rigSums(){ ## -- every file of the team data as one sum
	( cd "$rigTmp" && find store -type f -exec cksum {} + | LC_ALL=C sort | cksum )
}
rigBefore="$( rigSums )"

echo "-- 1. the team --"
rigRun "$rigStore" --manager-team-data-holders
rigAssert "the store row, then a row a contact that holds tier-contact or more, by id: an organisation member with no tier of its own at tier-contact, tier-moot left out" "$rigRc $( rigOut )" "0 store holders present 3 team|holder ada tier-admin team|holder boss tier-owner team|holder fay tier-contact team|"
rigRun "$rigStore" --manager-team-data-holders team
rigAssert "the word team is the team" "$rigRc $( rigOut )" "0 store holders present 3 team|holder ada tier-admin team|holder boss tier-owner team|holder fay tier-contact team|"

echo "-- 2. a scope: the entry of the scope decides --"
rigRun "$rigStore" --manager-team-data-holders rmm2
rigAssert "a contact whose own entry for the scope is lower than its team tier stands at the lower" "$rigRc $( rigOut )" "0 store holders present 3 rmm2|holder ada tier-client rmm2|holder boss tier-owner team|holder fay tier-contact team|"
rigRun "$rigStore" --manager-team-data-holders myx/proj.one
rigAssert "a project id with a slash is a scope word, and an entry above the team tier is held" "$rigRc $( rigOut )" "0 store holders present 3 myx/proj.one|holder ada tier-owner myx/proj.one|holder boss tier-owner team|holder fay tier-contact team|"
rigRun "$rigStore" --manager-team-data-holders nowhere-scope
rigAssert "a scope no contact has an entry for takes the team tiers" "$rigRc $( rigOut )" "0 store holders present 3 nowhere-scope|holder ada tier-admin team|holder boss tier-owner team|holder fay tier-contact team|"

echo "-- 3. no store, and a word that is no scope --"
rigRun "$rigBare" --manager-team-data-holders
rigAssert "a store that is not there says so in its one row" "$rigRc $( rigOut )" "0 store holders absent 0 0|"
rigRun "$rigStore" --manager-team-data-holders 'a b;c'
rigAssert "a word that is no scope word: refused in one line, nothing on stdout" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 0 1"

echo "-- 4. only a read --"
rigAssert "no file of the team data was made, changed or removed" "$( rigSums )" "$rigBefore"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER TEAM DATA HOLDERS CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_TEAM_DATA_HOLDERS: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
