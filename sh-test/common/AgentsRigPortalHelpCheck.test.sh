#!/usr/bin/env bash
## AgentsRigPortalHelpCheck -- the help of the tooling in the Hub, run on a scratch rig: a command is found by its name or by the words of its help, and its help is read.
## The cases are in AgentsRigPortalHelpCheck.py, beside this file. This part makes a workspace whose index names the commands of a project. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalHelpCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigFarm="$rigWs/source/rig/farm"
mkdir -p "$rigTmp/home" "$rigWs/.local" "$rigFarm/sh-scripts" "$rigFarm/sh-lib/help" || exit 1
rigCommand(){ ## its name, its syntax, its help
	printf '#!/bin/sh\ntouch "%s/ran"\n' "$rigTmp" > "$rigFarm/sh-scripts/$1.fn.sh"
	chmod +x "$rigFarm/sh-scripts/$1.fn.sh"
	printf 'echo "📘 syntax: %s" >&2\n' "$2" > "$rigFarm/sh-lib/help/Help.$1.include"
	printf '%b' "$3" > "$rigFarm/sh-lib/help/Help.$1.help.md"
	printf 'rig/farm %s %s\n' "$1" "$rigFarm/sh-scripts" >> "$rigWs/.local/distro-commands.txt"
}
rigCommand QuokkaFeed 'QuokkaFeed.fn.sh <host> --wallaby-only' '##  Summary:\n\n\t\tFeeds every "marsupial" of a host.\n\n##  Examples:\n\n\t\tQuokkaFeed.fn.sh farm-a\n'
rigCommand WombatCount 'WombatCount.fn.sh' '##  Summary:\n\n\t\tCounts what a QuokkaFeed\n\t\tleft \\ over.\n\n\t\tIt counts at night.\n'
printf 'rig/farm NumbatGone %s\n' "$rigFarm/sh-scripts" >> "$rigWs/.local/distro-commands.txt"
rigIndex=0
while [ "$(( rigIndex += 1 ))" -le 55 ] ; do rigCommand "BilbyStep$rigIndex" "BilbyStep$rigIndex.fn.sh" 'Steps.\n' ; done
cd "$rigWs" || exit 1
env -i HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" python3 -B "$rigPackage/sh-test/common/AgentsRigPortalHelpCheck.py" "$rigPackage" "$rigTmp"
