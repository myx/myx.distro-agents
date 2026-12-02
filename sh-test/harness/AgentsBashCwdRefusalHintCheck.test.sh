#!/usr/bin/env bash
## Behavioural check on the Bash tool's cwd gate (S18.1): a cwd outside the allowed access-root set
## is refused through the one shared refusal path (AgentsHarnessRefusal), carrying a REFUSAL-ID and
## the way to ask for it, the same as every other tool's path refusal -- not a bare message of its
## own. Held, for both the detached and the foreground call shape:
##   1. a detached call (background: true) with a cwd outside the roots carries a REFUSAL-ID.
##   2. a foreground call with a cwd outside the roots carries a REFUSAL-ID.
##   3. a background call is refused by its cwd before any handle is given, with a cwd named or none, even where the refusal takes longer than the second
##      a background call waits for: the answer is the refusal itself. A cwd inside the roots, beside it, is given its handle.
## Offline: a shell of this box, no endpoint, no credential and no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigOrigin="${MDLT_ORIGIN:-$MMDAPP/.local}"
rigMember="rig-a"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "the harness is not at the origin this workspace resolves: $rigHarness"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBashCwdRefusalHintCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/skills/$rigMember" "$rigTmp/home" "$rigTmp/inside" "$rigTmp/outside" || exit 1
printf -- '---\nmaintainers: rig\n---\nRIG-A-BASIC own words\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf -- '---\nname: %s\n---\nmember skill\n' "$rigMember" > "$rigTmp/skills/$rigMember/SKILL.md"
rigPath="/usr/bin:/bin:/usr/sbin:/sbin"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCall(){ ## argument object, call name
	( cd "$rigTmp/ws" && printf '%s' "$1" | env -i HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="rig-session" \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 30 -- bash "$rigHarness" --intern-tool Bash --access-read-root "$rigTmp/inside" --access-write-root "$rigTmp/inside" ) \
		> "$rigTmp/$2.out" 2> "$rigTmp/$2.err" || :
}
rigHasId(){ ## call name
	LC_ALL=C grep -c -E '^REFUSAL-ID: (refusal-|none --)' "$rigTmp/$1.out" "$rigTmp/$1.err" 2> /dev/null | LC_ALL=C awk -F: '{ s += $2 ; } END { print s + 0 ; }'
}

echo "-- 1. a detached call with a cwd outside the roots carries a REFUSAL-ID --"
rigCall "{\"command\":\"echo hi\",\"cwd\":\"$rigTmp/outside\",\"background\":true}" detached
rigAssert "refused, carrying a REFUSAL-ID" "$( rigHasId detached )" 1

echo "-- 2. a foreground call with a cwd outside the roots carries a REFUSAL-ID --"
rigCall "{\"command\":\"echo hi\",\"cwd\":\"$rigTmp/outside\"}" foreground
rigAssert "refused, carrying a REFUSAL-ID" "$( rigHasId foreground )" 1

echo "-- 3. the refusal names the folder in full, the roots the run holds, and how to pass one --"
rigAssert "the foreground refusal names the cwd as a full path, then says nothing was started" "$( LC_ALL=C grep -c -F -- "ERROR: cwd not in the allowed access-root set: $rigTmp/outside. Nothing was started." "$rigTmp/foreground.out" )" 1
rigAssert "it lists the root the run holds" "$( LC_ALL=C grep -c -F -- "The folders this run holds as roots: " "$rigTmp/foreground.out" ):$( LC_ALL=C grep -c -F -- "$rigTmp/inside" "$rigTmp/foreground.out" )" "1:1"
rigAssert "it says how to pass a working folder" "$( LC_ALL=C grep -c -F -- 'Pass one of them, or a folder under it, as the cwd argument, written as an absolute path.' "$rigTmp/foreground.out" )" 1

