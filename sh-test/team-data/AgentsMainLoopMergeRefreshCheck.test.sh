#!/usr/bin/env bash
## Behavioural check: the main loop's team-data refresh takes the team-data merge, never a fast-forward only pull. Held, on
## a bare remote and two clones that diverged, the store being one of them:
##   1. the refresh succeeds and reports the store's team data ok
##   2. the store keeps its own file and gains the other clone's
##   3. the store's own commit reaches the remote, and the remote holds both files
## Offline: every repository is this rig's own.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMainLoopMergeRefreshCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export GIT_AUTHOR_NAME=rig GIT_AUTHOR_EMAIL=rig@rig GIT_COMMITTER_NAME=rig GIT_COMMITTER_EMAIL=rig@rig
rigRemote="$rigTmp/remote.git" rigOther="$rigTmp/other" rigStore="$rigTmp/store"
git init -q --bare -b main "$rigRemote"
git clone -q "$rigRemote" "$rigOther" 2> /dev/null
( cd "$rigOther" && git checkout -q -b main && echo base > base.md && git add . && git commit -qm base && git push -q origin main )
git clone -q -b main "$rigRemote" "$rigStore"
( cd "$rigOther" && echo other > other-only.md && git add . && git commit -qm other && git push -q origin main )
( cd "$rigStore" && echo rig > rig-only.md && git add . && git commit -qm rig )
mkdir -p "$rigTmp/ws/.local/temp" "$rigTmp/ws/.local/agents" "$rigTmp/ws/.local/.agents"
## The push the third row reads goes only where the store's remote is configured, as the close push does.
printf 'TEAM_DATA_GIT_REMOTE=%s\n' "$rigRemote" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
export MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigStore" MDSC_CMD=rig
## The refresh function, read from the main loop's own source and run alone.
rigFn="$( awk '/^\t\tAgentsToolsMainLoopSyncTeamData\(\) \{/{onFlag=1;} onFlag{print;} onFlag&&/^\t\t\}$/{exit;}' "$rigPackage/sh-lib/magic/AgentsTools.InternMainLoop.exec.include" )"
[ -n "$rigFn" ] || { echo "⛔ ERROR: the refresh function was not found -- refusing to report a result" >&2 ; exit 1 ; }
eval "$rigFn"
mainLoopDataRemote="$rigRemote" mainLoopDataBranch="main" mainLoopTeamData="" mainLoopTeamDataFailures=0
## One call, in this shell: mainLoopTeamData is the refresh's own report, and a second call would
## report on a store the first one already settled.
AgentsToolsMainLoopSyncTeamData
rigFail=0
if [ "$mainLoopTeamData" = "ok" ] ; then echo "✅ 1. the refresh reports ok"
else echo "❌ 1. the refresh reports '$mainLoopTeamData' -- see its own lines above" ; rigFail=1 ; fi
if [ -f "$rigStore/rig-only.md" ] && [ -f "$rigStore/other-only.md" ] ; then echo "✅ 2. the store keeps its own file and gains the other's"
else echo "❌ 2. the store lacks a file: $( ls "$rigStore" | tr '\n' ' ' )" ; rigFail=1 ; fi
rigRemoteFiles="$( git --git-dir="$rigRemote" ls-tree --name-only main | tr '\n' ' ' )"
case "$rigRemoteFiles" in *other-only.md*rig-only.md*|*rig-only.md*other-only.md*) echo "✅ 3. the remote holds both: $rigRemoteFiles" ;;
	*) echo "❌ 3. the remote holds: $rigRemoteFiles" ; rigFail=1 ;; esac
exit "$rigFail"
