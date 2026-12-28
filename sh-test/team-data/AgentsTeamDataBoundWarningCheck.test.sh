#!/usr/bin/env bash
## Behavioural check that a bound call of the team-data store leaves the bound's own warning on stderr, where its caller reads it.
## The subject is the store's fetch before a pull (AgentsToolsTeamDataPrepareSyncLocked, AgentsTools.TeamDataSyncWithRemote.decl.include),
## run against a git that stands in for a remote which never answers.
## Held: the call returns within its bound, and stderr carries the bound's own line naming that fetch and its bound.
## Held too: that line is all stderr holds and stdout stays empty, so the warning is the one change.
## Red before the change: the site sends the fetch's stderr to /dev/null, so the bound fires and no line says so.
## Control: the same call where the fetch answers prints nothing on stderr.
## Offline: a temp store, a temp bare origin and a temp git on PATH. No network.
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
rigTmp="$( rigTempDir AgentsTeamDataBoundWarningCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigProcSignalWithChildren TERM ${rigCallPid:-} ${rigHungPid:-} ; rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM

rigCommitInclude="$rigPackage/sh-lib/team-data/AgentsTools.TeamDataSyncWithRemote.decl.include"
[ -f "$rigCommitInclude" ] || rigRefuse "the commit include is not at $rigCommitInclude"
rigBound=3
rigWait=15
rigStore="$rigTmp/store"
rigOrigin="$rigTmp/origin.git"
rigBin="$rigTmp/bin"
mkdir -p "$rigStore" "$rigBin" "$rigTmp/ws/.local/temp" || rigRefuse "could not make the rig's folders"
export GIT_AUTHOR_NAME=rig GIT_AUTHOR_EMAIL=rig@example.invalid GIT_COMMITTER_NAME=rig GIT_COMMITTER_EMAIL=rig@example.invalid
git -C "$rigStore" init -q || rigRefuse "could not init the rig store"
printf 'seed\n' > "$rigStore/README.md"
git -C "$rigStore" add -A && git -C "$rigStore" commit -q -m seed || rigRefuse "could not seed the rig store"
git init -q --bare "$rigOrigin" || rigRefuse "could not init the bare origin"
git -C "$rigStore" remote add origin "$rigOrigin" 2> /dev/null || :
git -C "$rigStore" push -q "$rigOrigin" HEAD:main 2> /dev/null || rigRefuse "could not push the rig store to its origin"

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

## The fetch before a pull, in a shell of its own, as the store's own writer runs it: its stdout and stderr each to a file, so
## the bound's own output has nowhere to hide. It is started with its output already redirected, never through a command
## substitution, which would wait for the call.
rigPrepareStart(){ ## result name -- sets rigCallPid
	(
		cd "$rigTmp/ws" || exit 1
		env -u CLAUDE_CODE_ENTRYPOINT -u MDAT_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
			PATH="$rigBin:$PATH" RIG_REAL_GIT="$rigRealGit" RIG_HANG_PIDFILE="$rigTmp/hang.pid" \
			MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigStore" MDLT_ORIGIN="$MDLT_ORIGIN" \
			MDAT_TEAM_DATA_GIT_BOUND_SECONDS="$rigBound" MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_WORKSPACE_MODE=team-rig \
			bash -c '. "$1" ; AgentsToolsTeamDataPrepareSyncLocked the-check main' rig "$rigCommitInclude" \
			> "$1.out" 2> "$1.err"
	) &
	rigCallPid=$!
	rigProcNote "$rigCallPid"
}
rigPrepareWait(){ ## result name -- waits for the call or ends it at the check's own wait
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
	return 0
}

echo "-- 1. a bound that fires says so on the stderr its caller reads --"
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
rigPrepareStart "$rigTmp/fired"
rigPrepareWait "$rigTmp/fired"
rigAssert "the call returns within its bound of ${rigBound}s, in ${rigElapsed}s" "$rigReturned" "yes"
rigAssert "the bound fires, and stderr names the call it ended at its bound" \
	"$( grep -c "the store's fetch before a pull was still running after 3s" "$rigTmp/fired.err" )" "1"
rigAssert "and that line is all stderr holds" "$( grep -c . "$rigTmp/fired.err" )" "1"
rigAssert "the caller's stdout is unchanged: it holds nothing" "$( grep -c . "$rigTmp/fired.out" )" "0"

echo "-- 2. control: a fetch that answers prints nothing on stderr --"
printf '#!/bin/sh\nexec "$RIG_REAL_GIT" "$@"\n' > "$rigBin/git"
chmod +x "$rigBin/git"
rigPrepareStart "$rigTmp/answered"
rigPrepareWait "$rigTmp/answered"
rigAssert "a fetch that answers returns at once" "$rigReturned" "yes"
rigAssert "and says nothing about a bound" "$( grep -c 'was still running after' "$rigTmp/answered.err" )" "0"
rigAssert "and stderr stays empty" "$( grep -c . "$rigTmp/answered.err" )" "0"
rigAssert "and the caller's stdout is still empty" "$( grep -c . "$rigTmp/answered.out" )" "0"

printf '%s: %s passed, %s failed\n' "${0##*/}" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