echo "-- 4. a call with no cwd of its own runs in the run's default folder, or is refused naming that folder in full --"
## A spawned run has a sandbox with an output folder: that is its default. The rig has one, the way a spawn hands it over.
mkdir -p "$rigTmp/sandbox/input" "$rigTmp/sandbox/output" || exit 1
rigSandbox="$( cd "$rigTmp/sandbox" && pwd -P )"
rigCallSpawned(){ ## argument object, call name -- as rigCall, in a run that has a sandbox
	( cd "$rigTmp/ws" && printf '%s' "$1" | env -i HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="rig-session" MDAT_SPAWN_SANDBOX_ROOT="$rigSandbox" MDAT_SPAWN_SANDBOX_ROOT_REAL="$rigSandbox" \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 30 -- bash "$rigHarness" --intern-tool Bash --access-read-root "$rigTmp/inside" --access-write-root "$rigTmp/inside" ) \
		> "$rigTmp/$2.out" 2> "$rigTmp/$2.err" || :
}
rigCallSpawned '{"command":"pwd -P"}' nocwd-spawned
rigAssert "spawned run, no cwd: the command runs in the run's output folder" "$( LC_ALL=C grep -c -x -F -- "$rigSandbox/output" "$rigTmp/nocwd-spawned.out" ):$( LC_ALL=C grep -c 'cwd not in' "$rigTmp/nocwd-spawned.out" || : )" "1:0"
rigCallSpawned "{\"command\":\"pwd -P\",\"cwd\":\"$rigTmp/outside\"}" outside-spawned
rigAssert "spawned run, a folder outside its roots: still refused, the full path and the roots named" "$( LC_ALL=C grep -c -F -- "access-root set: $rigTmp/outside. Nothing was started. The folders this run holds as roots: " "$rigTmp/outside-spawned.out" ):$( LC_ALL=C grep -c -F -- "$rigSandbox/output" "$rigTmp/outside-spawned.out" )" "1:1"
rigCall '{"command":"pwd -P"}' nocwd-plain
rigAssert "no sandbox, no cwd: the folder the harness stands in is checked, and is refused by its full path, never as ." "$( LC_ALL=C grep -c -F -- "access-root set: $rigTmp/ws. Nothing was started." "$rigTmp/nocwd-plain.out" ):$( LC_ALL=C grep -c -F -- 'set: . Nothing' "$rigTmp/nocwd-plain.out" || : )" "1:0"

echo "-- 5. a background call is refused by its cwd before any handle is given, with a cwd named or none, and a refusal that takes longer than a second --"
## A background call returns its handle at the first second, so a refusal that is slow shows whether the gate ran before the call became a task. Slow
## stand-ins of the commands the refusal runs, first on PATH, make it slow; each waits, then runs the real command.
mkdir -p "$rigTmp/slow" || exit 1
for rigSlow in date mktemp awk sed cat grep cksum tr cut head basename dirname stat ; do
	printf '#!/bin/bash\nsleep 0.5\nPATH=/usr/bin:/bin:/usr/sbin:/sbin exec %s "$@"\n' "$rigSlow" > "$rigTmp/slow/$rigSlow" || exit 1
	chmod +x "$rigTmp/slow/$rigSlow"
done
rigCallSlow(){ ## argument object, call name -- as rigCall, with the slow commands first on PATH, and the task layer's own settings
	( cd "$rigTmp/ws" && printf '%s' "$1" | env -i HOME="$rigTmp/home" PATH="$rigTmp/slow:$rigPath" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="rig-session" MDAT_WAIT_REMIND=off MDAT_WAIT_POLL_SECONDS=1 MDAT_TOOL_TASK_CEILING=60 \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 90 -- bash "$rigHarness" --intern-tool Bash --access-read-root "$rigTmp/inside" --access-write-root "$rigTmp/inside" ) \
		> "$rigTmp/$2.out" 2> "$rigTmp/$2.err" || :
}
rigCallSlow '{"command":"sleep 3","background":true}' slow-nocwd
rigAssert "no cwd, slow refusal: the answer is the refusal itself, and no handle was given" "$( LC_ALL=C head -1 "$rigTmp/slow-nocwd.out" | LC_ALL=C grep -c -F 'ERROR: cwd not in the allowed access-root set' ):$( LC_ALL=C grep -c '^TASK-ID=' "$rigTmp/slow-nocwd.out" || : )" "1:0"
rigCallSlow "{\"command\":\"sleep 3\",\"cwd\":\"$rigTmp/outside\",\"background\":true}" slow-outside
rigAssert "a cwd outside the roots, slow refusal: the same, and no handle" "$( LC_ALL=C head -1 "$rigTmp/slow-outside.out" | LC_ALL=C grep -c -F 'ERROR: cwd not in the allowed access-root set' ):$( LC_ALL=C grep -c '^TASK-ID=' "$rigTmp/slow-outside.out" || : )" "1:0"
rigCallSlow "{\"command\":\"sleep 3\",\"cwd\":\"$rigTmp/inside\",\"background\":true}" slow-inside
rigAssert "control: a cwd inside the roots goes on as a task and is given its handle" "$( LC_ALL=C head -1 "$rigTmp/slow-inside.out" | LC_ALL=C cut -c1-8 )" "TASK-ID="
## The task of the control is the check's own: it is ended here, so that nothing of it outlives the check.
pkill -TERM -f "$rigTmp" 2> /dev/null || :
sleep 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BASH CWD REFUSAL HINT CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: a Bash cwd outside the allowed roots is refused with a bare message, naming no owner and no way to ask" >&2
	echo "  fix:  repair sh-lib/harness/AgentsHarnessToolsBash.include -- never the assertion" >&2
	exit 1
fi
printf 'BASH_CWD_REFUSAL_HINT: OK (%d assertions, offline)\n' "$rigPassCount"
