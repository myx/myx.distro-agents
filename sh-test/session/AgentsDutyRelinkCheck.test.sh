#!/usr/bin/env bash
## Behavioural check on S15.6's in-process session relink: a duty that leaves one session moves into its batch's next one
## inside ONE process, on that session's own kept context, and again on the next quiet wait.
## The switch is driven through the arm of `AgentsHarnessCheckpointIdleWait`, never by calling it by hand: the arm is where a quiet
## wait decides to park and to move, and a check that calls the switch directly proves the function and not the duty.
## What is asserted, on the arm's own repeated quiet waits:
##   1. the first quiet wait moves the duty from the session it holds into the batch's ready one, whose records alone arrive;
##   2. the second quiet wait moves it again, so a switch never closes the arm for the rest of the process;
##   3. the third moves it back, and the array is always the target's own count: nothing grows;
##   4. the gate and the sandbox follow the session: the new session's folders and its child's are allowed, the ones left
##      are refused;
##   5. the control: a session that keeps no context is refused, and the run stays where it was;
##   6. the helper that builds a session's roots loads the file its own call needs, so it holds under any caller.
## The ready pick's own readiness rule is out of scope: the batch is seeded ready, so no clock and no message is read, and
## what this check proves is the switch it leads to.
## THE ROUND TRIP IS DRIVEN IN ONE PROCESS, which is the whole point of the item. Kept contexts are made by the harness's
## own writer (AgentsHarnessContextBegin), never by hand. Offline: a temp workspace, no provider and no network.
## Before the relink lands, both its files are absent and every field reads `absent`.
set -u
: "${MMDAPP:?MMDAPP is not set}"
: "${MDLT_ORIGIN:?MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
[ -d "$rigPackage/sh-test/session" ] || { echo "⛔ ERROR: no myx.distro-agents at the origin this workspace resolves: $rigPackage" >&2 ; exit 1 ; }
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## Each subject is found by the function it defines, over the subsystem folders, never by one fixed folder.
rigRelink="$( grep -l -F 'AgentsHarnessSessionSwitch(){' "$rigPackage"/sh-lib/*/"AgentsHarnessRelink.decl.include" 2> /dev/null | sed -n 1p )"
rigDutySwitch="$( grep -l -F 'AgentsToolsDutySwitch(){' "$rigPackage"/sh-lib/*/"AgentsTools.DutySwitch.decl.include" 2> /dev/null | sed -n 1p )"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyRelinkCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
## The two long names differ in their first eight characters: the supervisor's scan prints a session's first eight, so the
## assertion over its line names which session the pointer holds.
rigMember=magic-rig rigHeld=rig-held-aaaa rigMoved=rig-moved-bbbb rigBlank=rig-blank-cccc
mkdir -p "$rigWs/.local/agents/spawned/$rigHeld/input" "$rigWs/.local/agents/spawned/$rigHeld/output" \
	"$rigWs/.local/agents/spawned/$rigMoved/input" "$rigWs/.local/agents/spawned/$rigMoved/output" \
	"$rigWs/.local/agents/spawned/$rigBlank" "$rigWs/.local/temp" "$rigWs/.local/agents/sessions" \
	|| rigRefuse "the rig's workspace could not be made"
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
	return 0
}
rigField(){ ## the drive's output, the field wanted
	printf '%s\n' "$1" | LC_ALL=C awk -F= -v wantField="$2" '$1 == wantField { print substr($0, length(wantField) + 2) ; exit ; }'
}

