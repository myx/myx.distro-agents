#!/usr/bin/env bash
## Behavioural check that the git guard fails closed. A git write over a source tree is refused, and the list of source trees
## comes from SandboxLinks. Where that list cannot be made, a path in a source tree must still answer as one: an empty list
## would let a write reach uncommitted work. Held:
##   1. control: with the whole package, a path in a source tree is one, and a path outside every tree is not
##   2. with the producer of the list absent, a path in a source tree still answers as one
##   3. with the guard's part files absent, a write, a push, a clone and a served text are each refused
## Red: with the producer absent the guard once answered that no path was in a source tree; and a guard copy whose part load
## carries no `|| return 1` runs the clone, which this check watches. Offline: every git here is a stub that only marks a file.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsGitSourceRootsClosedCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
rigAsk(){ ## origin, path -- prints 0 where the guard answers a source tree, 1 where it does not
	( MDLT_ORIGIN="$1" ; . "$1/myx/myx.distro-agents/sh-lib/common/AgentsTools.GitWrite.decl.include" ; . "$1/myx/myx.distro-agents/sh-lib/common/AgentsTools.GitTreeIsSource.decl.include" ; AgentsToolsGitTreeIsSource "$2" ) > /dev/null 2>&1
	echo "$?"
}
[ -d "$MMDAPP/source" ] || rigRefuse "the workspace has no source tree at $MMDAPP/source, so no path can be in one"
mkdir -p "$rigTmp/origin/myx/myx.distro-agents/sh-lib/common" \
	&& cp "$rigPkg/sh-lib/common/AgentsTools.GitWrite.decl.include" "$rigPkg/sh-lib/common/AgentsTools.GitTreeIsSource.decl.include" "$rigTmp/origin/myx/myx.distro-agents/sh-lib/common/" \
	|| rigRefuse "could not make the origin that lacks the producer"

echo "-- 1. control: the whole package tells the two paths apart --"
rigAssert "a path in the source tree, and a path outside every tree" \
	"$( rigAsk "$MDLT_ORIGIN" "$MMDAPP/source/rig-no-such-entry" ) $( rigAsk "$MDLT_ORIGIN" "$rigTmp/outside" )" "0 1"

echo "-- 2. with the producer absent, the source tree still answers as one --"
rigAssert "a path in the source tree, its roots list not made" "$( rigAsk "$rigTmp/origin" "$MMDAPP/source/rig-no-such-entry" )" "0"

echo "-- 3. with the part files absent, nothing runs --"
mkdir -p "$rigTmp/bin" "$rigTmp/red/myx/myx.distro-agents/sh-lib/common" "$rigTmp/text/myx/myx.distro-agents/sh-lib/common" \
	&& printf '#!/bin/sh\n: > "%s"\n' "$rigTmp/ran" > "$rigTmp/bin/git" && chmod +x "$rigTmp/bin/git" \
	&& sed 's/GitCloneLands\.decl\.include" || return 1/GitCloneLands.decl.include"/' "$rigPkg/sh-lib/common/AgentsTools.GitWrite.decl.include" > "$rigTmp/red/myx/myx.distro-agents/sh-lib/common/AgentsTools.GitWrite.decl.include" \
	&& cp "$rigPkg/sh-lib/common/AgentsTools.GitWriteStop.decl.include" "$rigTmp/text/myx/myx.distro-agents/sh-lib/common/" \
	|| rigRefuse "could not make the stub git and the partial origins"
rigGuard(){ ## origin, git words -- prints whether the guard ran the stub git
	local askOrigin="$1" ; shift
	rm -f "$rigTmp/ran"
	env -i HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$MMDAPP" MDLT_ORIGIN="$askOrigin" MDAT_GIT_GUARD_TARGET="$rigTmp/bin/git" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.GitWrite.decl.include" || exit 9 ; AgentsToolsGitGuard "$@"' rig "$@" > /dev/null 2>&1
	if [ -f "$rigTmp/ran" ] ; then echo ran ; else echo refused ; fi
}
rigAssert "control: a read runs with the parts absent" "$( rigGuard "$rigTmp/origin" status )" "ran"
rigAssert "a write over the source tree" "$( rigGuard "$rigTmp/origin" -C "$MMDAPP/source" reset --hard )" "refused"
rigAssert "a write over the source tree, the tree-judging part absent" "$( rigGuard "$rigTmp/red" -C "$MMDAPP/source" reset --hard )" "refused"
rigAssert "a push into the source tree" "$( rigGuard "$rigTmp/origin" push "$MMDAPP/source" )" "refused"
rigAssert "a clone into the source tree" "$( rigGuard "$rigTmp/origin" clone https://rig.invalid/r "$MMDAPP/source/rig-no-such-entry" )" "refused"
rigAssert "red: the guard copy with no return on its load runs that clone" "$( rigGuard "$rigTmp/red" clone https://rig.invalid/r "$MMDAPP/source/rig-no-such-entry" )" "ran"
rigAssert "a served text, the judgement and the refusal both absent" "$( ( MDLT_ORIGIN="$rigTmp/text" ; . "$rigTmp/text/myx/myx.distro-agents/sh-lib/common/AgentsTools.GitWriteStop.decl.include" ; AgentsToolsGitWriteStop "" "" "git -C $MMDAPP/source reset --hard" "$MMDAPP" ) > /dev/null 2>&1 ; echo $? )" "0"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ GIT SOURCE ROOTS CLOSED CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'GIT_SOURCE_ROOTS_CLOSED: OK (%d assertions, offline)\n' "$rigPass"
