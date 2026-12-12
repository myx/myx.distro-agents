#!/usr/bin/env bash
## Behavioural check on the spawn cap's number, its setting and the emergency override (S23.1, task-20261120T0120Z item 5):
## the cap is the live runs of this host, and a start on an item marked emergency is never held. Held:
##   1. THE NUMBER: with neither SPAWN_LIMIT nor MDAT_SPAWN_LIMIT set, the cap is 12. Below it nothing is held.
##   2. THE POPULATION: the rows counted are this host's, both whose own record still reads spawn-started and whose
##      named launch process still lives. Another host's row and this host's ended row count nothing. At the cap the
##      answer opens `<running> <limit>`, and names the runs it counted after them.
##   3. THE SETTING: SPAWN_LIMIT of the team scope is the cap, MDAT_SPAWN_LIMIT over it, and 0 is no cap.
##   4. THE EMERGENCY ITEM: a start on an item marked emergency is never held, at the cap and above it; the same
##      item without its mark is held, so the arm cannot pass by holding nothing. Both call sites give the item with
##      the call: the scheduler's own (the pending item it starts) and the spawner's (MDAT_SPAWN_START_ITEM).
##   5. THE PROCESS TABLE IS NEVER READ: a ps first on PATH records any listing it is asked for, and the cap asks none.
##      Control: that same ps answers, and is seen to record the call, when the check asks it.
##   6. NO REGISTRY IS NO POPULATION: a workspace with no registry holds nothing.
## Offline: every tree is this rig's own, the registry is the owner's own rebuild, and nothing is requested.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/spawn/AgentsTools.SpawnSessionParent.decl.include" ] || rigRefuse "the file the cap is in is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's store owner is missing from the package"
. "$rigPackage/sh-test/check-fixtures/spawn-limit.rig.include.sh" || rigRefuse "the rig's spawn-limit fixture is missing from the package"
rigTmp="$( rigTempDir AgentsSpawnLimitRegistryCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigTmp/bin" "$rigHome" || exit 1
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
rigBoardStates "$rigData" pending || rigRefuse "the board's pending folder could not be made"