## THE SUBJECT ABSENT PRINTS `absent` IN EVERY FIELD, so each statement below reports the absence instead of passing on it.
rigDrive(){ ## nothing -- the whole round trip, printed as `<field>=<value>` lines
	if [ -z "$rigRelink" ] || [ -z "$rigDutySwitch" ] ; then
		printf 'W1_SESSION=absent\nW1_MARKS=absent\nW1_COUNT=absent\nW1_POINTER=absent\nW1_DUTY=absent\nW1_KEPT=absent\n'
		printf 'W1_SANDBOX=absent\nW1_GATE_NEW=absent\nW1_GATE_OLD=absent\nW1_RESULTS_NEW=absent\nW1_RESULTS_OLD=absent\nW1_CHILD_OLD=absent\nW1_CHILD_NEW=absent\n'
		printf 'W2_SESSION=absent\nW2_MARKS=absent\nW2_POINTER=absent\nW2_SANDBOX=absent\nW2_GATE_NEW=absent\nW2_GATE_OLD=absent\n'
		printf 'W3_SESSION=absent\nW3_MARKS=absent\nW3_COUNT=absent\nW3_POINTER=absent\n'
		printf 'BLANK_SESSION=absent\nBLANK_MARKS=absent\nBLANK_POINTER=absent\n'
		return 0
	fi
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_HELD="$rigHeld" RIG_MOVED="$rigMoved" RIG_BLANK="$rigBlank" RIG_MEMBER="$rigMember" \
	bash -c '
		set -u
		harnessHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
		## The harness state a run carries, as its own launcher sets it: the name, the member and the empty wire of a rig.
		HARNESS_SELF_NAME=rig-harness harnessAgent="$RIG_MEMBER" harnessPrompt="rig task" harnessSystemText="rig system"
		harnessWire="" harnessToolsJson="" harnessMcpToolsJson="" harnessExtraHeaders="" agentsWirePromptCacheKey=""
		harnessValue="" harnessOff="" harnessDim="" harnessWarn="" harnessBad=""
		harnessScratch="$MMDAPP/.local/temp/drive-$$"
		mkdir -p "$harnessScratch" || exit 1
		. "$harnessHere/harness/AgentsHarnessContext.decl.include" || exit 1
		. "$harnessHere/harness/AgentsHarnessCheckpoint.decl.include" || exit 1
		. "$harnessHere/harness/AgentsHarnessRelink.decl.include" || exit 1
		. "$harnessHere/harness/AgentsHarnessAccess.decl.include" || exit 1
		. "$harnessHere/supervise/AgentsTools.SuperviseDutyDown.decl.include" || exit 1
		. "$harnessHere/schedule/AgentsTools.DutyBatch.decl.include" || exit 1
		## The wait and the return are the harness’s own except for the wait itself, which no provider may be asked:
		## it answers a quiet timeout every time, so the arm is reached without a network call.
		AgentsHarnessToolWait(){ printf "WAIT-RESULT: TIMEOUT (60s)\nNEXT: keep waiting" ; }
		## The gate of the file this stand-in replaces: defined, so the guarded load leaves the stand-in as it is.
		AgentsHarnessWait(){ : ; }
		AgentsHarnessActivityWrite(){ : ; }
		AgentsHarnessCheckpointIdleOpenRewind(){ return 1 ; }
		AgentsHarnessCheckpointCodeRestart(){ : ; }
		AgentsHarnessCheckpointRewindTo(){ return 1 ; }
		AgentsHarnessCheckpointIdleDropNext(){ printf "nothing" ; }
		AgentsWireUserRecord(){ printf "{\"role\":\"user\",\"content\":\"%s\"}" "$1" ; }
		## Both sessions keep a context of their own, made by the harness writer, in this one process.
		for driveSession in "$RIG_HELD" "$RIG_MOVED" ; do
			MDAT_SPAWN_SESSION_ID="$driveSession" harnessSessionId="$driveSession"
			MDAT_SPAWN_SANDBOX_ROOT="$MMDAPP/.local/agents/spawned/$driveSession"
			harnessContextFile="$( AgentsHarnessContextFileOf "$MDAT_SPAWN_SANDBOX_ROOT" "$driveSession" )"
			case "$driveSession" in "$RIG_HELD") driveMark=RIG-HELD-MARK ;; *) driveMark=RIG-MOVED-MARK ;; esac
			harnessMessages=( "{\"role\":\"user\",\"content\":\"$driveMark\"}" )
			AgentsHarnessContextBegin 0
			[ -s "$harnessContextFile" ] || exit 1
			## A joined run’s record: its session is the one it joined, and its spawn id is its own. The arm parks a session
			## only where those two differ, so this is the shape a duty restart carries.
			printf -- "---\nsession-id: %s\nspawn-id: joined-%s\nparent-spawn-id: none\nhost: rig\nowner: %s\nroutine: %s.work-duty.routine.md\nstatus: spawn-started\n---\n\n# Spawn session: joined-%s\n" \
				"$driveSession" "$driveSession" "$RIG_MEMBER" "$RIG_MEMBER" "$driveSession" \
				> "$MMDAPP/.local/agents/spawned/$driveSession/joined-$driveSession.spawn.md" || exit 1
			## A record is read under the name of the run it holds, so the same frontmatter goes under that name too, in the session folder.
			cp "$MMDAPP/.local/agents/spawned/$driveSession/joined-$driveSession.spawn.md" "$MMDAPP/.local/agents/spawned/$driveSession/$driveSession.spawn.md" || exit 1
		done
		## A child each session started, as the start makes one: its folder, its record naming the parent session, and the
		## parent list the start keeps. A duty that moves must stop writing the child it left, and reach the child of the new one.
		for driveSession in "$RIG_HELD" "$RIG_MOVED" ; do
			mkdir -p "$MMDAPP/.local/agents/spawned/$driveSession-child/input" "$MMDAPP/.local/agents/spawned/$driveSession-child/output" "$MMDAPP/.local/agents/children" || exit 1
			printf -- "---\nsession-id: %s-child\nspawn-id: %s-child\nparent-spawn-id: %s\nhost: rig\nowner: %s\nroutine: magic-team.coworking.routine.md\nstatus: spawn-started\n---\n" \
				"$driveSession" "$driveSession" "$driveSession" "$RIG_MEMBER" \
				> "$MMDAPP/.local/agents/spawned/$driveSession-child/$driveSession-child.spawn.md" || exit 1
			printf '%s-child/%s-child.spawn.md\n' "$driveSession" "$driveSession" >> "$MMDAPP/.local/agents/children/$driveSession" || exit 1
		done
		## This run starts in the first session, on its own record, and the batch already holds the other one as ready:
		## a ready TTL of zero makes a parked session ready at once, so no clock is read and no message is written.
		export MDAT_DUTY_READY_TTL_SECONDS=0
		MDAT_SPAWN_SESSION_ID="$RIG_HELD" harnessSessionId="$RIG_HELD"
		MDAT_SPAWN_SANDBOX_ROOT="$MMDAPP/.local/agents/spawned/$RIG_HELD"
		harnessContextFile="$( AgentsHarnessContextFileOf "$MDAT_SPAWN_SANDBOX_ROOT" "$RIG_HELD" )"
		harnessMessages=( "{\"role\":\"user\",\"content\":\"RIG-HELD-MARK\"}" )
		AgentsHarnessContextBegin 0
		harnessGateIndexed=""
		## The root sets the harness builds at its start, as its launcher builds them: the one root the system text names, the
		## sandbox in and out, and the results and processes folders of the session the run started in.
		rigBase="$MMDAPP/source"
		harnessSandboxInReal="$MMDAPP/.local/agents/spawned/$RIG_HELD/input"
		harnessSandboxOutReal="$MMDAPP/.local/agents/spawned/$RIG_HELD/output"
		printf -v harnessSystemRoots "%s\n" "$rigBase"
		printf -v harnessSystemWriteRoots "%s\n" "$rigBase"
		printf -v harnessRoots "%s\n" "$rigBase" "$harnessSandboxInReal" "$harnessSandboxOutReal" "$MMDAPP/.local/agents/sessions/$RIG_HELD/results" "$MMDAPP/.local/agents/sessions/$RIG_HELD/processes"
		printf -v harnessWriteRoots "%s\n" "$rigBase" "$harnessSandboxOutReal"
		harnessRuntimeRoots="$harnessRoots" ; harnessRuntimeWriteRoots="$harnessWriteRoots"
		AgentsToolsDutyBatch "$RIG_MEMBER" "$RIG_MOVED" || exit 1
		## A member of the scan table names the duty session the schedule keeps: the row says that member is at work in the
		## session this run holds, so the scan prints a line exactly when the kept session is another one.
		driveRow="$( printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s" \
			"$RIG_HELD" "$RIG_HELD.spawn.md" "$( date +%s )" "$RIG_HELD" "$RIG_HELD" "$RIG_MEMBER" spawn-started "" "" "" "magic-rig.work-duty.routine.md" )"
		driveKept(){ ## -- the kept duty session, at the eight characters the supervisor scan prints
			AgentsToolsSuperviseDutyDown "$MMDAPP" "$( date +%s )" "$driveRow" 2> /dev/null \
				| LC_ALL=C awk "{ for ( driveAt = 1 ; driveAt <= NF ; driveAt++ ) if ( index( \$( driveAt ), \"kept=\" ) == 1 ) { print substr( \$( driveAt ), 6, 8 ) ; exit ; } ; }"
		}
		drivePointer(){ ## -- the kept duty session as the tooling stored it, its own line
			local driveLine=""
			IFS= read -r driveLine 2> /dev/null < "$MMDAPP/.local/agents/schedule/duty-session/$RIG_MEMBER" || :
			printf "%s" "${driveLine:-}"
		}
		driveAllowed(){ ## a path -- allowed by the gate the switch moved, `yes` or `no`
			if AgentsHarnessPathAllowed "$1" "$harnessRoots" > /dev/null 2>&1 ; then printf yes ; else printf no ; fi
		}
		driveWritable(){ ## a path -- allowed to be written by the gate the switch moved, `yes` or `no`
			if AgentsHarnessPathAllowed "$1" "$harnessWriteRoots" > /dev/null 2>&1 ; then printf yes ; else printf no ; fi
		}
		driveInRoots(){ ## a session -- whether its results folder is in the gate, `yes` or `no`
			case "$harnessRoots" in *"/$1/results"*) printf yes ;; *) printf no ;; esac
		}
		driveMarks(){ printf "%s\n" "${harnessMessages[@]:-}" | LC_ALL=C grep -o "RIG-[A-Z]*-MARK" | LC_ALL=C tr "\n" " " ; }
		driveSandbox(){ printf "%s" "${MDAT_SPAWN_SANDBOX_ROOT##*/}" ; }

		### The quiet waits follow, one after another, in this one process: each is a fresh arm of the idle wait.
		AgentsHarnessCheckpointIdleWait - > /dev/null 2>&1
		printf "W1_SESSION=%s\n" "$MDAT_SPAWN_SESSION_ID"
		printf "W1_MARKS=" ; driveMarks ; printf "\n"
		printf "W1_COUNT=%s\n" "${#harnessMessages[@]}"
		printf "W1_POINTER=%s\n" "$( drivePointer )"
		printf "W1_DUTY=%s\n" "$( driveKept )"
		printf "W1_KEPT=" ; LC_ALL=C awk -v contextMode=validate "${harnessContextAwk[@]}" "$harnessContextFile" 2> /dev/null || printf "none" ; printf "\n"
		printf "W1_SANDBOX=%s\n" "$( driveSandbox )"
		printf "W1_GATE_NEW=%s\n" "$( driveAllowed "$MMDAPP/.local/agents/spawned/$RIG_MOVED/output/note.md" )"
		printf "W1_GATE_OLD=%s\n" "$( driveAllowed "$MMDAPP/.local/agents/spawned/$RIG_HELD/output/note.md" )"
		printf "W1_RESULTS_NEW=%s\n" "$( driveInRoots "$RIG_MOVED" )"
		printf "W1_RESULTS_OLD=%s\n" "$( driveInRoots "$RIG_HELD" )"
		printf "W1_CHILD_OLD=%s\n" "$( driveWritable "$MMDAPP/.local/agents/spawned/$RIG_HELD-child/input/note.md" )"
		printf "W1_CHILD_NEW=%s\n" "$( driveWritable "$MMDAPP/.local/agents/spawned/$RIG_MOVED-child/input/note.md" )"

		## The second quiet wait, in the same process: the duty parks this session and moves again.
		AgentsHarnessCheckpointIdleWait - > /dev/null 2>&1
		printf "W2_SESSION=%s\n" "$MDAT_SPAWN_SESSION_ID"
		printf "W2_MARKS=" ; driveMarks ; printf "\n"
		printf "W2_POINTER=%s\n" "$( drivePointer )"
		printf "W2_SANDBOX=%s\n" "$( driveSandbox )"
		printf "W2_GATE_NEW=%s\n" "$( driveAllowed "$MMDAPP/.local/agents/spawned/$RIG_HELD/output/note.md" )"
		printf "W2_GATE_OLD=%s\n" "$( driveAllowed "$MMDAPP/.local/agents/spawned/$RIG_MOVED/output/note.md" )"

		## The third, in the same process: once more, so no single switch is what carried it.
		AgentsHarnessCheckpointIdleWait - > /dev/null 2>&1
		printf "W3_SESSION=%s\n" "$MDAT_SPAWN_SESSION_ID"
		printf "W3_MARKS=" ; driveMarks ; printf "\n"
		printf "W3_COUNT=%s\n" "${#harnessMessages[@]}"
		printf "W3_POINTER=%s\n" "$( drivePointer )"

		## The control: a session that keeps no context is refused, and this run stays where it is.
		AgentsHarnessSessionSwitch "$RIG_BLANK" > /dev/null 2>&1
		printf "BLANK_SESSION=%s\n" "$MDAT_SPAWN_SESSION_ID"
		printf "BLANK_MARKS=" ; driveMarks ; printf "\n"
		printf "BLANK_POINTER=%s\n" "$( drivePointer )"
		rm -rf -- "$harnessScratch"
	' rigdrive 2> /dev/null
}

