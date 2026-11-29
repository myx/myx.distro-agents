#!/usr/bin/env bash
## Behavioural check on how a board item says it runs (sh-lib/board/AgentsTools.BoardItemRun.include): the five fields of its own
## frontmatter, route, cli-preset, effort, model-tier and thinking, read by the shell, and a value outside its list refused with the field and
## the value named. Held:
##   1. an item carrying all five gives each its value, and a cli-preset of default reads as none
##   2. an item carrying none gives five empty values, so it starts exactly as it does today
##   3. a field named in the body, past the frontmatter, is not read as the item's
##   4. refused, with the field and the value named: an effort, a route and a model tier outside their lists
##   5. the spawn reads them for a board start, ahead of the preset, and refuses a plain-agent route there
## Red before the change: the include does not exist, and the spawn reads no run field.
## Offline: no tool is called; the subject is sourced.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPkg/sh-lib/board/AgentsTools.BoardItemRun.include" ] || rigRefuse "the board item run include is not in the package"
. "$rigPkg/sh-lib/board/AgentsTools.BoardItemRun.include" || rigRefuse "the board item run include does not load"
rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 )) ; fi
}
rigFields(){ ## the item text -- rc, then the four values, then the error's first line
	local rigRc=0 rigErr
	rigErr="$( AgentsToolsBoardItemRunFieldsInto rig "$1" task-rig 2>&1 > /dev/null )" || rigRc=$?
	AgentsToolsBoardItemRunFieldsInto rig "$1" task-rig 2> /dev/null || :
	printf '%s|%s|%s|%s|%s|%s|%s' "$rigRc" "${rigRoute:-}" "${rigPreset:-}" "${rigEffort:-}" "${rigTier:-}" "${rigThinking:-}" "${rigErr%%$'\n'*}"
}
echo "-- 1. all five fields --"
rigAssert "each field gives its value" "$( rigFields $'---\ntype: task\nroute: plain-agent\ncli-preset: rig-preset\neffort: high\nmodel-tier: low\nthinking: on\n---\n\n# rig\n' )" "0|plain-agent|rig-preset|high|low|on|"
rigAssert "a cli-preset of default reads as none" "$( rigFields $'---\ncli-preset: default\n---\n' | cut -d'|' -f1,3 )" "0|"
echo "-- 2. none of them --"
rigAssert "an item with none gives four empty values" "$( rigFields $'---\ntype: task\nowner: keeper-rig\n---\n\n# rig\n' )" "0||||||"
echo "-- 3. the body is not the item's frontmatter --"
rigAssert "a field in the body is not read" "$( rigFields $'---\ntype: task\n---\n\neffort: high\nroute: plain-agent\n' )" "0||||||"
echo "-- 4. a value outside its list is refused, the field and the value named --"
rigAssert "an effort outside the list" "$( rigFields $'---\neffort: max\n---\n' | cut -d'|' -f1,7 )" "1|⛔ ERROR: the board item task-rig names effort: max, which is none of unset, none, low, normal or high. Nothing was started."
rigAssert "a route outside the list" "$( rigFields $'---\nroute: queue\n---\n' | cut -d'|' -f1 )" "1"
rigAssert "a model tier outside the list" "$( rigFields $'---\nmodel-tier: huge\n---\n' | cut -d'|' -f1 )" "1"
rigAssert "a thinking value outside the list" "$( rigFields $'---\nthinking: maybe\n---\n' | cut -d'|' -f1 )" "1"
echo "-- 5. the spawn reads them for a board start --"
rigSpawn="$rigPkg/sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.include"
rigAssert "the spawn reads the run fields of a board start" "$( LC_ALL=C grep -c 'AgentsToolsBoardItemRunFieldsInto item "\$spawnContext"' "$rigSpawn" )" 1
rigAssert "the model tier reaches the preset choice" "$( LC_ALL=C grep -c 'AgentsToolsPresetChosen "\$callerName" "\$itemTier"' "$rigSpawn" )" 1
rigAssert "a plain-agent route is refused there" "$( LC_ALL=C grep -c 'names route: plain-agent, which no session runs' "$rigSpawn" )" 1
rigAssert "the console takes the item's effort over the preset's" "$( LC_ALL=C grep -c 'MDAT_SPAWN_EFFORT' "$rigPkg/sh-lib/manager/AgentsConsoleShellScript.template.sh" )" 2
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BOARD ITEM RUN FIELDS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'BOARD_ITEM_RUN_FIELDS: OK (%d assertions, offline)\n' "$rigPassCount"
