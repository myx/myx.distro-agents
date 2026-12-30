#!/usr/bin/env bash
## Behavioural check on --manager-deploy-project-read, what a deploy of one project stands on: its hosts, the folders it
## uploads, its install steps in the order they run, the names of its settings, and the scripts made for it here.
## Held: the steps stand in the installer's own order, no value of a setting is ever printed, and a read makes no file.
## Run against a distro workspace built here, read offline. No host is contacted.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigDeploy="$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigDeploy/DistroDeployTools.fn.sh" ] || rigRefuse "the deploy tool is not at the origin this workspace resolves: $rigDeploy"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsManagerDeployProjectReadCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home"
mkdir -p "$rigHome/.ssh" ; : > "$rigHome/.ssh/client.key"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigDistroProject "$rigWs" rigrepo aa-base 'Provides: \
	deploy-ssh-target:base.example:22 \
	image-install:exec-update-before:host/install/base.1.txt \
	image-install:exec-update-after:host/install/base.8.txt \
	image-install:exec-update-after:host/install/base.9.txt \
	image-install:context-variable:RIG_SHARED:create:base-value-never-shown \
'
rigDistroProject "$rigWs" rigrepo bb-app 'Requires: aa-base
Provides: \
	deploy-ssh-target:one.example:2222 \
	deploy-ssh-target:two.example:22 \
	image-install:deploy-sync-files:data/web:/usr/local/www \
	image-install:exec-update-before:host/install/app.1.txt \
	image-install:exec-update-before:host/install/app.2.txt \
	image-install:exec-update-after:host/install/app.9.txt \
	image-install:context-variable:RIG_SHARED:change:app-value-never-shown \
	image-install:context-variable:RIG_PASS:define:a:b-never-shown \
'
rigDistroProject "$rigWs" rigrepo cc-plain ''
for rigStep in aa-base/host/install/base.{1,8,9}.txt bb-app/host/install/app.{1,2,9}.txt ; do
	mkdir -p "$rigWs/source/rigrepo/${rigStep%/*}" && printf 'echo step\n' > "$rigWs/source/rigrepo/$rigStep"
done

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigConsolePath="$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts:$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts:$MDLT_ORIGIN/myx/myx.distro-system/sh-scripts:$rigPath"
rigRun(){ ## the command script, then its words -- run from the rig workspace; rc in rigRc, stdout in out, stderr in err
	local runScript="$rigDeploy/$1.fn.sh" runPath="$rigConsolePath"
	## the operation of the console finds its readers with no command of the family on PATH
	[ "$1" != DistroDeployTools ] || runPath="$rigPath"
	shift
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$runPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$runScript" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigRows(){ ## the kind of the rows -- their fields after it, a space between, a comma after each row
	awk -F'\t' -v rowKind="$1" '$1 == rowKind { $1 = "" ; printf "%s,", substr($0, 2) ; }' "$rigTmp/out"
}
rigProject=rigrepo/bb-app

echo "-- 1. what a deploy of the project stands on --"
rigRun DistroDeployTools --manager-deploy-project-read "$rigProject"
cp "$rigTmp/out" "$rigTmp/read"
rigAssert "the read succeeds, and its first row names the project" "$rigRc $( sed -n 1p "$rigTmp/out" )" "0 deploy-project	$rigProject"
rigAssert "each host the project itself names" "$( rigRows deploy-host )" "one.example:2222,two.example:22,"
rigAssert "a folder it uploads, with its place on the host" "$( rigRows deploy-folder )" "data/web /usr/local/www $rigProject,"
rigAssert "each setting by its name, what is done to it, and by which project" "$( rigRows deploy-setting )" \
	"RIG_SHARED create rigrepo/aa-base,RIG_SHARED change $rigProject,RIG_PASS define $rigProject,"
rigAssert "what the project requires, without itself" "$( rigRows deploy-require )" "aa-base,"
rigAssert "each host has the ssh key found under the home its settings name" \
	"$( awk -F'\t' '$1 == "deploy-key" && $3 == "found" { print $2 ; }' "$rigTmp/out" | LC_ALL=C tr '\n' ',' )" \
	"one.example:2222,two.example:22,"
