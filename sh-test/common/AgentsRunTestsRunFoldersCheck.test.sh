#!/usr/bin/env bash
## Behavioural check on the run folders the test runner (sh-test/AgentsRunTests.sh) keeps, run rather than read, on a fixture machine built here: a HOME,
## a workspace, and a copy of the runner with one tiny test. Held: a run's end keeps the newest 40 run folders of the root it ran in and removes
## the older ones; the run's own folder stays; an older folder whose runner.pid names a live process stays whatever its age, and one whose pid is
## dead, is no number or is not there is removed; each root is kept apart (the workspace's .local/temp/mdat-tests and a session sandbox's
## output/mdat-tests), so a run in one root touches no folder of the other.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigRunner="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-test/AgentsRunTests.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigRunner" ] || rigRefuse "the runner is not at the origin this workspace resolves: $rigRunner"
rigCommon="${MYXROOT:-/usr/local/share/myx.common}"
[ -f "$rigCommon/bin/lib/parallel.Common" ] || rigRefuse "myx.common lib/parallel, which the runner runs its tests with, is not at $rigCommon"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRunTestsRunFoldersCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigHome="$rigTmp/home" rigWs="$rigTmp/ws" rigMembers="$rigTmp/ws/.local/agents/members" rigSandbox="$rigTmp/sandbox"
rigPkg="$rigWs/source/myx/myx.distro-agents"
mkdir -p "$rigHome" "$rigWs/.local/temp" "$rigMembers/rig-member" "$rigPkg/sh-test/check-fixtures" "$rigPkg/sh-test/runner" "$rigSandbox/output"
printf 'rig member\n' > "$rigMembers/rig-member/rig-member.basic.md"
cp "$rigRunner" "$rigPkg/sh-test/AgentsRunTests.sh"
cp "$( dirname "$rigRunner" )/check-fixtures"/runner-*.py "$rigPkg/sh-test/check-fixtures"/
cp "$( dirname "$rigRunner" )/runner"/*.sh "$rigPkg/sh-test/runner"/
printf '#!/usr/bin/env bash\necho "RIG_TINY: OK"\n' > "$rigPkg/sh-test/RigOne.test.sh"
printf 'Name: rig\n' > "$rigPkg/project.inf"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigRunOne(){ ## VAR=value... -- one run of RigOne in the rig, its output in run.out, its rc in rigRc
	( cd "$rigWs" && exec env -i HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$rigWs/source" MYXROOT="$rigCommon" MDAT_SKILLSET_ROOT="$rigMembers" "$@" \
		bash "$rigPkg/sh-test/AgentsRunTests.sh" RigOne ) > "$rigTmp/run.out" 2>&1
	rigRc=$?
}
rigFolders(){ ## root, first, last -- the stamps of the run folders of that root from the first to the last number, as one line
	local foldersN="$2" foldersRoot="$1"
	while [ "$foldersN" -le "$3" ] ; do
		[ ! -d "$foldersRoot/$( printf '20260101T0000%02dZ' "$foldersN" )" ] || printf '%s ' "$foldersN"
		foldersN=$(( foldersN + 1 ))
	done
}
rigFake(){ ## root, count -- that many old run folders, one a second from 20260101T000000Z, each with a receipt
	local fakeN=0
	mkdir -p "$1"
	while [ "$fakeN" -lt "$2" ] ; do
		mkdir "$1/$( printf '20260101T0000%02dZ' "$fakeN" )" && printf 'rc=0\n' > "$1/$( printf '20260101T0000%02dZ' "$fakeN" )/RigOne.receipt"
		fakeN=$(( fakeN + 1 ))
	done
}
rigCount(){ ## root -- how many run folders it holds
	find "$1" -maxdepth 1 -type d -name '2*' 2> /dev/null | LC_ALL=C grep -c . || :
}

rigRoot="$rigWs/.local/temp/mdat-tests"
echo "-- 1. the newest 40 of a root stay --"
rigFake "$rigRoot" 45
## 00 names this very check's shell, which lives; 01 names a process that has ended; 02 names no number; 03 to 05 name nothing
printf '%s\n' "$$" > "$rigRoot/20260101T000000Z/runner.pid"
( : ) & rigDead=$! ; wait "$rigDead" 2> /dev/null
printf '%s\n' "$rigDead" > "$rigRoot/20260101T000001Z/runner.pid"
printf 'not-a-pid\n' > "$rigRoot/20260101T000002Z/runner.pid"
rigAssert "control: the fixture holds 45 old run folders before the run" "$( rigCount "$rigRoot" )" "45"
rigRunOne
rigAssert "the run itself passes" "$rigRc $( LC_ALL=C grep -c '^PASS  RigOne' "$rigTmp/run.out" || : )" "0 1"
rigAssert "the oldest five that no live process holds are removed, and none of the newest 39" "$( rigFolders "$rigRoot" 1 5 )| $( rigFolders "$rigRoot" 6 44 | wc -w | tr -d ' ' )" "| 39"
rigAssert "the oldest, whose runner.pid names a live process, stays whatever its age" "$( rigFolders "$rigRoot" 0 0 )" "0 "
rigAssert "the run's own folder stays, and the root holds the newest 40 and the held one" "$( find "$rigRoot" -maxdepth 1 -type d -name '2*' ! -name '20260101T*' | LC_ALL=C grep -c . || : ) $( rigCount "$rigRoot" )" "1 41"

echo "-- 2. each root is kept apart --"
rigFake "$rigSandbox/output/mdat-tests" 42
rigRunOne MDAT_SPAWN_SANDBOX_ROOT="$rigSandbox"
rigAssert "a run in a session's sandbox keeps that root's newest 40, and the workspace's root is not touched" "$rigRc $( rigCount "$rigSandbox/output/mdat-tests" ) $( rigCount "$rigRoot" )" "0 40 41"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ RUN FOLDERS CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'RUN_FOLDERS: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
