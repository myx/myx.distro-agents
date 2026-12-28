#!/usr/bin/env bash
## AgentsGuardToolingPassCheck -- the git guard judges a member's own raw git, and never the git the sanctioned tooling runs.
## Held on the guard `git` itself, first on PATH, over a rig repository declared a source tree and one commit behind its remote:
##   1. the origin's own clonePull.Common, run as the script it is, completes: rc 0, and the tree's HEAD is the remote's tip;
##   2. a raw `git remote set-url`, `git checkout -b`, `git stash`, `git fetch` and `git pull` typed into a shell are refused, and the tree is as it was;
##   3. the same raw git in a wrapper script that is no tooling is refused;
##   4. a raw git whose shell text names a tooling folder is refused: a path in a command line is no tooling script;
##   5. a read through the guard runs (the control);
##   6. a tooling call (a .fn.sh wherever it lies, a workspace console, or `Distro <Tool>` with <Tool>.fn.sh on PATH) runs its git
##      where its MMDAPP is the selected workspace, and under the console of another workspace it is refused with the way to select it;
##   7. a raw git under the entry that serves a member is refused: the serving entry is no tooling call;
##   8. the guard folder's bash-env.sh rejects the tooling call itself under the console of another workspace, before its first command;
##   9. a member holding Git:<tree>/** runs its git write there; 10. one that does not is refused;
##   11. the served text layer (AgentsToolsGitWriteStop) lets the held write through as well.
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
( . "${rigGuard%/*}/AgentsTools.GitGuardMake.decl.include" && AgentsToolsGitGuardMake "$rigTmp/ws/.local/agents/guard-bin" ) || { echo "⛔ ERROR: the guard folder could not be made -- refusing to report a result" >&2 ; exit 1 ; }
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

echo "-- 6. a tooling call runs where its MMDAPP is the selected workspace, wherever its .fn.sh lies --"
rigTool="$rigTmp/tree/myx/rig.tools/sh-scripts/RigTools.fn.sh" ; rigServe="$rigTmp/tree/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
mkdir -p "${rigTool%/*}" "${rigServe%/*}" "$rigTmp/other-ws" || exit 1
printf '%s\n' '#!/usr/bin/env bash' 'echo rig-tool-body-ran' 'RigPull(){ git -C "$1" remote set-url origin "$2" ; }' '( eval "RigPull \"$1\" \"$2\"" ) & wait $!' > "$rigTool"
printf '%s\n' '#!/usr/bin/env bash' 'bash -c "$2" ; exit $?' > "$rigServe"
printf '%s\n' '#!/usr/bin/env bash' 'bash -c "$1" ; exit $?' | tee "$rigTmp/ws/DistroLocalConsole.sh" > "$rigTmp/other-ws/DistroLocalConsole.sh"
chmod +x "$rigTool" "$rigServe" "$rigTmp/ws/DistroLocalConsole.sh" "$rigTmp/other-ws/DistroLocalConsole.sh"
rigRun tool bash "$rigServe" --intern-mcp-request "bash '$rigTool' '$rigSrc' '$rigTmp/remote.git' ; :"
rigAssert "a .fn.sh outside the workspace, under the entry that serves a member: runs" "$rigRc:$( grep -c 'over a source tree' "$rigTmp/tool.out" 2> /dev/null || : )" "0:0"
rigRun own bash "$rigTmp/ws/DistroLocalConsole.sh" "bash '$rigTool' '$rigSrc' '$rigTmp/remote.git' ; :"
rigAssert "under the console of its own workspace: runs" "$rigRc:$( grep -c 'over a source tree' "$rigTmp/own.out" 2> /dev/null || : )" "0:0"
rigRun foreign bash "$rigTmp/other-ws/DistroLocalConsole.sh" "bash '$rigTool' '$rigSrc' /nonexistent/rig ; :"
rigAssert "under the console of another workspace: refused, naming how to select it, the origin as it was" "$( grep -c 'is a tooling call under the console of the workspace' "$rigTmp/foreign.out" 2> /dev/null || : ):$( grep -c 'workspace parameter' "$rigTmp/foreign.out" 2> /dev/null || : ):$( grep -c 'myxdistro-pipeline.md' "$rigTmp/foreign.out" 2> /dev/null || : ):$( rigGit -C "$rigSrc" config --get remote.origin.url )" "1:1:1:$rigTmp/remote.git"

echo "-- 6d. Distro <Tool>: tooling only where <Tool>.fn.sh is an executable on PATH --"
rigText='Distro(){ local distroTool ; distroTool="$( type -P "$1.fn.sh" )" ; shift ; . "$distroTool" "$@" ; } ; Distro RigTools "$0" "$1" ; :'
rigRun distro PATH="$rigTmp/ws/.local/agents/guard-bin:${rigTool%/*}:/usr/bin:/bin:/usr/sbin:/sbin" bash -c "$rigText" "$rigSrc" "$rigTmp/remote.git"
rigAssert "Distro RigTools, its .fn.sh on PATH: runs" "$rigRc:$( grep -c 'over a source tree' "$rigTmp/distro.out" 2> /dev/null || : )" "0:0"
rigRun nodistro bash -c 'Distro(){ git -C "$0" remote set-url origin /nonexistent/rig ; } ; Distro NoSuchRigTool ; :' "$rigSrc"
rigAssert "Distro NoSuchRigTool, no .fn.sh on PATH: refused, the origin as it was" "$( grep -c 'over a source tree' "$rigTmp/nodistro.out" 2> /dev/null || : ):$( rigGit -C "$rigSrc" config --get remote.origin.url )" "1:$rigTmp/remote.git"

