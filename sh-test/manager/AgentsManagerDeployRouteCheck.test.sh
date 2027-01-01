#!/usr/bin/env bash
## Behavioural check on --manager-deploy-route-read and --manager-deploy-route-apply: what differs from the last apply of a router, then the apply as a task.
## Held: only names are told, what is removed is named, only the plan that was shown is applied, and a failed apply is not kept as applied.
## A stand-in takes the place of DeployRouting.fn.sh. No router is contacted.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigDeploy="$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigDeploy/DistroDeployTools.fn.sh" ] || rigRefuse "the deploy tool is not at the origin this workspace resolves: $rigDeploy"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsManagerDeployRouteCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigStub="$rigTmp/stub"
mkdir -p "$rigHome/.ssh" "$rigStub"
: > "$rigHome/.ssh/client.key"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigProvides='	image-execute:deploy-l6route-config:rigrepo/net:net-structure.json \
'
rigDistroProject "$rigWs" rigrepo net ''
rigDistroProject "$rigWs" rigrepo router-one 'Provides: \
	deploy-ssh-target:one.example:27 \
'"$rigProvides"
rigDistroProject "$rigWs" rigrepo router-two 'Provides: \
	deploy-ssh-target:two.example:27 \
'"$rigProvides"
rigDistroProject "$rigWs" rigrepo plain-host 'Provides: \
	deploy-ssh-target:three.example:22 \
'
rigFile="$rigWs/source/rigrepo/net/net-structure.json"
printf '%s\n' '{ "info": { "name": "net" }, "servers": { "alpha": { "wan": "203.0.113.1" }, "beta": { "wan": "203.0.113.2" } }, "targets": { "shop.example": { "target": "alpha", "ssl": "word-of-secret" }, "old.example": { "target": "beta" } } }' > "$rigFile"
## The stand-in keeps its words and the file it would send. It says what `says` holds, and ends with status 0 as the tool can on a failure.
printf '%s\n' '#!/bin/sh' "printf '%s\\n' \"\$*\" >> '$rigTmp/route.calls'" "cat \"\$MMDAPP/source/\$3\" > '$rigTmp/route.given'" "cat '$rigTmp/says'" > "$rigStub/DeployRouting.fn.sh"
chmod +x "$rigStub/DeployRouting.fn.sh"
echo 'Configuration done' > "$rigTmp/says"
: > "$rigTmp/route.calls"

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigRun(){ ## the words of an operation of the deploy console -- rc in rigRc, stdout in out, stderr in err
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="${rigCommands-$rigStub:}$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigDeploy/DistroDeployTools.fn.sh" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigRows(){ ## the first field of the rows -- those rows without it, parted by commas
	awk -F'\t' -v rowName="$1" '$1 == rowName { sub(/^[^\t]*\t/, "") ; gsub(/\t/, " ") ; printf "%s%s", ( rowCount++ ? "," : "" ), $0 ; }' "$rigTmp/out"
}
rigPlan(){ ## router -- the plan the read gives
	rigRun --manager-deploy-route-read "$1"
	rigRows route-plan
}
rigEnded(){ ## task -- its state once it has ended
	local endedWait=0
	while [ "$endedWait" -lt 240 ] ; do
		( cd "$rigWs" && MMDAPP="$rigWs" python3 -B "$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/runner/SourceRunner.py" --task-read "$1" ) > "$rigTmp/task" 2>&1
		grep -q -E '"state": "(waiting|running)"' "$rigTmp/task" || break
		sleep 0.5 ; endedWait=$(( endedWait + 1 ))
	done
	python3 -c 'import json, sys ; print(json.load(open(sys.argv[1]))["state"])' "$rigTmp/task" 2>&1 | sed -n '$p'
}

echo "-- 1. the read --"
rigRun --manager-deploy-route-read
rigAssert "each router is named with its host, its file and that nothing was applied from here" "$rigRc $( rigRows route-router )" \
	"0 rigrepo/router-one one.example:27 rigrepo/net/net-structure.json none 0 0 0,rigrepo/router-two two.example:27 rigrepo/net/net-structure.json none 0 0 0"
rigRun --manager-deploy-route-read rigrepo/router-one
rigAssert "one router names the servers and targets of its file" "$rigRc $( rigRows route-entry )" \
	"0 info name,servers alpha,servers beta,targets old.example,targets shop.example"
rigAssert "and no change, where there is nothing to compare with" "$( rigRows route-change )" ""
rigAssert "and no value of the file" "$( grep -c -e '203\.0\.113' -e 'word-of-secret' "$rigTmp/out" )" 0
rigRun --manager-deploy-route-read rigrepo/plain-host
rigAssert "a project that is no router is refused" "$rigRc $( grep -c 'rigrepo/plain-host is no router of this workspace' "$rigTmp/err" )" "1 1"

echo "-- 2. what is refused applies nothing --"
rigShown="$( rigPlan rigrepo/router-one )"
rigAssert "the read of a router gives its plan" "$( printf '%s\n' "$rigShown" | grep -c -E '^[0-9a-f]{16}$' )" 1
rigRun --manager-deploy-route-apply rigrepo/router-one rigrepo/router-two "$rigShown"
rigAssert "another name than the one of the router is refused" "$rigRc $( grep -c 'typed name' "$rigTmp/err" )" "1 1"
rigRun --manager-deploy-route-apply rigrepo/router-one rigrepo/router-one 0000000000000000
rigAssert "a plan other than the one that stands is refused" "$rigRc $( grep -c 'is not the one that was shown' "$rigTmp/err" )" "1 1"
rigCommands=""
rigRun --manager-deploy-route-apply rigrepo/router-one rigrepo/router-one "$rigShown"
rigAssert "a workspace without the routing command is refused" "$rigRc $( grep -c 'no project here brings the command DeployRouting.fn.sh' "$rigTmp/err" )" "1 1"
unset rigCommands
rm -f -- "$rigHome/.ssh/client.key"
rigRun --manager-deploy-route-apply rigrepo/router-one rigrepo/router-one "$rigShown"
rigAssert "a router with no ssh key is refused" "$rigRc $( grep -c 'no ssh key was found' "$rigTmp/err" )" "1 1"
: > "$rigHome/.ssh/client.key"
rigAssert "and the routing command was never called" "$( cat "$rigTmp/route.calls" )" ""

echo "-- 3. the apply, and what the next read compares with --"
rigRun --manager-deploy-route-apply rigrepo/router-one rigrepo/router-one "$rigShown"
rigAssert "the apply is a task that ends well" "$rigRc $( rigEnded "$( rigRows route-task )" )" "0 done"
rigAssert "it applies to that router alone, with its file" "$( cat "$rigTmp/route.calls" )" "--project rigrepo/router-one rigrepo/net/net-structure.json"
printf '%s\n' '{ "info": { "name": "net" }, "servers": { "alpha": { "wan": "203.0.113.1" }, "beta": { "wan": "203.0.113.2" }, "gamma": { "wan": "203.0.113.3" } }, "targets": { "shop.example": { "target": "gamma", "ssl": "word-of-secret", "dns": "use-wan" } } }' > "$rigFile"
rigRun --manager-deploy-route-read
rigAssert "the list counts what was added, changed and removed since, for that router alone" "$( rigRows route-router | sed -E 's/ [0-9]{9,} / then /' )" \
	"rigrepo/router-one one.example:27 rigrepo/net/net-structure.json then 1 1 1,rigrepo/router-two two.example:27 rigrepo/net/net-structure.json none 0 0 0"
rigNext="$( rigPlan rigrepo/router-one )"
rigAssert "the read names each, what goes first, and of a changed one the fields" "$( rigRows route-change )" "removed targets old.example ,added servers gamma ,changed targets shop.example dns target"
rigAssert "and still no value" "$( grep -c -e '203\.0\.113' -e 'word-of-secret' -e 'use-wan' "$rigTmp/out" )" 0

echo "-- 4. an apply that failed --"
printf 'reading\n⛔ ERROR: ssh target failed\n' > "$rigTmp/says"
rigRun --manager-deploy-route-apply rigrepo/router-one rigrepo/router-one "$rigNext"
rigAssert "an error it tells ends it as failed, whatever its status" "$( rigEnded "$( rigRows route-task )" )" "failed"
rigRun --manager-deploy-route-read
rigAssert "and the change still stands" "$( rigRows route-router | awk -F, '{ print $1 ; }' | awk '{ print $5, $6, $7 ; }' )" "1 1 1"
echo 'Configuration done' > "$rigTmp/says"
: > "$rigTmp/route.calls"
rigRc=0
( cd "$rigWs" && env -i HOME="$rigHome" PATH="$rigStub:$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
	bash "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerDeployRouteRun.sh" rigrepo/router-one rigrepo/net/net-structure.json "$rigShown" ) > "$rigTmp/out" 2>&1 || rigRc=$?
rigAssert "a file that changed while the task waited is not applied" "$rigRc $( cat "$rigTmp/route.calls" )" "1 "
echo '{ "servers": ' > "$rigFile"
rigRun --manager-deploy-route-read rigrepo/router-one
rigAssert "a file that is no JSON is refused by its name" "$rigRc $( grep -c 'rigrepo/net/net-structure.json cannot be read' "$rigTmp/err" )" "1 1"

echo "-- 5. the help pair names both --"
rigHelp="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools"
for rigSyntax in '--manager-deploy-route-read [<router project>]' '--manager-deploy-route-apply <router project> <router project typed again> <plan>' ; do
	rigAssert "the syntax of ${rigSyntax%% *} is echoed and documented once each" \
		"$( grep -c -x -F -e "echo \"📘 syntax: DistroAgentsTools.fn.sh $rigSyntax\" >&2" "$rigHelp.exec.include" ) $( grep -c -x -F -e "📘 syntax: DistroAgentsTools.fn.sh $rigSyntax" "$rigHelp.help.md" )" "1 1"
done

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER DEPLOY ROUTE CHECK FAILED: $rigFails of $(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'MANAGER_DEPLOY_ROUTE: OK (%d assertions, offline)\n' "$rigPasses"
