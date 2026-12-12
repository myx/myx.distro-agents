#!/usr/bin/env bash
## Behavioural check that a network git call of the team-data store gives up at its bound, and its caller reads the failure
## instead of hanging. The subject is the store's own head fetch (AgentsToolsTeamDataThreadHeadRun, AgentsTools.TeamDataThread.decl.include),
## run against a git that stands in for a remote which never answers.
## Held: the call returns within its bound, its answer's first line is `failed`, and the answer carries the reason the bound fired.
## Red before the change: the fetch has no bound, so the call never returns and the check's own wait runs out.
## Offline: a temp store and a temp git on PATH. No network, no real remote.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
command -v git > /dev/null || rigRefuse "git is not installed"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-processes.include.sh" || exit 1
rigRealGit="$( rigRealToolPath git )" || rigRefuse "no git on PATH"
rigTmp="$( rigTempDir AgentsTeamDataNetworkBoundCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigProcSignalWithChildren TERM ${rigCallPid:-} ${rigHungPid:-} ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM

rigHeadInclude="$rigPackage/sh-lib/team-data/AgentsTools.TeamDataThread.decl.include"
[ -f "$rigHeadInclude" ] || rigRefuse "the thread include is not at $rigHeadInclude"
rigBound=3
rigWait=15
rigData="$rigTmp/store"
rigBin="$rigTmp/bin"
mkdir -p "$rigData" "$rigBin" "$rigTmp/ws/.local/temp" || rigRefuse "could not make the rig's folders"
export GIT_AUTHOR_NAME=rig GIT_AUTHOR_EMAIL=rig@example.invalid GIT_COMMITTER_NAME=rig GIT_COMMITTER_EMAIL=rig@example.invalid
git -C "$rigData" init -q || rigRefuse "could not init the rig store"
printf 'seed\n' > "$rigData/README.md"
git -C "$rigData" add -A && git -C "$rigData" commit -q -m seed || rigRefuse "could not seed the rig store"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
	return 0
}

## The head fetch, in a shell of its own, as the thread runs it: the store's git, its own process, its answer captured.
## It is started with its output already redirected, never through a command substitution, which would wait for the call.
rigHeadStart(){ ## result name -- sets rigCallPid
	(
		cd "$rigTmp/ws" || exit 1
		env -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
			PATH="$rigBin:$PATH" RIG_REAL_GIT="$rigRealGit" RIG_HANG_PIDFILE="$rigTmp/hang.pid" \
			MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
			MDAT_TEAM_DATA_GIT_BOUND_SECONDS="$rigBound" MDAT_WORKSPACE_MODE=team-rig \
			bash -c '. "$1" ; AgentsToolsTeamDataThreadHeadRun README.md main blobs' rig "$rigHeadInclude" \
			> "$1.out" 2> "$1.err"
		printf '%s' "$?" > "$1.rc"
	) &
	rigCallPid=$!
	rigProcNote "$rigCallPid"
}

echo "-- 1. a fetch that never answers gives up at its bound --"
## A fetch never answers: the stand-in notes its own process and sleeps. Every other git call is the host's own.
cat > "$rigBin/git" <<'RIGSTUB'
#!/bin/sh
for rigArg in "$@" ; do
	case "$rigArg" in
		fetch) printf '%s\n' "$$" > "$RIG_HANG_PIDFILE" ; exec sleep 300 ;;
	esac
done
exec "$RIG_REAL_GIT" "$@"
RIGSTUB
chmod +x "$rigBin/git"
rigHeadStart "$rigTmp/call"
rigCallStart="$SECONDS"
while kill -0 "$rigCallPid" 2> /dev/null && [ "$(( SECONDS - rigCallStart ))" -lt "$rigWait" ] ; do sleep 1 ; done
rigReturned="yes"
if kill -0 "$rigCallPid" 2> /dev/null ; then
	rigReturned="no"
	rigProcSignalWithChildren TERM "$rigCallPid"
	wait "$rigCallPid" 2> /dev/null || :
fi
rigElapsed=$(( SECONDS - rigCallStart ))
[ ! -s "$rigTmp/hang.pid" ] || { IFS= read -r rigHungPid < "$rigTmp/hang.pid" || : ; rigProcNote "$rigHungPid" ; }
rigProcSignalWithChildren TERM ${rigHungPid:-}
rigAssert "the call returns within its bound of ${rigBound}s, in ${rigElapsed}s" "$rigReturned" "yes"

echo "-- 2. its caller reads a failure, not a hang --"
rigAssert "the answer's first line is failed" "$( sed -n 1p "$rigTmp/call.out" )" "failed"
rigAssert "and the answer carries the reason the bound fired" "$( grep -c 'still running after 3s' "$rigTmp/call.out" )" "1"
## The head fetch's own caller takes its answer with stderr merged, so the bound's line reaches that answer. A person reading the
## run sees it on stderr where the call site leaves stderr alone, which is measured here on the bound itself.
rigHangOut="$( env MMDAPP="$rigTmp/ws" MDAT_TEAM_DATA_GIT_BOUND_SECONDS="$rigBound" \
	bash -c '. "$1" ; AgentsToolsTeamDataBound "the fetch of the head check" sleep 60' rig "$rigPackage/sh-lib/team-data/AgentsTools.TeamDataBound.decl.include" 2> "$rigTmp/bound.err" )" || :
rigAssert "the bound says on stderr which call it ended and at what bound" "$( grep -c 'the fetch of the head check was still running after 3s' "$rigTmp/bound.err" )" "1"

echo "-- 3. control: a fetch that answers is not touched --"
printf '#!/bin/sh\nexec "$RIG_REAL_GIT" "$@"\n' > "$rigBin/git"
chmod +x "$rigBin/git"
git init -q --bare "$rigTmp/remote.git" || rigRefuse "could not init the bare remote"
git -C "$rigData" remote add origin "$rigTmp/remote.git" 2> /dev/null || :
git -C "$rigData" push -q "$rigTmp/remote.git" HEAD:main 2> /dev/null || rigRefuse "could not seed the bare remote"
rigHeadStart "$rigTmp/control"
wait "$rigCallPid" 2> /dev/null || :
rigAssert "a fetch that answers reads ok" "$( sed -n 1p "$rigTmp/control.out" )" "ok"
rigAssert "and says nothing about a bound" "$( grep -c 'was still running after' "$rigTmp/control.err" )" "0"

printf '%s: %s passed, %s failed\n' "${0##*/}" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
