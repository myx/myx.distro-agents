#!/usr/bin/env bash
## Behavioural check on the scope a session records, run rather than read, in a rig: a session that works on a board item (`--tracked-item`, `--from-board`) carries the scope lines of that item in its spawn record, the
## same keys the item uses (`mdsc-select-projects`, `mdsc-project-selector`, `item-products`, and the old `projects` and `products` lines), so the item scope resolver reads the record as it reads the item.
## `AgentsToolsSpawnScopeLines <item name>` prints those lines. Held:
##   1. an item in any state folder gives its scope lines, each key once, as written, and no other line of its front matter
##   2. the name may carry `.md`; an item that names no scope, an item that is in no state, and a name with no file give nothing and end 0
##   3. a record front matter that holds the lines is read by `AgentsToolsContactsProductItemScopes` to the same words as the item itself
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnScopeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/home" "$rigData/contacts/persons" "$rigData/board/running" "$rigData/board/parked" "$rigWs/source/myx/proj.one"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: magic-team:product:farm\n' > "$rigWs/source/myx/proj.one/project.inf"
rigItem(){ ## state, name, the lines of its front matter
	local itemState="$1" itemName="$2" ; shift 2
	printf '%s\n' '---' 'type: task' 'from: keeper-rig' "$@" '---' '# A matter' 'projects: not-a-key-here' > "$rigData/board/$itemState/$itemName.md"
}
rigItem running task-a 'mdsc-select-projects: myx/proj.one' 'item-products: camunda,ndls' 'status: free'
rigItem parked task-b 'mdsc-project-selector: --select-projects myx.proj.one' 'products: rmm2' 'projects: myx/proj.one' 'item-products: first' 'item-products: second'
rigItem running task-c 'status: free'
rigIn(){ ## shell words -- run them in a clean child with the scope functions loaded
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_ORIGIN="$rigPackage" \
		bash -c '. "$RIG_ORIGIN/sh-lib/spawn/AgentsTools.SpawnScope.decl.include" ; . "$RIG_ORIGIN/sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include" ; eval "$1"' rig "$1" ) 2> /dev/null < /dev/null
}

echo "-- 1. the lines of an item --"
rigAssert "an item of one state: its scope keys as written, no other line" "$( rigIn "AgentsToolsSpawnScopeLines task-a" )" "mdsc-select-projects: myx/proj.one
item-products: camunda,ndls"
rigAssert "an item of another state: each key once, the first line of it" "$( rigIn "AgentsToolsSpawnScopeLines task-b" )" "mdsc-project-selector: --select-projects myx.proj.one
products: rmm2
projects: myx/proj.one
item-products: first"

echo "-- 2. nothing --"
rigAssert "the name with .md gives the same lines" "$( rigIn "AgentsToolsSpawnScopeLines task-a.md" )" "mdsc-select-projects: myx/proj.one
item-products: camunda,ndls"
rigAssert "an item with no scope gives nothing and ends 0" "$( rigIn "AgentsToolsSpawnScopeLines task-c ; echo rc=\$?" )" "rc=0"
rigAssert "a name with no file gives nothing and ends 0" "$( rigIn "AgentsToolsSpawnScopeLines task-none ; echo rc=\$?" )" "rc=0"
rigAssert "a name that is no bare name gives nothing and ends 0" "$( rigIn "AgentsToolsSpawnScopeLines ../task-a ; echo rc=\$?" )" "rc=0"

echo "-- 3. the record is read like the item --"
{ printf '%s\n' '---' 'session-id: s1' 'spawned-by: task-a' ; rigIn "AgentsToolsSpawnScopeLines task-a" ; printf '%s\n' '---' '' '# Spawn session: s1' ; } > "$rigTmp/record.spawn.md"
rigAssert "the words of the record equal the words of the item" "$( rigIn "AgentsToolsContactsProductItemScopes '$rigTmp/record.spawn.md'" | LC_ALL=C sort | tr '\n' ' ' )" "$( rigIn "AgentsToolsContactsProductItemScopes '$rigData/board/running/task-a.md'" | LC_ALL=C sort | tr '\n' ' ' )"
rigAssert "and they are the project, its product and the key’s products" "$( rigIn "AgentsToolsContactsProductItemScopes '$rigTmp/record.spawn.md'" | LC_ALL=C sort | tr '\n' ' ' )" "camunda farm myx/proj.one ndls "

echo "-- 4. the kept index of the records that carry a scope --"
mkdir -p "$rigWs/.local/agents/spawned/trk"
printf '%s\n' '---' 'session-id: s9' '---' > "$rigWs/.local/agents/spawned/trk/sp-9.spawn.md"
rigAssert "the index file is in the agents folder of the workspace" "$( rigIn "AgentsToolsSpawnScopeIndexFile" )" "$rigWs/.local/agents/session-scopes.index"
rigIn "AgentsToolsSpawnScopeIndexAdd '$rigWs/.local/agents/spawned/trk/sp-9.spawn.md'" > /dev/null
rigIn "AgentsToolsSpawnScopeIndexAdd '$rigWs/.local/agents/spawned/trk/sp-9.spawn.md'" > /dev/null
rigIn "AgentsToolsSpawnScopeIndexAdd '$rigWs/.local/agents/spawned/trk/sp-none.spawn.md'" > /dev/null
rigIn "AgentsToolsSpawnScopeIndexAdd '$rigTmp/elsewhere/sp-9.spawn.md'" > /dev/null
rigAssert "a record adds its path, relative to the workspace, each time asked; a record that is not there adds none" "$( cat "$rigWs/.local/agents/session-scopes.index" )" ".local/agents/spawned/trk/sp-9.spawn.md
.local/agents/spawned/trk/sp-9.spawn.md"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
