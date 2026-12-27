#!/usr/bin/env bash
## AgentsRigPortalSearchCheck -- the search of the rig portal, run on a scratch workspace with projects of its own: which documents each person finds, and which never show.
## Every document of the rig holds the word `quokka`, so an entry that is missing is held back and never just not there. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalSearch.exec.include" ] || rigRefuse "the search is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsRigPortalSearchCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigDistroWorkspace "$rigTmp/ws" farm || rigRefuse "the scratch workspace could not be made"
mkdir -p "$rigTmp/home" "$rigTmp/data/board/running" "$rigTmp/data/vault" "$rigTmp/ws/.local/agents/members/keeper-x" "$rigTmp/ws/.local/temp" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigTmp/ws/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigTmp/ws/.local/agents/members/keeper-x/keeper-x.basic.md"

rigProject(){ ## name, product or -
	rigDistroProject "$rigTmp/ws" farm "$1" "$( [ "$2" = - ] || printf 'Declares: magic-team:product:%s\n' "$2" )" || rigRefuse "the project $1 could not be made"
	mkdir -p "$rigTmp/ws/source/farm/$1/docs" "$rigTmp/ws/source/farm/$1/data"
	printf '# %s\n\n## Order\n\nThe quokka of "%s" restarts at night.\n' "$1" "$1" > "$rigTmp/ws/source/farm/$1/README.md"
	printf '# Manual\n\n## Renewal\n\nA quokka is renewed once.\n\n## Numbat\n\n## Wallaby rules\n\nA wallaby waits for its turn.\n' > "$rigTmp/ws/source/farm/$1/docs/manual.md"
	printf '# %s\n\n## Gotchas\n\nThe quokka key is kept by the team.\n' "$1" > "$rigTmp/ws/source/farm/$1/MAGIC.md"
}
rigProject web-one rmm2
rigProject web-two zeta
rigProject web-none -
mkdir -p "$rigTmp/ws/source/farm/util.repository-farm"
printf '# The repository\n\nA quokka for everyone who works on the farm.\n' > "$rigTmp/ws/source/farm/util.repository-farm/README.md"
printf -- '---\ntype: task\nowner: keeper-x\n---\n\n# A board item on the quokka\n\n## Wallaby rules\n\nIt waits.\n' > "$rigTmp/data/board/running/task-20260101T0000Z-quokka.md"
printf -- '---\ntype: epic-blueprint\n---\n\n# An epic on the quokka\n' > "$rigTmp/data/vault/epic-blueprint-20260101T0000Z-quokka.md"

cd "$rigTmp/ws" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )
rigContacts(){ ## the operation, its words...
	"${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=keeper-x bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-product --id rmm2 --name "Remote manager"
rigContacts --collect-product --id zeta --name "Zeta"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --reached-by keeper-x
rigContacts --collect-contact --id hal --name "Hal Client" --organisation acme --tier tier-client --reached-by keeper-x
rigContacts --collect-contact --id gil --name "Gil Lower" --organisation acme --tier tier-client --scope-tier rmm2=tier-contact --reached-by keeper-x
rigContacts --collect-contact --id ada --name "Ada Scoped" --organisation acme --scope-tier rmm2=tier-client --reached-by keeper-x
rigContacts --collect-contact --id ben --name "Ben Contact" --organisation acme --reached-by keeper-x

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalSearchCheck.py" "$rigPackage"
