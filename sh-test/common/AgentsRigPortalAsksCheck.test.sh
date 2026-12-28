#!/usr/bin/env bash
## AgentsRigPortalAsksCheck -- what a person asks the team in the Hub and reads back of it, run on a scratch rig: the words, the state, the answer, the pages, and whose they are.
## The cases are in AgentsRigPortalAsksCheck.py, beside this file. This part makes the scratch rig through the stores’ own writers, and the stand-ins of the service. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"

. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalAsksCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/members/keeper-x" "$rigWs/.local/agents/members/magic-coordinator" "$rigWs/.local/temp" "$rigHome" "$rigData" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
for rigName in keeper-x magic-coordinator ; do
	printf '%s\n' '---' "name: $rigName" 'description: rig member' '---' > "$rigWs/.local/agents/members/$rigName/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigName/$rigName.basic.md"
done
cd "$rigWs" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" )
rigContacts(){ ## the operation, its words...
	"${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=keeper-x bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" "$@" > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$1 $3 failed: $( < "$rigTmp/contacts.out" )"
}
rigContacts --collect-organisation --id acme --name "Acme Works"
rigContacts --collect-product --id rmm2 --name "Remote manager"
rigContacts --collect-contact --id boss --name "The Owner" --organisation acme --tier tier-owner --reached-by keeper-x
rigContacts --collect-contact --id ivy --name "Ivy Admin" --organisation acme --tier tier-admin --reached-by keeper-x
for rigName in ada ada-b many tina ; do
	rigContacts --collect-contact --id "$rigName" --name "Contact $rigName" --organisation acme --reached-by keeper-x
done

rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome"
rigOwnerBoardReady || rigRefuse "the board could not be made"
printf -- '---\ntype: task\nowner: keeper-x\ndate: 2026-01-01 10:00 +0200\nitem-products: rmm2\n---\n\n# Care for the fleet\n' | rigOwnerBoardPut running task-20260101T1000Z-fleet.md || rigRefuse "the board item could not be written"

## the stand-ins of the service: an empty model, a sign-in that takes the person named by the word sent, and a runner
## the tool of the service is the real one, but for the look at another person, which would take the declarations of projects
cat > "$rigTmp/tool.sh" <<RIG_TOOL
case "\$1" in
	look-at|look-check) printf '{"command":"look-person","arguments":%s}\n' "\$( cat "$rigTmp/person-ada.json" )" ;;
	*) exec bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" "\$1" ;;
esac
RIG_TOOL
printf 'echo %s\n' "'{\"groups\":[],\"members\":[],\"links\":[],\"status\":[],\"inbox\":[]}'" > "$rigTmp/model.sh"
printf 'exit 0\n' > "$rigTmp/runner.sh"
cat > "$rigTmp/sign-in.sh" <<RIG_SIGN
read -r signInput
case "\$1" in
	challenge) printf '{"nonce":"%s"}\n' "\$2" ;;
	verify) signName="\${signInput#*\"word\": \"}" ; cat "$rigTmp/person-\${signName%%\"*}.json" ;;
	check) signName="\${signInput#*\"account\": \"}" ; cat "$rigTmp/person-\${signName%%\"*}.json" ;;
esac
RIG_SIGN

"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalAsksCheck.py" "$rigPackage" "$rigTmp"
