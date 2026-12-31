#!/usr/bin/env bash
## Behavioural check on --manager-deploy-sync: it names uncommitted work first, needs the project
## name typed again, and pulls the source from its origin. Run offline against a distro workspace.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigDeployTool="$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts/DistroDeployTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigDeployTool" ] || rigRefuse "the deploy tool is not at the origin this workspace resolves: $rigDeployTool"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsManagerDeploySyncCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home"
mkdir -p "$rigHome"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigDistroProject "$rigWs" rigrepo aa-app '' || rigRefuse "the project could not be made"
git -C "$rigWs/source/rigrepo/aa-app" init -q -b main || rigRefuse "the source checkout could not be made"
git -C "$rigWs/source/rigrepo/aa-app" add project.inf
git -C "$rigWs/source/rigrepo/aa-app" -c user.name=rig -c user.email=rig@example.invalid commit -q -m initial
git -C "$rigTmp" init --bare -q origin.git
git -C "$rigWs/source/rigrepo/aa-app" remote add origin "$rigTmp/origin.git"
git -C "$rigWs/source/rigrepo/aa-app" push -q -u origin main
git -C "$rigTmp" clone -q origin.git other
printf 'from the origin\n' > "$rigTmp/other/from-origin.txt"
git -C "$rigTmp/other" add from-origin.txt
git -C "$rigTmp/other" -c user.name=rig -c user.email=rig@example.invalid commit -q -m newer
git -C "$rigTmp/other" push -q origin main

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
	runPath="$runPath:$( dirname "$( command -v git )" )"
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$runPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigDeployTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}

rigRun --manager-deploy-sync rigrepo/aa-app wrong-name
rigAssert "a name typed in part is refused, with nothing on stdout" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F 'the name typed is not rigrepo/aa-app' "$rigTmp/err" )" "1 0 1"
rigRun --manager-deploy-sync rigrepo/aa-app
rigAssert "a missing typed name is refused, with nothing on stdout" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F 'syntax is --manager-deploy-sync' "$rigTmp/err" )" "1 0 1"
rigRun --manager-deploy-sync zero/unknown zero/unknown
rigAssert "a source that is no checkout is refused" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F 'its source is in no git checkout' "$rigTmp/err" )" "1 0 1"

printf 'local only\n' > "$rigWs/source/rigrepo/aa-app/local-only.txt"
rigRun --manager-deploy-sync rigrepo/aa-app rigrepo/aa-app
rigAssert "the sync names uncommitted work first and then succeeds" "$rigRc $( grep -c -F 'deploy-uncommitted	added	local-only.txt' "$rigTmp/out" ) $( tail -n 1 "$rigTmp/out" )" "0 1 deploy-sync	rigrepo/aa-app	done"
rigAssert "the new file from the origin is in the source checkout" "$( [ -f "$rigWs/source/rigrepo/aa-app/from-origin.txt" ] && echo yes || echo no )" yes

## a workspace that was built keeps a copy of its source, which is no checkout
mkdir -p "$rigWs/.local/source-cache/sources/rigrepo/aa-app" "$rigWs/output"
printf 'later from the origin\n' > "$rigTmp/other/later.txt"
git -C "$rigTmp/other" add later.txt
git -C "$rigTmp/other" -c user.name=rig -c user.email=rig@example.invalid commit -q -m later
git -C "$rigTmp/other" push -q origin main
rigRun --manager-deploy-sync rigrepo/aa-app rigrepo/aa-app
rigAssert "in a workspace that was built it is the source that is synced, and not the copy of the build" \
	"$rigRc $( tail -n 1 "$rigTmp/out" ) $( [ -f "$rigWs/source/rigrepo/aa-app/later.txt" ] && echo source ) $( [ -e "$rigWs/.local/source-cache/sources/rigrepo/aa-app/later.txt" ] && echo copy )" "0 deploy-sync	rigrepo/aa-app	done source "

rigSource="$rigWs/source/rigrepo/aa-app"
rigAssert "a pull with nothing in its way leaves uncommitted work where it is" "$( [ -f "$rigSource/local-only.txt" ] && echo kept )" kept
printf 'mine\n' > "$rigSource/later.txt"
printf 'my commit\n' > "$rigSource/own-commit.txt"
git -C "$rigSource" add own-commit.txt
git -C "$rigSource" -c user.name=rig -c user.email=rig@example.invalid commit -q -m own
printf 'theirs\n' > "$rigTmp/other/later.txt"
git -C "$rigTmp/other" -c user.name=rig -c user.email=rig@example.invalid commit -q -a -m theirs
git -C "$rigTmp/other" push -q origin main
rigRun --manager-deploy-sync rigrepo/aa-app rigrepo/aa-app
rigAssert "where both sides changed the source of the origin stands" "$rigRc $( < "$rigSource/later.txt" ) $( git -C "$rigSource" status --porcelain | wc -l | tr -d ' ' )" "0 theirs 0"
rigAssert "the uncommitted work is set aside in a stash, new files with it" "$( git -C "$rigSource" show 'stash@{0}:later.txt' ) $( git -C "$rigSource" show 'stash@{0}^3:local-only.txt' )" "mine local only"
rigAssert "and a commit that was not pushed stands on a branch of its own" "$( git -C "$rigSource" show "$( git -C "$rigSource" for-each-ref --format='%(refname)' 'refs/heads/GitClonePull-backup' ):own-commit.txt" )" "my commit"
git -C "$rigSource" checkout -q -b side
printf 'on the side\n' > "$rigSource/side.txt"
rigRun --manager-deploy-sync rigrepo/aa-app rigrepo/aa-app
rigAssert "a checkout on a branch of its own is refused, and left as it stands" \
	"$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F 'it stands on the branch side, and a sync takes main or master' "$rigTmp/err" ) $( git -C "$rigSource" rev-parse --abbrev-ref HEAD ) $( [ -f "$rigSource/side.txt" ] && echo kept )" "1 0 1 side kept"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER DEPLOY SYNC CHECK FAILED: $rigFails of $(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'MANAGER_DEPLOY_SYNC: OK (%d assertions, offline)\n' "$rigPasses"