rigAssert "no value of a setting is printed" "$( grep -c 'never-shown' "$rigTmp/out" )" 0
rigAssert "with no script made here, none is named" "$( rigRows deploy-script )" ""
rigAssert "a read makes no folder of the project" "$( [ -e "$rigWs/output/deploy" ] && echo made || echo none )" none

rm -f -- "$rigHome/.ssh/client.key"
rigRun DistroDeployTools --manager-deploy-project-read "$rigProject"
rigAssert "a missing ssh key is named with its host and the home it looked in" \
	"$( awk -F'\t' '$1 == "deploy-key" && $3 == "missing" { print $2, $4 ; }' "$rigTmp/out" | LC_ALL=C tr '\n' ',' )" \
	"one.example:2222 $rigHome/.ssh,two.example:22 $rigHome/.ssh,"

echo "-- 2. the install steps stand in the order of the installer itself --"
rigRun InstallPrepareScript --project "$rigProject" --print-files
rigWant="$( awk -v treeRoot="$rigWs/source/" 'index($0, treeRoot) == 1 { printf "%s,", substr($0, length(treeRoot) + 1) ; }' "$rigTmp/out" )"
rigAssert "the installer names all six steps" "$rigRc $( printf '%s' "$rigWant" | tr -cd ',' | wc -c | tr -d ' ' )" "0 6"
rigAssert "the read gives the same steps in the same order" "$( awk -F'\t' '$1 == "deploy-step" { printf "%s/%s,", $3, $2 ; }' "$rigTmp/read" )" "$rigWant"

echo "-- 3. a script made here is named with its time --"
rigRun DeployProjectSsh --project "$rigProject" --prepare-exec --save-exec-script
rigAssert "the deploy tool saves its script, with no host contacted" "$rigRc" 0
rigRun DistroDeployTools --manager-deploy-project-read "$rigProject"
rigAssert "the script is named, made in the last five minutes" \
	"$( awk -F'\t' -v rigNow="$( date +%s )" '$1 == "deploy-script" { print $2, ( rigNow - $3 < 300 && rigNow >= $3 ? "now" : "at " $3 ) ; }' "$rigTmp/out" )" "exec now"

echo "-- 4. a project with nothing to deploy, and what is refused --"
rigRun DistroDeployTools --manager-deploy-project-read rigrepo/cc-plain
rigAssert "a project that names nothing is one row" "$rigRc $( cat "$rigTmp/out" )" "0 deploy-project	rigrepo/cc-plain"
for rigName in bb-app rigrepo/none ; do
	rigRun DistroDeployTools --manager-deploy-project-read "$rigName"
	rigAssert "a name the list does not hold is refused: $rigName" \
		"$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F -- "no source project of that name: $rigName -- nothing is read" "$rigTmp/err" )" "1 0 1"
done
rigRun DistroDeployTools --manager-deploy-project-read "$rigProject/"
rigAssert "a folder that is no name of the index is refused, with nothing on stdout" \
	"$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F -- "the source index does not hold $rigProject/ -- nothing is read" "$rigTmp/err" )" "1 0 1"
rigRun DistroDeployTools --manager-deploy-project-read
rigAssert "a call with no project is refused with its syntax" \
	"$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F -- 'syntax is --manager-deploy-project-read <project>, got 0 argument(s) -- nothing is read' "$rigTmp/err" )" "1 0 1"

echo "-- 5. the help pair names it --"
rigHelp="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools"
rigAssert "the syntax is echoed and documented once each" \
	"$( grep -c -x -F -e 'echo "📘 syntax: DistroAgentsTools.fn.sh --manager-deploy-project-read <project>" >&2' "$rigHelp.exec.include" ) $( grep -c -x -F -e '📘 syntax: DistroAgentsTools.fn.sh --manager-deploy-project-read <project>' "$rigHelp.help.md" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER DEPLOY PROJECT READ CHECK FAILED: $rigFails of $(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'MANAGER_DEPLOY_PROJECT_READ: OK (%d assertions, offline)\n' "$rigPasses"