rigOut="$( rigDrive )"

## THE HELPER AND THE FILE ITS CALL NEEDS: the helper calls `AgentsToolsSessionStorePathsSpawnedRunDir`, so it loads that file itself and never
## trusts a caller to have loaded it. Driven in a shell of its own, where nothing else has loaded it first.
rigGuardDrive(){ ## nothing -- the owner the helper loaded and the roots it built, as `<field>=<value>` lines
	if [ -z "$rigRelink" ] ; then
		printf 'G_HELPER=absent\nG_INPUT=absent\nG_OUTPUT=absent\n'
		return 0
	fi
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_HELD="$rigHeld" \
	bash -c '
		set -u
		guardHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
		. "$guardHere/harness/AgentsHarnessAccess.decl.include" || exit 1
		. "$guardHere/harness/AgentsHarnessRelink.decl.include" || exit 1
		AgentsHarnessRelink guardRead guardWrite "$RIG_HELD"
		printf "G_HELPER=" ; if type AgentsToolsSessionStorePathsSpawnedRunDir > /dev/null 2>&1 ; then printf "loaded" ; else printf "absent" ; fi ; printf "\n"
		printf "G_INPUT=%s\n" "$( printf "%s\n" "$guardRead" | LC_ALL=C grep -c -x -F -- "$MMDAPP/.local/agents/spawned/$RIG_HELD/input" )"
		printf "G_OUTPUT=%s\n" "$( printf "%s\n" "$guardWrite" | LC_ALL=C grep -c -x -F -- "$MMDAPP/.local/agents/spawned/$RIG_HELD/output" )"
	' rigguard 2> /dev/null
}

