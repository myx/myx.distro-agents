#!/usr/bin/env bash
## Behavioural check that the one bound on a network git call runs where the calling shell set -C, and hands its answer
## back. The subject is AgentsToolsTeamDataBound (AgentsTools.TeamDataBound.decl.include), called from a shell that set
## noclobber itself.
## Held: a fetch runs and returns 0 through the bound; the same fetch from a caller that set -C runs, returns 0, and leaves
## the remote's own head in FETCH_HEAD; a read of the remote from that caller gives the remote's own head; no scratch file
## of the bound is left behind; and the helper still refuses a call that has no workspace, running nothing.
## Red before the change: the helper writes its own scratch file with a plain `>`, which noclobber refuses, so the caller
## reads status 1 and its git call never runs.
## Offline: a bare repository on disk stands for the remote, and a stand-in git records that it was asked.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
command -v git > /dev/null || rigRefuse "git is not installed"
rigBoundInclude="$rigPackage/sh-lib/team-data/AgentsTools.TeamDataBound.decl.include"
[ -f "$rigBoundInclude" ] || rigRefuse "the bound include is not at $rigBoundInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigRealGit="$( rigRealToolPath git )" || rigRefuse "no git on PATH"
rigTmp="$( rigTempDir AgentsTeamDataBoundNoclobberCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
trap 'exit 1' INT TERM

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

rigWs="$rigTmp/ws"
rigData="$rigTmp/store"
rigRemote="$rigTmp/remote.git"
rigBin="$rigTmp/bin"
mkdir -p "$rigWs/.local/temp" "$rigData" "$rigBin" || rigRefuse "could not make the rig's folders"
export GIT_AUTHOR_NAME=rig GIT_AUTHOR_EMAIL=rig@example.invalid GIT_COMMITTER_NAME=rig GIT_COMMITTER_EMAIL=rig@example.invalid
git -C "$rigData" init -q || rigRefuse "could not init the rig store"
printf 'seed\n' > "$rigData/README.md"
git -C "$rigData" add -A && git -C "$rigData" commit -q -m seed || rigRefuse "could not seed the rig store"
git init -q --bare "$rigRemote" || rigRefuse "could not init the bare remote"
git -C "$rigData" remote add origin "$rigRemote" 2> /dev/null || :
git -C "$rigData" push -q "$rigRemote" HEAD:main 2> /dev/null || rigRefuse "could not seed the bare remote"
rigRemoteHead="$( git -C "$rigRemote" rev-parse main )" || rigRefuse "could not read the bare remote's head"

## A stand-in git notes every call it is asked to make, then runs the host's own git: the note is the proof that the bound
## ran a git at all, so a bound that returned without one cannot read as a pass.
cat > "$rigBin/git" <<'RIGSTUB'
#!/bin/sh
printf '%s\n' "$*" >> "$RIG_GIT_CALLS"
exec "$RIG_REAL_GIT" "$@"
RIGSTUB
chmod +x "$rigBin/git"

## One bound call in a shell of its own: the caller sets -C itself, or does not, and the call's own answer is left behind as
## its output, its stderr and its status.
rigBoundCall(){ ## result name, caller sets -C yes|no -- the call's own command and arguments follow
	local callName="$1" callNoClobber="$2"
	shift 2
	: > "$rigTmp/git-calls"
	env -u MDAT_DATA_ROOT -u MDAT_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
		PATH="$rigBin:$PATH" RIG_REAL_GIT="$rigRealGit" RIG_GIT_CALLS="$rigTmp/git-calls" \
		MMDAPP="$rigWs" MDSC_CMD=rig \
		bash -c '. "$1" ; shift ; case "$1" in yes) set -C ;; esac ; shift ; AgentsToolsTeamDataBound "the remote read" "$@"' \
		rig "$rigBoundInclude" "$callNoClobber" "$@" > "$rigTmp/$callName.out" 2> "$rigTmp/$callName.err"
	printf '%s' "$?" > "$rigTmp/$callName.rc"
}
rigCallStatus(){ cat "$rigTmp/$1.rc" 2> /dev/null ; }
rigCallHead(){ awk 'NR == 1 { print $1 ; }' "$rigTmp/$1.out" 2> /dev/null ; }
rigCallCalls(){ awk 'END { print NR + 0 ; }' "$rigTmp/git-calls" 2> /dev/null ; }

echo "-- 1. control: a fetch through the bound, by a caller with no -C --"
rigBoundCall plainFetch no git -C "$rigData" fetch -q origin main
rigAssert "the fetch runs and returns 0" "$( rigCallStatus plainFetch )" "0"
rigAssert "a git was asked, so the fetch reached the remote" "$( rigCallCalls )" "1"
rigAssert "the remote's own head stands in FETCH_HEAD" "$( awk 'NR == 1 { print $1 ; }' "$rigData/.git/FETCH_HEAD" 2> /dev/null )" "$rigRemoteHead"

echo "-- 2. the same fetch, from a caller that set -C --"
rigBoundCall noclobberFetch yes git -C "$rigData" fetch -q origin main
rigAssert "the fetch runs and returns 0" "$( rigCallStatus noclobberFetch )" "0"
rigAssert "a git was asked, so the fetch reached the remote" "$( rigCallCalls )" "1"
rigAssert "the remote's own head stands in FETCH_HEAD" "$( awk 'NR == 1 { print $1 ; }' "$rigData/.git/FETCH_HEAD" 2> /dev/null )" "$rigRemoteHead"
rigAssert "and nothing is said about a scratch file" "$( grep -c 'cannot overwrite\|cannot create' "$rigTmp/noclobberFetch.err" )" "0"

echo "-- 3. a read of the remote, from a caller that set -C --"
rigBoundCall noclobberRead yes git -C "$rigData" ls-remote origin refs/heads/main
rigAssert "the read runs and returns 0" "$( rigCallStatus noclobberRead )" "0"
rigAssert "and the remote's own head reaches the caller" "$( rigCallHead noclobberRead )" "$rigRemoteHead"

echo "-- 4. no scratch file of the bound is left behind --"
rigAssert "the temp folder holds no team-data-bound file" "$( ls -1 "$rigWs/.local/temp" 2> /dev/null | grep -c '^team-data-bound\.' )" "0"

echo "-- 5. control: the helper still refuses a call with no workspace, and runs nothing --"
rigNoWorkspaceRc=0
: > "$rigTmp/git-calls"
env -u MMDAPP -u MDAT_DATA_ROOT PATH="$rigBin:$PATH" RIG_REAL_GIT="$rigRealGit" RIG_GIT_CALLS="$rigTmp/git-calls" MDSC_CMD=rig \
	bash -c '. "$1" ; shift ; AgentsToolsTeamDataBound "the remote read" "$@"' \
	rig "$rigBoundInclude" git -C "$rigData" ls-remote origin refs/heads/main > "$rigTmp/nows.out" 2> "$rigTmp/nows.err" \
	|| rigNoWorkspaceRc=$?
rigAssert "it refuses" "$rigNoWorkspaceRc" "1"
rigAssert "and no git is asked" "$( awk 'END { print NR + 0 ; }' "$rigTmp/git-calls" )" "0"

printf '%s: %s passed, %s failed\n' "${0##*/}" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
