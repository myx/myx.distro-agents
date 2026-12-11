#!/usr/bin/env bash
## Behavioural check on the clone at dispatch: a missing team-data store with a remote
## set is cloned by the first op of any kind; two first ops at once clone once; a clone
## that fails warns once and the op goes on; a clone that never answers is ended at the
## clone path's own bound; an existing clone is never touched. Temp
## stores and temp bare remotes only -- git runs here on this rig's own mktemp trees --
## and every op goes through one `env -i` whose child refuses to run outside that tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
command -v git > /dev/null || rigRefuse "git is not installed"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
## The clone runs myx.common git/clonePull from MYXROOT, and no op can reach it without one.
rigMyx="$MDLT_ORIGIN/myx/myx.common/os-myx.common/host/tarball/share/myx.common"
[ -f "$rigMyx/bin/git/clonePull.Common" ] || rigRefuse "myx.common git/clonePull is missing: $rigMyx"
rigTmp="$( rigTempDir AgentsTeamDataCloneAtDispatchCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## The store's commit thread, and every other thread a scene started, ends before the rig goes (rigControlThreadsEnd, T1905Z).
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
export GIT_AUTHOR_NAME=rig GIT_AUTHOR_EMAIL=rig@example.invalid GIT_COMMITTER_NAME=rig GIT_COMMITTER_EMAIL=rig@example.invalid

## The remote every scenario clones from: one seed commit on main.
git init -q --bare "$rigTmp/remote.git" || rigRefuse "could not init the bare remote"
git -C "$rigTmp" init -q -b main seed 2>/dev/null || { git -C "$rigTmp" init -q seed && git -C "$rigTmp/seed" checkout -q -b main ; }
printf 'seed\n' > "$rigTmp/seed/README.md"
git -C "$rigTmp/seed" add -A && git -C "$rigTmp/seed" commit -q -m seed && git -C "$rigTmp/seed" push -q "$rigTmp/remote.git" main 2>/dev/null \
	|| rigRefuse "could not seed the bare remote"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigScenario(){ ## name, TEAM_DATA_GIT_REMOTE value
	rigDir="$rigTmp/$1"
	mkdir -p "$rigDir/ws/.local/.agents" "$rigDir/home/skills/magic-tester"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigDir/home/skills/magic-tester/magic-tester.basic.md"
	printf 'TEAM_DATA_GIT_REMOTE=%s\nTEAM_DATA_BRANCH=main\n' "$2" > "$rigDir/ws/.local/.agents/magic-team.agent.env"
}
## A myx.root of the rig's own, holding the one git helper the clone reaches and its body as given.
rigStubMyx(){ ## name, the body of bin/git/clonePull.Common
	mkdir -p "$rigTmp/$1/bin/git" "$rigTmp/$1/bin/lib" || exit 1
	printf 'stub\n' > "$rigTmp/$1/bin/lib/catMarkdown.Common"
	printf '#!/bin/sh\n%s\n' "$2" > "$rigTmp/$1/bin/git/clonePull.Common"
	chmod +x "$rigTmp/$1/bin/git/clonePull.Common"
}
## One op writing a note, guarded; the store is $rigDir/store unless named.
rigOp(){ ## result file, store path, myx root, the bound in seconds
	printf 'rig note\n' > "$rigDir/note.in"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigDir/home" PATH="/usr/bin:/bin" MMDAPP="$rigDir/ws" MDAT_DATA_ROOT="$2" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MYXROOT="${3:-$rigMyx}" MDAT_TEAM_DATA_GIT_BOUND_SECONDS="${4:-120}" MDAT_SKILLSET_ROOT="$rigDir/home/skills" MDAT_SPAWN_AGENT=magic-tester \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" GIT_AUTHOR_NAME=rig GIT_AUTHOR_EMAIL=rig@example.invalid GIT_COMMITTER_NAME=rig GIT_COMMITTER_EMAIL=rig@example.invalid \
		RIG_TMP="$rigTmp" RIG_FN="$rigFn" RIG_NOTE="$rigDir/note.in" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MDAT_DATA_ROOT outside the rig tree" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" --upsert-inbox-note --team-member magic-tester note-rig.md --from-file "$RIG_NOTE"
		' > "$1" 2> "$1.err"
	printf '%s' "$?" > "$1.rc"
}
rigHolds(){ ## file, text
	grep -q -F -- "$2" "$1" && printf yes || printf no
}

