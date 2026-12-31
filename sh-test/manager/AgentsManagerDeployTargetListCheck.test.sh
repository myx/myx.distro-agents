#!/usr/bin/env bash
## Behavioural check on --manager-deploy-target-list, the deploy console's list of the ssh deploy targets the
## workspace's projects declare: one line a target, `deploy-target <project> <target> <ssh options>`, from
## ListSshTargets --all-targets. Run against a distro workspace built here, read offline.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigDeployTool="$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts/DistroDeployTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigDeployTool" ] || rigRefuse "the deploy tool is not at the origin this workspace resolves: $rigDeployTool"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsManagerDeployTargetListCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home"
mkdir -p "$rigHome"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigDistroProject "$rigWs" rigrepo aa-app 'Provides: \
	deploy-ssh-target:rig.example:2222 \
	deploy-ssh-client-settings:--ssh-name:rig.example:--ssh-host:1.2.3.4:--ssh-port:2222 \
'
rigDistroProject "$rigWs" rigrepo zz-other ''

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigRun(){ ## words... -- the deploy console's call from the rig workspace; rc in rigRc, stdout in out, stderr in err
	local runPath
	runPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$runPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigDeployTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}

echo "-- the target the workspace declares, one line a target --"
rigRun --manager-deploy-target-list
rigAssert "it lists the one target under its project, with its ssh options" \
	"$rigRc $( LC_ALL=C awk -F'\t' '$1 == "deploy-target" { print $1, $2, $3 ; }' "$rigTmp/out" ):$( LC_ALL=C grep -c -F -- '--ssh-host 1.2.3.4 --ssh-port 2222' "$rigTmp/out" ):$( LC_ALL=C grep -c '^deploy-target' "$rigTmp/out" )" \
	"0 deploy-target rigrepo/aa-app rig.example:2222:1:1"
rigAssert "a project that declares no target is not listed" "$( LC_ALL=C grep -c 'zz-other' "$rigTmp/out" )" 0
rigAssert "a target with no key in its ssh home is named as a missing deploy key" \
	"$( awk -F'\t' '$1 == "deploy-key-missing" && $2 == "rigrepo/aa-app" { print $3 }' "$rigTmp/out" | LC_ALL=C grep -c -x -F 'rig.example:2222' )" 1
mkdir -p "$rigHome/.ssh"
: > "$rigHome/.ssh/id_ed25519"
rigRun --manager-deploy-target-list
rigAssert "a found key in its ssh home names no missing deploy key" "$( LC_ALL=C grep -c '^deploy-key-missing' "$rigTmp/out" )" 0
rigAssert "a target project whose source differs from what was ingested is named" \
	"$( awk -F'\t' '$1 == "deploy-source-changed" { print $2 ; }' "$rigTmp/out" | LC_ALL=C grep -c -x -F 'rigrepo/aa-app' )" 1

echo "-- what it refuses --"
rigRun --manager-deploy-target-list --bad
rigAssert "an argument is refused, rc 1, nothing on stdout, in one line" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F -- '--manager-deploy-target-list: syntax is --manager-deploy-target-list, got 1 argument(s) -- nothing is shown' "$rigTmp/err" )" "1 0 1"

echo "-- the help pair names it --"
rigHelpExec="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools.exec.include"
rigHelpDoc="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools.help.md"
rigAssert "the syntax is echoed and documented once each" "$( grep -c -x -F -e 'echo "📘 syntax: DistroAgentsTools.fn.sh --manager-deploy-target-list" >&2' "$rigHelpExec" ) $( grep -c -x -F -e '📘 syntax: DistroAgentsTools.fn.sh --manager-deploy-target-list' "$rigHelpDoc" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER DEPLOY TARGET LIST CHECK FAILED: $rigFails of $(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'MANAGER_DEPLOY_TARGET_LIST: OK (%d assertions, offline)\n' "$rigPasses"
