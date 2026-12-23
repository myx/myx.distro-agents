#!/usr/bin/env bash
## Behavioural check on how the rig reads the CDCI source projects a board item names, run rather than read, in a rig. The item names them with the frontmatter keys `mdsc-select-projects` (a simple list)
## and `mdsc-project-selector` (one project selector of the distro). Held, with the distro stood in by a function that records what it is asked:
##   1. the projects of an item: the list as written, the selector as the distro lists it, both together once each, none where the item has neither; an id that is no project id, or a selector word
##      the selector family does not hold, or a selector the distro cannot answer, is a failure and the distro is not asked
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigItemProjectsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigHome" "$rigData" "$rigTmp/items"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
mkdir -p "$rigWs/.local/agents/members/keeper-x"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/keeper-x/keeper-x.basic.md"
rigEnv(){ ## words -- the call, as a clean child of the rig: env first, then what it runs
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) 2> "$rigTmp/err"
}
rigItem(){ ## file name, the frontmatter lines... -- an item of the rig’s kind with those lines after the owner
	local itemName="$1" ; shift
	printf '%s\n' '---' 'document-contract: board-item.task' 'type: task' 'from: keeper-x' 'date: 2026-10-01 10:00 +0300' 'owner: keeper-x' "$@" '---' '# A matter' '' 'The text.' > "$rigTmp/items/$itemName"
}
rigProjects(){ ## file name -- the projects of the item, space-separated, and the rc, `|` between; the arguments the distro got after `|` where it was asked
	local projOut projRc=0
	rm -f "$rigTmp/stub.log"
	projOut="$( rigEnv bash -c 'Distro(){ printf "%s\n" "$@" > "$STUB_LOG" ; printf "sel/one\nsel/two\n" ; } ; STUB_LOG="$2" ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigItemProjects.decl.include" && AgentsToolsRigItemProjectsInto projs "$1" && printf "%s" "${projs[*]:-}"' rig "$rigTmp/items/$1" "$rigTmp/stub.log" )" || projRc=$?
	printf '%s|%s|%s' "$projRc" "$projOut" "$( [ -f "$rigTmp/stub.log" ] && tr '\n' ' ' < "$rigTmp/stub.log" | sed 's/ $//' || echo unasked )"
}

echo "-- 1. the projects of an item --"
rigItem a.md 'mdsc-select-projects: myx/myx.distro-agents/myx.distro-agents,ndm/cloud.all/setup.x'
rigAssert "a list is read as written, and the distro is not asked" "$( rigProjects a.md )" "0|myx/myx.distro-agents/myx.distro-agents ndm/cloud.all/setup.x|unasked"
rigItem b.md
rigAssert "an item with neither key has no project" "$( rigProjects b.md )" "0||unasked"
rigItem c.md 'mdsc-project-selector: --select-projects myx.distro-agents --filter-keywords magic-team'
rigAssert "a selector is asked of the distro, its words checked, and its answer is the projects" "$( rigProjects c.md )" "0|sel/one sel/two|ListDistroProjects --select-projects myx.distro-agents --filter-keywords magic-team --print-selected"
rigItem d.md 'mdsc-select-projects: sel/one,x/y' 'mdsc-project-selector: --select-projects mask'
rigAssert "both keys: the union, each project once" "$( rigProjects d.md )" "0|sel/one x/y sel/two|ListDistroProjects --select-projects mask --print-selected"
rigItem e.md 'mdsc-select-projects: a/b,my project'
rigAssert "an id that is no project id fails, and the distro is not asked" "$( rigProjects e.md )" "1||unasked"
rigItem f.md 'mdsc-project-selector: --select-projects x --select-execute-command rm'
rigAssert "a selector word the family does not hold fails, and the distro is not asked" "$( rigProjects f.md )" "1||unasked"
rigItem g.md 'mdsc-project-selector: --select-projects x;y'
rigAssert "a selector value with a shell character fails, and the distro is not asked" "$( rigProjects g.md )" "1||unasked"
rigItem h.md 'mdsc-project-selector: --select-from-env'
rigAssert "the selector that reads the environment fails: the rig’s environment is not the item’s word" "$( rigProjects h.md )" "1||unasked"


printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