echo "-- a missing store with a remote set is cloned by the first op --"
rigScenario first "$rigTmp/remote.git"
rigOp "$rigDir/r" "$rigDir/store"
rigAssert "the store is now a clone"                   "$( [ -d "$rigDir/store/.git" ] && printf yes || printf no )" yes
rigAssert "holding the remote's content"               "$( cat "$rigDir/store/README.md" 2>/dev/null )" seed
rigAssert "and the op's own write landed in it"        "$( [ -f "$rigDir/store/inboxes/magic-tester/incoming/note-rig.md" ] && printf yes || printf no )" yes
rigAssert "the clone is said"                          "$( rigHolds "$rigDir/r.err" "no local board existed, cloned $rigTmp/remote.git (main) into $rigDir/store" )" yes

echo "-- two first ops at once clone once --"
rigScenario twice "$rigTmp/remote.git"
rigOp "$rigDir/a" "$rigDir/store" &
rigOp "$rigDir/b" "$rigDir/store" &
wait
rigAssert "exactly one of them cloned"                 "$( cat "$rigDir/a.err" "$rigDir/b.err" | grep -c 'no local board existed, cloned' || : )" 1
rigAssert "and the store is one clone"                 "$( git -C "$rigDir/store" rev-parse --is-inside-work-tree 2>/dev/null )" true

echo "-- a clone that fails warns once, and the op goes on --"
rigScenario fails "$rigTmp/missing.git"
rigOp "$rigDir/f" "$rigDir/store"
rigAssert "one warning"                                "$( grep -c 'cloning .* failed, so this write stays local and uncommitted' "$rigDir/f.err" || : )" 1
rigAssert "the op still wrote its note"                "$( [ -f "$rigDir/store/inboxes/magic-tester/incoming/note-rig.md" ] && printf yes || printf no )" yes

echo "-- the clone path's own bound ends a clone that never answers --"
rigStubMyx slow 'exec sleep 30'
rigScenario bound "$rigTmp/remote.git"
rigOp "$rigDir/bd" "$rigDir/store" "$rigTmp/slow" 1
rigAssert "the bound ends the clone it named"          "$( rigHolds "$rigDir/bd.err" "the clone of the store was still running after 1s, so it was ended and its caller reads a failure" )" yes
rigAssert "and the failed clone is said once"          "$( grep -c 'cloning .* failed, so this write stays local and uncommitted' "$rigDir/bd.err" || : )" 1
rigAssert "the op still wrote its note"                "$( [ -f "$rigDir/store/inboxes/magic-tester/incoming/note-rig.md" ] && printf yes || printf no )" yes

echo "-- control: that same root's helper is reached, and a quick clone lands --"
rigStubMyx quick 'exec git clone -q --branch "$3" "$2" "$1" 2>/dev/null'
rigScenario stub "$rigTmp/remote.git"
rigOp "$rigDir/st" "$rigDir/store" "$rigTmp/quick"
rigAssert "the helper the clone path names is reached" "$( [ -d "$rigDir/store/.git" ] && printf yes || printf no )" yes
rigAssert "and that clone is said"                     "$( rigHolds "$rigDir/st.err" "no local board existed, cloned $rigTmp/remote.git (main) into $rigDir/store" )" yes

echo "-- control: an existing clone is not touched --"
rigScenario existing "$rigTmp/missing.git"
git clone -q "$rigTmp/remote.git" "$rigDir/store" 2>/dev/null || rigRefuse "could not make the existing clone"
rigOp "$rigDir/e" "$rigDir/store"
rigAssert "no clone is attempted against a remote that would fail" "$( grep -c -E 'cloned|cloning' "$rigDir/e.err" || : )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ TEAM DATA CLONE AT DISPATCH CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'TEAM_DATA_CLONE_AT_DISPATCH: OK (%d assertions, offline, temp stores only)\n' "$rigPassCount"
