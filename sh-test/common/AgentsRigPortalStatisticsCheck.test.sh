#!/usr/bin/env bash
## AgentsRigPortalStatisticsCheck -- a call whose fields come from a syntax line of the help, and the part Statistics of this package made that way, on a scratch workspace with runs of its own.
## The cases are in AgentsRigPortalStatisticsCheck.py, beside this file. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
rigDeclared="$( LC_ALL=C sed -n 's/^[[:space:]]*magic-team:part:statistics:\([^[:space:]]*\).*/\1/p' "$rigPackage/project.inf" )"
[ -f "$rigPackage/$rigDeclared/part.list" ] || rigRefuse "this package declares no part named statistics"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsRigPortalStatisticsCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigDistroWorkspace "$rigTmp/ws" farm || rigRefuse "the scratch workspace could not be made"
rigAgents="$rigTmp/ws/.local/agents"
mkdir -p "$rigTmp/home" "$rigTmp/data" "$rigTmp/ws/.local/temp" "$rigAgents/spawned" "$rigAgents/sessions" "$rigAgents/members/keeper-x" || exit 1
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_ACCESS_PROJECTS=farm/web-syntax\n' "$( id -un )" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf '%s\n' '---' 'name: keeper-x' 'description: rig member' '---' > "$rigAgents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigAgents/members/keeper-x/keeper-x.basic.md"

rigDistroProject "$rigTmp/ws" farm web-stats "Declares: magic-team:part:statistics:$rigDeclared"$'\n' || rigRefuse "the project web-stats could not be made"
mkdir -p "$rigTmp/ws/source/farm/web-stats/$rigDeclared" "$rigTmp/ws/source/farm/web-stats/sh-lib/help" || exit 1
cp "$rigPackage/$rigDeclared"/part.* "$rigTmp/ws/source/farm/web-stats/$rigDeclared/" || exit 1
cp "$rigPackage/sh-lib/help/Help.DistroAgentsTools.exec.include" "$rigTmp/ws/source/farm/web-stats/sh-lib/help/" || exit 1

rigDistroProject "$rigTmp/ws" farm web-syntax "Declares: magic-team:part:lines:portal magic-team:access:portal/access.list"$'\n' || rigRefuse "the project web-syntax could not be made"
mkdir -p "$rigTmp/ws/source/farm/web-syntax/portal" || exit 1
printf 'role:plain\ttitle\tPlain\nrole:plain\trequires\thide:feature:hub-statistics\n' > "$rigTmp/ws/source/farm/web-syntax/portal/access.list"
cat > "$rigTmp/ws/source/farm/web-syntax/portal/lines.help" <<'LINES'
📘 syntax: Lines.fn.sh --draw-more [--other]
📘 syntax: Lines.fn.sh --draw [--team-member <team-member>] <place> --as red|dark-blue [--since-day <date>] [--wide] [--copies <n>] [<note>]
📘 syntax: Lines.fn.sh --bare
📘 syntax: Lines.fn.sh --either (--one|--two)
📘 syntax: Lines.fn.sh --many [--ok] <word>...
📘 syntax: Lines.fn.sh --nested [--one [--two]]
📘 syntax: Lines.fn.sh --twice [--same] [--same <n>]
📘 syntax: Lines.fn.sh --always --sure [--wide]
LINES
{
	printf 'part\tLines\tline\ttier-owner\n'
	for rigCall in draw bare either many nested twice always absent ; do
		printf 'call\t%s\tread\ttier-owner\nabout\t%s\tThe line %s\nsyntax\t%s\tportal/lines.help\tLines.fn.sh\t--%s\n' "$rigCall" "$rigCall" "$rigCall" "$rigCall" "$rigCall"
	done
	printf 'call\toutside\tread\ttier-owner\nabout\toutside\tOutside\nsyntax\toutside\t../web-stats/sh-lib/help/Help.DistroAgentsTools.exec.include\tDistroAgentsDispatcher.fn.sh\t--token-stats\n'
	printf 'call\tclimbing\tread\ttier-owner\nabout\tclimbing\tClimbing\nsyntax\tclimbing\tportal/../../web-stats/sh-lib/help/Help.DistroAgentsTools.exec.include\tDistroAgentsDispatcher.fn.sh\t--token-stats\n'
	printf 'call\tnofile\tread\ttier-owner\nabout\tnofile\tNo file\nsyntax\tnofile\tportal/none.help\tLines.fn.sh\t--draw\n'
	printf 'call\tsilent\tread\ttier-owner\nsyntax\tsilent\tportal/lines.help\tLines.fn.sh\t--draw\n'
} > "$rigTmp/ws/source/farm/web-syntax/portal/part.list"

rigRun(){ ## run, member, routine, day, tokens in, cache-read, cache-write, out
	mkdir -p "$rigAgents/spawned/$1" "$rigAgents/sessions/$1"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nstart-context: spawned\nworkspace: ws-rig\nexecuting-workspace: ws-rig\npaying-workspace: ws-rig\nowner: %s\nroutine: %s\nstatus: spawn-succeeded\nstarted-at: %s 09:00 +0300\nresolved-at: %s 09:10 +0300\nexit-code: 0\n---\n\n# Spawn session: %s\n' "$1" "$1" "$2" "$3" "$4" "$4" "$1" > "$rigAgents/spawned/$1/$1.spawn.md"
	printf '%s %s %s %s\n' "$5" "$6" "$7" "$8" > "$rigAgents/sessions/$1/tokens"
}
rigRun run-a1 magic-tester ra.routine.md 2026-10-18 100 50 10 20
rigRun run-a2 magic-tester ra.routine.md 2026-10-19 10 0 0 5
rigRun run-b1 magic-devops rb.routine.md 2026-10-19 30 60 10 7

cd "$rigTmp/ws" || exit 1
rigEnv=( env -i MDAT_SCHEDULE_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" )
for rigTier in owner admin ; do
	"${rigEnv[@]}" MDAT_RIG_CALL_MEMBER=keeper-x bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --collect-contact --id "the-$rigTier" --name "The $rigTier" --tier "tier-$rigTier" --reached-by keeper-x > "$rigTmp/contacts.out" 2>&1 || rigRefuse "the contact could not be made: $( < "$rigTmp/contacts.out" )"
done
## the limited projects, which the owner of the rig approves for their files
"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --access-projects > "$rigTmp/waiting.out" 2> "$rigTmp/contacts.out" || rigRefuse "the projects could not be listed: $( < "$rigTmp/contacts.out" )"
while read -r rigProject rigState rigDigest ; do
	"${rigEnv[@]}" bash "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" --access-project-approve "$rigProject" "$rigDigest" < /dev/null > "$rigTmp/contacts.out" 2>&1 || rigRefuse "$rigProject could not be approved: $( < "$rigTmp/contacts.out" )"
done < "$rigTmp/waiting.out"
"${rigEnv[@]}" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalStatisticsCheck.py" "$rigPackage"