echo "-- 8. bash-env.sh rejects the tooling call itself, git or not, under the console of another workspace --"
rigRun envforeign BASH_ENV="$rigTmp/ws/.local/agents/guard-bin/bash-env.sh" MDAT_GIT_GUARD_FOLDER="$rigTmp/ws/.local/agents/guard-bin" bash "$rigTmp/other-ws/DistroLocalConsole.sh" "bash '$rigTool' '$rigSrc' /nonexistent/rig"
rigAssert "rejected before its first command, naming how to select the workspace" "$( [ "$rigRc" -ne 0 ] && echo rejected ):$( grep -c 'is a tooling call under the console of the workspace' "$rigTmp/envforeign.out" 2> /dev/null || : ):$( grep -c 'rig-tool-body-ran' "$rigTmp/envforeign.out" 2> /dev/null || : ):$( rigGit -C "$rigSrc" config --get remote.origin.url )" "rejected:1:0:$rigTmp/remote.git"
rigRun envown BASH_ENV="$rigTmp/ws/.local/agents/guard-bin/bash-env.sh" MDAT_GIT_GUARD_FOLDER="$rigTmp/ws/.local/agents/guard-bin" bash "$rigTmp/ws/DistroLocalConsole.sh" "bash '$rigTool' '$rigSrc' '$rigTmp/remote.git'"
rigAssert "under the console of its own workspace: runs" "$rigRc:$( grep -c 'is a tooling call' "$rigTmp/envown.out" 2> /dev/null || : )" "0:0"
rigRun envpassed MDAT_GIT_GUARD_TOOLING="$rigTmp/ws|$$" BASH_ENV="$rigTmp/ws/.local/agents/guard-bin/bash-env.sh" MDAT_GIT_GUARD_FOLDER="$rigTmp/ws/.local/agents/guard-bin" bash "$rigTmp/other-ws/DistroLocalConsole.sh" "bash '$rigTool' '$rigSrc' /nonexistent/rig"
rigAssert "a pass kept above the console of another workspace still rejects below it" "$( [ "$rigRc" -ne 0 ] && echo rejected ):$( grep -c 'is a tooling call under the console of the workspace' "$rigTmp/envpassed.out" 2> /dev/null || : ):$( grep -c 'rig-tool-body-ran' "$rigTmp/envpassed.out" 2> /dev/null || : ):$( rigGit -C "$rigSrc" config --get remote.origin.url )" "rejected:1:0:$rigTmp/remote.git"

echo "-- 9-11. a Git grant over the tree lifts the refusal --"
for rigName in magic-developer keeper-myx ; do
	mkdir -p "$rigTmp/ws/.local/agents/members/$rigName" || exit 1
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigName" > "$rigTmp/ws/.local/agents/members/$rigName/SKILL.md"
done
printf 'magic-developer:ws:tool:Git:%s/**\n' "$rigSrc" > "$rigTmp/ws/.local/agents/permissions.registry"
rigRun granted MDAT_SPAWN_AGENT=magic-developer MDAT_SPAWN_SESSION_ID=rig-git-grant bash "$rigServe" --intern-mcp-request "git -C '$rigSrc' checkout -q -b rig-granted ; :"
rigAssert "a member holding Git over the tree: its git write runs" "$( grep -c 'over a source tree' "$rigTmp/granted.out" 2> /dev/null || : ):$( rigGit -C "$rigSrc" rev-parse --verify -q refs/heads/rig-granted > /dev/null && echo made )" "0:made"
rigRun ungranted MDAT_SPAWN_AGENT=keeper-myx MDAT_SPAWN_SESSION_ID=rig-git-grant bash "$rigServe" --intern-mcp-request "git -C '$rigSrc' checkout -q -b rig-ungranted ; :"
rigAssert "a member without it: refused, the tree as it was" "$( grep -c 'over a source tree' "$rigTmp/ungranted.out" 2> /dev/null || : ):$( rigGit -C "$rigSrc" rev-parse --verify -q refs/heads/rig-ungranted > /dev/null || echo absent )" "1:absent"
rigRun textlayer MDAT_SPAWN_AGENT=magic-developer MDAT_SPAWN_SESSION_ID=rig-git-grant bash -c '. "$0" && AgentsToolsGitWriteStop rig-git-grant magic-developer "git -C $1 checkout -b rig-text" "$1" ; echo "stop=$?"' "${rigGuard%/*}/AgentsTools.GitWriteStop.decl.include" "$rigSrc"
rigAssert "the served text layer lets the held write through" "$( grep -c 'stop=1' "$rigTmp/textlayer.out" 2> /dev/null || : )" "1"

echo "-- 7. a raw git under the entry that serves a member --"
rigRun served bash "$rigServe" --intern-mcp-request "git -C '$rigSrc' checkout -b rig-served ; :"
rigAssert "a raw git under the serving entry: refused" "$( grep -c 'over a source tree' "$rigTmp/served.out" 2> /dev/null || : ):$( rigGit -C "$rigSrc" rev-parse --verify -q refs/heads/rig-served > /dev/null || echo absent )" "1:absent"

if [ "$rigFailCount" -gt 0 ] ; then
	printf '⛔ GUARD TOOLING PASS CHECK FAILED: %d of %d assertion(s)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))"
	exit 1
fi
printf 'GUARD_TOOLING_PASS: OK (%d assertions, offline)\n' "$rigPassCount"