## The rig's own process list, which the control thread reads as the machine's: the sessions the checks mark running
## carry a stand-in process of this rig on it. Section 5 swaps in the counting ps that answers no listing at all.
rigSpawnLimitPsRig "$rigTmp/bin" || rigRefuse "the rig's own process list could not be made"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v ps )" = "$rigTmp/bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH"
## One stand-in process of this rig, made to carry every session the checks mark running: the tooling reads it as that
## session's live run, so the control thread's own one-call read writes `running`, as it does on a working machine.
sleep 900 > /dev/null 2>&1 < /dev/null &
rigSpawnLimitStandIn=$!
trap 'kill -9 "$rigSpawnLimitStandIn" 2> /dev/null ; chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The cap's own answer for a rig workspace, `<rc>:<what it printed>`, cut to the two numbers it opens with: the runs it
## counted follow them, and the check that reads those is AgentsSpawnLimitLiveRunsCheck.
rigCap(){ ## the board item the start is on (may be empty)
	local capOut capRc capCount capRest capLimit
	capOut="$( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/skills" ${rigLimit:+MDAT_SPAWN_LIMIT="$rigLimit"} ${rigScopeLimit:+RIG_SCOPE_LIMIT="$rigScopeLimit"} \
		bash -c '
			case "$MMDAPP" in "$0"/*) ;; *) exit 99 ;; esac
			set +e
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSessionParent.decl.include" > /dev/null 2>&1
			## The team scope setting is read through the configuration, as every setting is: the rig answers it here.
			AgentsToolsConfigOption(){
				case "${RIG_SCOPE_LIMIT:-}" in "") return 1 ;; esac
				printf "%s\n" "$RIG_SCOPE_LIMIT"
			}
			AgentsToolsSpawnLimitReached "$@"
		' "$rigTmp" "$@" 2> /dev/null )"
	capRc=$?
	capOut="${capOut%%$'\n'*}"
	[ -n "$capOut" ] || { printf '%s:' "$capRc" ; return 0 ; }
	capCount="${capOut%% *}"
	capRest="${capOut#* }"
	capLimit="${capRest%% *}"
	printf '%s:%s %s' "$capRc" "$capCount" "$capLimit"
}
rigLimit="" rigScopeLimit=""

echo "-- 1. the number: 12 where no setting names one, and a store below it holds nothing --"
rigSpawnLimitRecord run-a "$rigHost" spawn-started running
rigSpawnLimitRecord run-b "$rigHost" spawn-started running
rigSpawnLimitRecord run-c "$rigHost" spawn-started running
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "three runs of twelve: nothing is held" "$( rigCap )" "1:"

echo "-- 2. the population: this host's rows reading running --"
rigSpawnLimitRecord run-elsewhere rig-other-host spawn-started running
rigSpawnLimitRecord run-finished "$rigHost" spawn-succeeded finished
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "another host's running row and this host's finished row count nothing: still below the cap" "$( rigCap )" "1:"
rigAt=4
while [ "$rigAt" -le 12 ] ; do
	rigSpawnLimitRecord "run-$rigAt" "$rigHost" spawn-started running
	rigAt=$(( rigAt + 1 ))
done
rigSpawnLimitRegistry || rigRefuse "the registry could not be rebuilt from the rig's records"
rigAssert "twelve runs of twelve: held, and the answer names both numbers" "$( rigCap )" "0:12 12"

echo "-- 3. the setting: the team scope's SPAWN_LIMIT, MDAT_SPAWN_LIMIT over it, and 0 no cap --"
rigScopeLimit=13
rigAssert "the team scope's setting of 13 is not reached at twelve" "$( rigCap )" "1:"
rigLimit=11
rigAssert "the caller's own 11 is reached at twelve, over the setting of 13" "$( rigCap )" "0:12 11"
rigLimit=0
rigAssert "a limit of 0 is no cap" "$( rigCap )" "1:"
rigLimit="" rigScopeLimit=""

echo "-- 4. an item marked emergency is never held --"
printf -- '---\ntype: task\nfrom: magic-coordinator\ndate: 2026-12-05 09:00 +0200\nowner: keeper-rig\nmark: emergency\n---\n\n# An emergency start\n' | rigOwnerBoardPut pending task-rig-emergency.md \
	|| rigRefuse "the emergency item could not be written"
printf -- '---\ntype: task\nfrom: magic-coordinator\ndate: 2026-12-05 09:00 +0200\nowner: keeper-rig\nmark: urgent\n---\n\n# An urgent start\n' | rigOwnerBoardPut pending task-rig-urgent.md \
	|| rigRefuse "the urgent item could not be written"
rigAssert "a start on an item marked emergency is not held, at the cap" "$( rigCap task-rig-emergency )" "1:"
rigAssert "control: the same start on an item marked urgent is held, so the arm cannot pass by holding nothing" "$( rigCap task-rig-urgent )" "0:12 12"
rigLimit=40
rigAssert "nor is it held above the cap" "$( rigCap task-rig-emergency )" "1:"
rigLimit=""
rigAssert "and the start taken with no item named is held, as the queue's own path asks it" "$( rigCap )" "0:12 12"

echo "-- 5. the process table is never read --"
## The arms above seed their records through the control thread, which reads the process list by design. This section
## measures the cap alone: a ps that records every listing it is asked for stands while the cap runs. The control comes
## first: the same ps, asked, is seen to record it, so the zero after it is this ps's own answer and not a ps that never
## looked.
rigSpawnLimitPsCount "$rigTmp/bin" || rigRefuse "the rig's own process list could not be made"
: > "$rigTmp/ps.calls"
ps -A -ww -o args= > /dev/null 2> /dev/null || :
rigAssert "control: the same ps records the listing when the check asks it" "$( LC_ALL=C grep -c . "$rigTmp/ps.calls" )" "1"
: > "$rigTmp/ps.calls"
rigAssert "at the cap the answer is unchanged" "$( rigCap )" "0:12 12"
rigAssert "and the cap asked the process table nothing at all: each row's own launch is asked directly" "$( LC_ALL=C grep -c . "$rigTmp/ps.calls" )" "0"

echo "-- 6. a store that holds no record counts nothing --"
mv "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/spawned.kept" || rigRefuse "the rig's store could not be set aside"
rm -f "$rigWs/.local/agents/spawned-sessions.registry"
rigAssert "a workspace with no spawned store holds nothing, whatever its registry said" "$( rigCap )" "1:"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN LIMIT REGISTRY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_LIMIT_REGISTRY: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
