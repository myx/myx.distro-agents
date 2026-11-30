#!/usr/bin/env bash
## Behavioural check on what the test runner removes after a check (sh-test/runner/AgentsRunExecute.sh, A PASSED CHECK LEAVES NO RIG
## BEHIND; sh-test/check-fixtures/rig-temp.include.sh, rigTempDir). Run, not read: the runner under test, from a copy of the package,
## runs tiny checks of this rig alone on a machine of the rig's own (its HOME), so nothing waits in the real line. Held:
##   1. a passed check's own rig, made through rigTempDir, is removed after it.
##   2. a tree named after that check and made after it began, which it did not list, is kept, though no process names it: that is
##      the rig of a copy of the same check in another lane of the workspace, between two of its calls.
##   3. control: a failed check keeps its own rig for reading.
##   4. the run sweeps a rig older than a day that nothing holds, and keeps a young one.
## Red recipe: a runner that removes the trees named after a check and made after its begin mark fails row 2.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigRunner="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-test/AgentsRunTests.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigRunner" ] || rigRefuse "the runner is not at the origin this workspace resolves: $rigRunner"
[ -f "${MYXROOT:-/usr/local/share/myx.common}/bin/lib/parallel.Common" ] || rigRefuse "myx.common lib/parallel, which the runner runs its checks with, is not at ${MYXROOT:-/usr/local/share/myx.common}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRunOwnRigsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigHome="$rigTmp/home" rigWs="$rigTmp/ws"
rigRigs="$rigWs/.local/agents/scratch/sh-test"
mkdir -p "$rigHome/.agents/magic-team/suite-lanes" "$rigHome/.agents/magic-team/suite-workers" "$rigWs/.local/temp" || exit 1
## This rig's machine: one lane and one worker, set by hand, so nothing of it waits on the pace of a real machine.
printf '1\n' > "$rigHome/.agents/magic-team/suite-lanes/count"
printf '1\n' > "$rigHome/.agents/magic-team/suite-workers/budget"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}

## The copy: the runner under test with its parts and fixtures, the package's code they source, and two tiny checks. Each makes its
## rig through rigTempDir and leaves it, and makes beside it, by hand, the tree a copy of itself in another lane would hold.
rigRoot="$rigWs/.local/temp/rig-scratch-own/source"
rigPackage="$rigRoot/myx/myx.distro-agents"
mkdir -p "$rigPackage/sh-test" || exit 1
for rigPart in sh-lib sh-scripts sh-test/runner sh-test/check-fixtures sh-test/AgentsRunTests.sh ; do
	rigCopyTree "$MDLT_ORIGIN/myx/myx.distro-agents/$rigPart" "$rigPackage/$rigPart" || rigRefuse "the package could not be copied: $rigPart"
done
cat > "$rigPackage/sh-test/RigOwn.test.sh" <<'RIGOWN'
#!/usr/bin/env bash
rigOwnName="${0##*/}" ; rigOwnName="${rigOwnName%.test.sh}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 9
rigOwnRig="$( rigTempDir "$rigOwnName" )" || exit 9
mkdir -p "$MMDAPP/.local/agents/scratch/sh-test/$rigOwnName.otherlane" || exit 9
printf '%s\n' "$rigOwnRig" > "$RIG_SHARED/$rigOwnName.rig"
[ "$rigOwnName" != RigOwnFail ] || { echo "RIG_OWN: FAILED on purpose" ; exit 1 ; }
echo "RIG_OWN: OK"
RIGOWN
cp "$rigPackage/sh-test/RigOwn.test.sh" "$rigPackage/sh-test/RigOwnPass.test.sh" && mv "$rigPackage/sh-test/RigOwn.test.sh" "$rigPackage/sh-test/RigOwnFail.test.sh" || exit 1

## Two rigs a killed check left: one dated a month back, one of today.
mkdir -p "$rigRigs/RigOldCheck.aaaaaaaa/deep" "$rigRigs/RigYoungCheck.bbbbbbbb" || exit 1
TZ=UTC touch -t 202610010000 "$rigRigs/RigOldCheck.aaaaaaaa" || exit 1
( cd "$rigWs" && exec env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$rigRoot" MYXROOT="${MYXROOT:-}" RIG_SHARED="$rigTmp" \
	MDAT_SPAWN_SESSION_ID="rig-session-own" bash "$rigPackage/sh-test/AgentsRunTests.sh" -w 1 --wait -t 120 RigOwn ) > "$rigTmp/run.out" 2>&1 < /dev/null
rigRc=$?
rigPassRig="$( cat "$rigTmp/RigOwnPass.rig" 2> /dev/null )"
rigFailRig="$( cat "$rigTmp/RigOwnFail.rig" 2> /dev/null )"
[ -n "$rigPassRig" ] && [ -n "$rigFailRig" ] || rigRefuse "the tiny checks did not run, so no row would be measured: rc=$rigRc [$( tail -3 "$rigTmp/run.out" | tr '\n' ' ' )]"
rigAssert "control: the runner ran both tiny checks, one passed and one failed" "$rigRc $( LC_ALL=C grep -c '^PASS  RigOwnPass' "$rigTmp/run.out" ) $( LC_ALL=C grep -c '^FAIL  RigOwnFail' "$rigTmp/run.out" )" "1 1 1"

echo "-- 1. a passed check's own rig is removed --"
rigAssert "the rig the passed check made through rigTempDir is gone" "$( [ -e "$rigPassRig" ] && printf there || printf gone )" gone

echo "-- 2. a tree of the same name that the check did not list is kept --"
rigAssert "the tree of another lane's copy of the passed check is still there" "$( [ -d "$rigRigs/RigOwnPass.otherlane" ] && printf there || printf gone )" there

echo "-- 3. control: a failed check keeps its rig --"
rigAssert "the failed check's rig and its neighbour are both still there" "$( [ -d "$rigFailRig" ] && printf there || printf gone ) $( [ -d "$rigRigs/RigOwnFail.otherlane" ] && printf there || printf gone )" "there there"

echo "-- 4. the run sweeps a rig nobody holds --"
rigAssert "the rig older than a day is gone after the run, and the young one stays" "$( [ -e "$rigRigs/RigOldCheck.aaaaaaaa" ] && printf there || printf gone ) $( [ -d "$rigRigs/RigYoungCheck.bbbbbbbb" ] && printf there || printf gone )" "gone there"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ RUN OWN RIGS CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2
	echo "  warn: the runner removes a tree it cannot show is the check's own, or keeps the rig a passed check listed" >&2
	echo "  fix:  the cleanup after a passed check in sh-test/runner/AgentsRunExecute.sh, and rigTempDir -- never the assertion" >&2
	exit 1
fi
printf 'RUN_OWN_RIGS: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