rigGuardOut="$( rigGuardDrive )"

echo "-- 1. the first quiet wait moves the duty, on the target's own context --"
rigAssert "a quiet wait moves the run into the batch's ready session" "$( rigField "$rigOut" W1_SESSION )" "$rigMoved"
rigAssert "and it sends that session's own record alone" "$( rigField "$rigOut" W1_MARKS )" "RIG-MOVED-MARK "
rigAssert "nothing grows: the target's own record, and the one instruction" "$( rigField "$rigOut" W1_COUNT )" "2"
rigAssert "the kept file it continues holds exactly what it sends" "$( rigField "$rigOut" W1_KEPT )" "1"

echo "-- 2. the tooling's kept duty session names the session the duty went to --"
rigAssert "the tooling stored the new session, not the one it left" "$( rigField "$rigOut" W1_POINTER )" "$rigMoved"
rigAssert "and the supervisor's own scan reads the duty as detached to it" "$( rigField "$rigOut" W1_DUTY )" "${rigMoved:0:8}"

echo "-- 3. the gate and the sandbox follow the session, so nothing of the one left stays reachable --"
rigAssert "the run's sandbox is the session it moved into" "$( rigField "$rigOut" W1_SANDBOX )" "$rigMoved"
rigAssert "a write in the new session's output is allowed" "$( rigField "$rigOut" W1_GATE_NEW )" "yes"
rigAssert "a write in the session it left is refused" "$( rigField "$rigOut" W1_GATE_OLD )" "no"
rigAssert "the new session's results folder is in the gate" "$( rigField "$rigOut" W1_RESULTS_NEW )" "yes"
rigAssert "and the one it left is not" "$( rigField "$rigOut" W1_RESULTS_OLD )" "no"
rigAssert "the new session's child input may be written" "$( rigField "$rigOut" W1_CHILD_NEW )" "yes"
rigAssert "and the child of the session it left may not" "$( rigField "$rigOut" W1_CHILD_OLD )" "no"

