#!/usr/bin/env bash
## AgentsGuardToolingPassCheck -- the git guard judges a member's own raw git, and never the git the sanctioned tooling runs.
## Held on the guard `git` itself, first on PATH, over a rig repository declared a source tree and one commit behind its remote:
##   1. the origin's own clonePull.Common, run as the script it is, completes: rc 0, and the tree's HEAD is the remote's tip;
##   2. a raw `git remote set-url`, `git checkout -b`, `git stash`, `git fetch` and `git pull` typed into a shell are refused, and the tree is as it was;
##   3. the same raw git in a wrapper script that is no tooling is refused;
##   4. a raw git whose shell text names a tooling folder is refused: a path in a command line is no tooling script;
##   5. a read through the guard runs (the control).
## Guards: sh-lib/common/AgentsTools.GitWrite.decl.include.
## Red: on a guard that judges every git, row 1 ends at `remote set-url`. Offline: every path under one temp tree.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigGuard="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.GitWrite.decl.include"
rigShare="$MDLT_ORIGIN/myx/myx.common/os-myx.common/host/tarball/share/myx.common"
[ -f "$rigGuard" ] && [ -f "$rigShare/bin/git/clonePull.Common" ] || { echo "⛔ ERROR: the guard or the pull script is not at the origin this workspace resolves -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsGuardToolingPassCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigSrc="$rigTmp/ws/source/rig.pkg"
mkdir -p "$rigTmp/home" "$rigTmp/ws/source" "$rigTmp/ws/.local/agents" || exit 1

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The real git, for the rig's own fixtures and for reading what a row left: never the guard.
rigGit(){ ## the arguments of git
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" GIT_CONFIG_NOSYSTEM=1 /usr/bin/git -c user.name=rig -c user.email=rig@rig.invalid "$@"
}
## One call as a run makes it: the guard folder first on PATH, the rig's source folder declared, the output kept for the row.
rigRun(){ ## row name, then the command and its words
	local runName="$1"
	shift
	rigRc=0
	env -i HOME="$rigTmp/home" PATH="$rigTmp/ws/.local/agents/guard-bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MYXROOT="$rigShare" MDAT_GIT_SOURCE_ROOTS="$rigTmp/ws/source" GIT_CONFIG_NOSYSTEM=1 "$@" > "$rigTmp/$runName.out" 2>&1 || rigRc=$?
}
## What a refused write must leave alone: the refs, the fetched tip, the origin address and the stash.
rigState(){
	rigGit -C "$rigSrc" for-each-ref --format='%(refname) %(objectname)' ; rigGit -C "$rigSrc" config --get remote.origin.url ; rigGit -C "$rigSrc" stash list
	[ ! -f "$rigSrc/.git/FETCH_HEAD" ] || cksum < "$rigSrc/.git/FETCH_HEAD"
}

rigGit init -q --bare "$rigTmp/remote.git" || exit 1
rigGit clone -q "$rigTmp/remote.git" "$rigTmp/seed" 2> /dev/null || exit 1
printf 'one\n' > "$rigTmp/seed/seed.txt"
rigGit -C "$rigTmp/seed" add -A && rigGit -C "$rigTmp/seed" commit -q -m one && rigGit -C "$rigTmp/seed" push -q origin HEAD || exit 1
rigGit clone -q "$rigTmp/remote.git" "$rigSrc" || exit 1
printf 'two\n' >> "$rigTmp/seed/seed.txt"
rigGit -C "$rigTmp/seed" commit -q -a -m two && rigGit -C "$rigTmp/seed" push -q origin HEAD || exit 1
rigTip="$( rigGit -C "$rigTmp/seed" rev-parse HEAD )"
( . "$rigGuard" && AgentsToolsGitGuardMake "$rigTmp/ws/.local/agents/guard-bin" ) || { echo "⛔ ERROR: the guard folder could not be made -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "the rig: the source tree stands one commit behind its remote" "$( [ "$( rigGit -C "$rigSrc" rev-parse HEAD )" != "$rigTip" ] && echo behind )" "behind"

echo "-- 5. a read through the guard runs --"
rigRun read git -C "$rigSrc" rev-parse --abbrev-ref HEAD
rigAssert "a read over the source tree" "$rigRc" "0"

echo "-- 2. a raw git typed into a shell is refused --"
rigBefore="$( rigState )"
printf 'dirty\n' >> "$rigSrc/seed.txt"
for rigWords in "remote set-url origin /nonexistent/rig" "checkout -b rig-raw" "stash" "fetch origin" "pull --ff-only" ; do
	rigRun raw bash -c "cd '$rigSrc' && git $rigWords"
	rigAssert "raw git $rigWords: refused, the tree as it was" "$( [ "$rigRc" -ne 0 ] && echo refused ):$( grep -c 'over a source tree' "$rigTmp/raw.out" 2> /dev/null || : ):$( [ "$( rigState )" = "$rigBefore" ] && echo same )" "refused:1:same"
done
rigAssert "the refusal of a raw pull names the tooling that does it" "$( grep -c 'Pull or Sync tooling' "$rigTmp/raw.out" 2> /dev/null || : )" "1"
rigGit -C "$rigSrc" checkout -q -- seed.txt

echo "-- 3. the same in a wrapper script that is no tooling --"
printf '#!/bin/sh\ncd "%s" && git checkout -b rig-wrap\n' "$rigSrc" > "$rigTmp/wrap.sh"
rigRun wrap /bin/sh "$rigTmp/wrap.sh"
rigAssert "a wrapper script: refused, the tree as it was" "$( [ "$rigRc" -ne 0 ] && echo refused ):$( [ "$( rigState )" = "$rigBefore" ] && echo same )" "refused:same"

echo "-- 4. a shell text that names a tooling folder is no tooling script --"
rigRun named bash -c "cd '$MDLT_ORIGIN/myx/myx.common' ; git -C '$rigSrc' checkout -b rig-named"
rigAssert "a tooling path in the text: refused, the tree as it was" "$( [ "$rigRc" -ne 0 ] && echo refused ):$( [ "$( rigState )" = "$rigBefore" ] && echo same )" "refused:same"

echo "-- 1. the sanctioned pull, run as the script it is --"
rigRun pull /bin/sh "$rigShare/bin/git/clonePull.Common" "$rigSrc" "$rigTmp/remote.git"
rigAssert "clonePull.Common completes, and the tree is at the remote's tip" "$rigRc:$( rigGit -C "$rigSrc" rev-parse HEAD )" "0:$rigTip"
rigAssert "and the guard refused nothing in it" "$( grep -c 'over a source tree' "$rigTmp/pull.out" 2> /dev/null || : )" "0"

if [ "$rigFailCount" -gt 0 ] ; then
	printf '⛔ GUARD TOOLING PASS CHECK FAILED: %d of %d assertion(s)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))"
	exit 1
fi
printf 'GUARD_TOOLING_PASS: OK (%d assertions, offline)\n' "$rigPassCount"
