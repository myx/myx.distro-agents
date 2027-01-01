#!/usr/bin/env bash
## AgentsRigPortalRoutingCheck -- the routers of the workspace in the Hub: they are listed, one is read with what an apply would change, by name alone, and one is applied after its plan under the name of the person.
## What the operations beneath compare and refuse is held by AgentsManagerDeployRouteCheck. A stand-in takes the place of DeployRouting.fn.sh, and no router is contacted.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsRigPortalRoutingCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigTmp/home/.ssh" "$rigTmp/stub" || exit 1
: > "$rigTmp/home/.ssh/client.key"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigDistroProject "$rigWs" rigrepo net ''
rigDistroProject "$rigWs" rigrepo router-one 'Provides: \
	deploy-ssh-target:one.example:27 \
	image-execute:deploy-l6route-config:rigrepo/net:net-structure.json \
'
printf '%s\n' '{ "servers": { "alpha": { "wan": "203.0.113.1" } } }' > "$rigWs/source/rigrepo/net/net-structure.json"
printf '%s\n' '#!/bin/sh' "printf '%s\\n' \"\$*\" >> '$rigTmp/route.calls'" 'echo Configuration done' > "$rigTmp/stub/DeployRouting.fn.sh"
chmod +x "$rigTmp/stub/DeployRouting.fn.sh"
: > "$rigTmp/route.calls"
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigTool(){ ## command, its arguments as JSON -- its exit status and its answer, or the last line it says where it refuses
	local toolRc=0 toolSaid
	toolSaid="$( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/stub:$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig \
		bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" "$1" <<< "{\"person\":{\"account\":\"ivy\",\"tier\":\"tier-owner\"},\"role\":\"\",\"arguments\":$2}" 2> "$rigTmp/err" )" || toolRc=$?
	[ "$toolRc" = 0 ] || toolSaid="$( tail -n 1 "$rigTmp/err" )"
	echo "$toolRc $toolSaid"
}
rigRunner(){ ( cd "$rigWs" && MMDAPP="$rigWs" python3 -B "$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/runner/SourceRunner.py" "$@" ) ; }

echo "-- 1. what is read --"
rigRouters='"routers":[{"name":"rigrepo/router-one","host":"one.example:27","file":"rigrepo/net/net-structure.json"'
rigAssert "the routers are listed, with no plan" "$( rigTool routing-read '{}' )" '0 {"command":"routing-facts","arguments":{'"$rigRouters"',"added":0,"changed":0,"removed":0}]}}'
rigShown="$( rigTool routing-read '{"name":"rigrepo/router-one"}' )"
rigPlan="$( printf '%s\n' "$rigShown" | sed -n 's/.*"plan":"\([0-9a-f]*\)".*/\1/p' )"
rigAssert "one is read with its plan and what its file holds" "$rigShown" '0 {"command":"routing-facts","arguments":{'"$rigRouters"',"added":0,"changed":0,"removed":0}],"plan":"'"$rigPlan"'","changes":[],"entries":[{"section":"servers","name":"alpha"}]}}'
rigAssert "a router there is not is refused" "$( rigTool routing-read '{"name":"rigrepo/net"}' )" "1 rigrepo/net is no router of this workspace"

echo "-- 2. the apply --"
rigAssert "another plan is refused" "$( rigTool routing-apply '{"name":"rigrepo/router-one","plan":"0"}' )" "1 the plan of rigrepo/router-one is not the one that was shown, read it again"
rigAssert "a router there is not is refused here too, and is no fault" "$( rigTool routing-apply '{"name":"rigrepo/net","plan":"0"}' )" "1 rigrepo/net is no router of this workspace"
rigAssert "and none left a task" "$( rigRunner --task-list )" "[]"
rigAnswer="$( rigTool routing-apply '{"name":"rigrepo/router-one","plan":"'"$rigPlan"'"}' )"
rigTask="$( printf '%s\n' "$rigAnswer" | sed -n 's/^0 {"command":"routing-task","arguments":{"task":"\(action-[^"]*\)"}}$/\1/p' )"
rigAssert "the apply is the frame routing-task, which names its task" "$( [ -z "$rigTask" ] && echo "$rigAnswer" || echo task )" task
rigWait=0
while [ -n "$rigTask" ] && [ "$rigWait" -lt 240 ] ; do
	rigRunner --task-read "$rigTask" > "$rigTmp/task" 2>&1
	grep -q -E '"state": "(waiting|running)"' "$rigTmp/task" || break
	sleep 0.5 ; rigWait=$(( rigWait + 1 ))
done
rigAssert "the task is done, on the line of the deploys, under the name of the person and from the Hub" \
	"$( python3 -c 'import json, sys ; taskData = json.load(open(sys.argv[1])) ; print(*(taskData.get(factName) for factName in ("state", "line", "action", "by", "trigger")))' "$rigTmp/task" 2>&1 | tail -n 1 )" "done deploy deploy-route ivy hub"
rigAssert "one router was applied, once" "$( cat "$rigTmp/route.calls" )" "--project rigrepo/router-one rigrepo/net/net-structure.json"
printf '%s\n' '{ "servers": { "beta": { "wan": "203.0.113.1" } } }' > "$rigWs/source/rigrepo/net/net-structure.json"
rigShown="$( rigTool routing-read '{"name":"rigrepo/router-one"}' )"
rigAssert "the next read names what an apply changes, what goes first" "$( printf '%s\n' "$rigShown" | sed -n 's/.*\("changes":.*\),"entries".*/\1/p' )" \
	'"changes":[{"change":"removed","section":"servers","name":"alpha","fields":""},{"change":"added","section":"servers","name":"beta","fields":""}]'
rigAssert "with the moment of the last apply, and no value of the file" "$( printf '%s\n' "$rigShown" | grep -c -E '"at":[0-9]{9,},"added":1,"changed":0,"removed":1' ) $( printf '%s\n' "$rigShown" | grep -c '203\.0' )" "1 0"

rigAssert "an apply of the routing is no deploy of the project" "$( rigTool deploy-read '{"name":"rigrepo/router-one"}' | sed -n 's/.*\("runs":\[[^]]*\]\).*/\1/p' ) $( rigTool deploy-list '{}' | grep -c '"last":' )" '"runs":[] 0'

echo "-- 3. who may --"
rigAssert "an administrator reads, and only an owner applies" "$( grep '^routing-' "$rigPackage/sh-lib/rig/rig-portal-commands.list" | tr '\t' ' ' )" \
	'routing-read tool tier-admin rig look hub-deploy
routing-apply tool tier-owner rig own hub-deploy'

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ RIG PORTAL ROUTING CHECK FAILED: $rigFails of $(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'RIG_PORTAL_ROUTING: OK (%d assertions, offline)\n' "$rigPasses"