echo "-- 4. the next quiet wait moves it again: a switch never closes the arm --"
rigAssert "the second quiet wait switches too" "$( rigField "$rigOut" W2_SESSION )" "$rigHeld"
rigAssert "onto that session's own record alone" "$( rigField "$rigOut" W2_MARKS )" "RIG-HELD-MARK "
rigAssert "with the kept duty session naming it again" "$( rigField "$rigOut" W2_POINTER )" "$rigHeld"
rigAssert "and the sandbox and the gate back with it" "$( rigField "$rigOut" W2_SANDBOX )" "$rigHeld"
rigAssert "a write in this session is allowed" "$( rigField "$rigOut" W2_GATE_NEW )" "yes"
rigAssert "and a write in the one it left is refused" "$( rigField "$rigOut" W2_GATE_OLD )" "no"

echo "-- 5. the third quiet wait moves it once more, and nothing grows --"
rigAssert "the third quiet wait switches as well" "$( rigField "$rigOut" W3_SESSION )" "$rigMoved"
rigAssert "on that session's record alone" "$( rigField "$rigOut" W3_MARKS )" "RIG-MOVED-MARK "
rigAssert "and the count is that session's own, never a sum" "$( rigField "$rigOut" W3_COUNT )" "2"
rigAssert "with the kept duty session naming it" "$( rigField "$rigOut" W3_POINTER )" "$rigMoved"

echo "-- 6. the control: a session that keeps no context refuses, and the run stays where it is --"
rigAssert "the run stays in the session it held" "$( rigField "$rigOut" BLANK_SESSION )" "$rigMoved"
rigAssert "with that session's own record, unchanged" "$( rigField "$rigOut" BLANK_MARKS )" "RIG-MOVED-MARK "
rigAssert "and the kept duty session is left exactly as it was" "$( rigField "$rigOut" BLANK_POINTER )" "$rigMoved"

echo "-- 7. the helper loads the file its own call needs, never trusting a caller to have loaded it --"
rigAssert "the helper's call finds its owner loaded by the helper itself" "$( rigField "$rigGuardOut" G_HELPER )" "loaded"
rigAssert "so the session's input root is built on that owner's path" "$( rigField "$rigGuardOut" G_INPUT )" "1"
rigAssert "and its output root too" "$( rigField "$rigGuardOut" G_OUTPUT )" "1"

printf 'DUTY_RELINK: %s (%d passed, %d failed)\n' "$([ "$rigFailCount" = 0 ] && echo OK || echo FAIL)" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ] || exit 1
exit 0
