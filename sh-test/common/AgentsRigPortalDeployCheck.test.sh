#!/usr/bin/env bash
## AgentsRigPortalDeployCheck -- the deploy projects of the workspace in the Hub: the projects that name a host are listed, one is read with what a deploy of it stands on, its settings by name alone, one is deployed after its plan, a host is asked whether it answers, and the source is taken in.
## The cases are in AgentsRigPortalDeployCheck.py, beside this file. This part makes the workspace: a project with two hosts, one it requires, and one with nothing to deploy. A stand-in for ssh keeps its words and lets one host fail a check, and no host is contacted.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsRigPortalDeployCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigTmp/home/.ssh" "$rigTmp/stub" "$rigWs/output/deploy/rigrepo/bb-app" || exit 1
: > "$rigTmp/home/.ssh/client.key"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigDistroProject "$rigWs" rigrepo aa-base 'Provides: \
	image-install:exec-update-before:host/install/base.1.txt \
	image-install:context-variable:RIG_PASS:create:value-never-shown \
'
rigDistroProject "$rigWs" rigrepo bb-app 'Requires: aa-base
Provides: \
	deploy-ssh-target:one.example:2222 \
	deploy-ssh-target:two.example:22 \
	image-install:deploy-sync-files:data/web:/usr/local/www \
	image-install:exec-update-before:host/install/app.1.txt \
	image-install:exec-update-after:host/install/app.9.txt \
'
rigDistroProject "$rigWs" rigrepo cc-plain ''
: > "$rigWs/output/deploy/rigrepo/bb-app/deploy-script.full.txt"
mkdir -p "$rigWs/source/rigrepo/aa-base/host/install" "$rigWs/source/rigrepo/bb-app/host/install" || exit 1
for rigStep in aa-base/host/install/base.1.txt bb-app/host/install/app.1.txt bb-app/host/install/app.9.txt ; do echo 'echo step' > "$rigWs/source/rigrepo/$rigStep" ; done
printf '%s\n' '#!/bin/sh' "printf '%s\\n' \"\$*\" >> '$rigTmp/ssh.calls'" 'case "$*" in *two.example*" true") exit 255 ;; esac' 'cat > /dev/null' > "$rigTmp/stub/ssh"
chmod +x "$rigTmp/stub/ssh"
: > "$rigTmp/ssh.calls"
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
## the same tooling with no deploy package
for rigPart in agents .local system source ; do
	mkdir -p "$rigTmp/bare/myx/myx.distro-$rigPart" && cp -R "$MDLT_ORIGIN/myx/myx.distro-$rigPart/sh-lib" "$MDLT_ORIGIN/myx/myx.distro-$rigPart/sh-scripts" "$rigTmp/bare/myx/myx.distro-$rigPart/" || rigRefuse "the tooling could not be copied: $rigPart"
done
## and with no source package
mkdir -p "$rigTmp/sourceless/myx" && cp -R "$rigTmp/bare/myx/myx.distro-agents" "$rigTmp/bare/myx/myx.distro-.local" "$rigTmp/bare/myx/myx.distro-system" "$rigTmp/sourceless/myx/" || rigRefuse "the tooling could not be copied"
cd "$rigWs" || exit 1
env -i HOME="$rigTmp/home" PATH="$rigTmp/stub:$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig "$( command -v python3 )" -B "$rigPackage/sh-test/common/AgentsRigPortalDeployCheck.py" "$rigPackage" "$rigTmp/ssh.calls" "$rigTmp/bare" "$rigTmp/sourceless"
