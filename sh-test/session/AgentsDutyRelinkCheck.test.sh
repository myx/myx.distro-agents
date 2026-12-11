#!/usr/bin/env bash
## Behavioural check on S15.6's in-process session relink: a duty that leaves one session moves into its batch's next one
## inside ONE process, and the run then sends that session's own kept context.
## The relink is two files: AgentsHarnessRelink.include, and AgentsTools.DutySwitch.include for the tooling's own pointer.
## Both sides of a switch are asserted, and the control is a session that keeps none:
##   - the target session's records arrive, and none of the session the duty left survives in the array;
##   - nothing grows: the array is the target's own count, on the first switch and on the switch back;
##   - the kept duty session names the session the duty went to, read from the stored line and by the supervisor's scan;
##   - a target that keeps no context refuses, and leaves the run in the session it held.
## THE ROUND TRIP IS DRIVEN IN ONE PROCESS, which is the whole point of the item: two bash processes would let the kept
## file's own writer check pass for the wrong reason. The kept contexts are made by the harness's own writer
## (AgentsHarnessContextBegin), never by hand. Offline: a temp workspace, no provider and no network.
## Before the relink lands, both its files are absent and every field reads `absent`: that run reads 0 passed, 17 failed.
## The rig itself starts either way, so no failure here is a rig fault.
set -u
: "${MMDAPP:?MMDAPP is not set}"
: "${MDLT_ORIGIN:?MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
[ -d "$rigPackage/sh-test/session" ] || { echo "⛔ ERROR: no myx.distro-agents at the origin this workspace resolves: $rigPackage" >&2 ; exit 1 ; }
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## Each subject is found by the function it defines, over the subsystem folders, never by one fixed folder: a move of the
## file leaves this check running, and the drive below loads the one file found here.
rigRelink="$( grep -l -F 'AgentsHarnessSessionSwitch(){' "$rigPackage"/sh-lib/*/"AgentsHarnessRelink.include" 2> /dev/null | sed -n 1p )"
rigDutySwitch="$( grep -l -F 'AgentsToolsDutySwitchTo(){' "$rigPackage"/sh-lib/*/"AgentsTools.DutySwitch.include" 2> /dev/null | sed -n 1p )"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyRelinkCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
## The two long names differ in their first eight characters: the supervisor's scan prints a session's first eight, so the
## assertion over its line can name which session the pointer holds.
rigMember=magic-rig rigHeld=rig-held-aaaa rigMoved=rig-moved-bbbb rigBlank=rig-blank-cccc
mkdir -p "$rigWs/.local/agents/spawned/$rigHeld" "$rigWs/.local/agents/spawned/$rigMoved" "$rigWs/.local/agents/spawned/$rigBlank" \
	"$rigWs/.local/temp" "$rigWs/.local/agents/sessions" || rigRefuse "the rig's workspace could not be made"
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
	printf '%s\n' "$1" | LC_ALL=C awk -F= -v want="$2" '$1 == want { print substr($0, length(want) + 2) ; exit ; }'
}

## THE SUBJECT ABSENT PRINTS `absent` IN EVERY FIELD, so each statement below reports the absence instead of passing on it.
rigDrive(){ ## nothing -- the whole round trip, printed as `<field>=<value>` lines
	if [ -z "$rigRelink" ] || [ -z "$rigDutySwitch" ] ; then
		printf 'FIRST_BEFORE=absent\nFIRST_RC=absent\nFIRST_SESSION=absent\nFIRST_COUNT=absent\nFIRST_MARKS=absent\nFIRST_POINTER=absent\nFIRST_DUTY=absent\nFIRST_KEPT=absent\n'
		printf 'SECOND_RC=absent\nSECOND_SESSION=absent\nSECOND_COUNT=absent\nSECOND_MARKS=absent\nSECOND_POINTER=absent\nSECOND_DUTY=absent\n'
		printf 'BLANK_RC=absent\nBLANK_SESSION=absent\nBLANK_MARKS=absent\nBLANK_POINTER=absent\n'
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
		. "$harnessHere/harness/AgentsHarnessContext.include" || exit 1
		. "$harnessHere/harness/AgentsHarnessCheckpoint.include" || exit 1
		. "$harnessHere/harness/AgentsHarnessRelink.include" || exit 1
		. "$harnessHere/supervise/AgentsTools.SuperviseDutyDown.include" || exit 1
		## Both sessions keep a context of their own, made by the harness writer, in this one process.
		for driveSession in "$RIG_HELD" "$RIG_MOVED" ; do
			MDAT_SPAWN_SESSION_ID="$driveSession" harnessSessionId="$driveSession"
			MDAT_SPAWN_SANDBOX_ROOT="$MMDAPP/.local/agents/spawned/$driveSession"
			harnessContextFile="$( AgentsHarnessContextFileOf "$MDAT_SPAWN_SANDBOX_ROOT" "$driveSession" )"
			case "$driveSession" in "$RIG_HELD") driveMark=RIG-HELD-MARK ;; *) driveMark=RIG-MOVED-MARK ;; esac
			harnessMessages=( "{\"role\":\"user\",\"content\":\"$driveMark\"}" )
			AgentsHarnessContextBegin 0
			[ -s "$harnessContextFile" ] || exit 1
		done
		## This run starts in the first session, on its own record.
		MDAT_SPAWN_SESSION_ID="$RIG_HELD" harnessSessionId="$RIG_HELD"
		MDAT_SPAWN_SANDBOX_ROOT="$MMDAPP/.local/agents/spawned/$RIG_HELD"
		harnessContextFile="$( AgentsHarnessContextFileOf "$MDAT_SPAWN_SANDBOX_ROOT" "$RIG_HELD" )"
		harnessMessages=( "{\"role\":\"user\",\"content\":\"RIG-HELD-MARK\"}" )
		AgentsHarnessContextBegin 0
		## A member of the scan table names the duty session the schedule keeps: the row says that member is at work in the
		## session this run holds, so the scan prints a line exactly when the kept session is another one.
		driveRow="$( printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s" \
			"$RIG_HELD" "$RIG_HELD.spawn.md" "$( date +%s )" "$RIG_HELD" "$RIG_HELD" "$RIG_MEMBER" spawn-started "" "" "" "magic-rig.work-duty.routine.md" )"
		driveKept(){ ## -- the kept duty session, at the eight characters the supervisor scan prints
			AgentsToolsSuperviseDutyDown "$MMDAPP" "$( date +%s )" "$driveRow" 2> /dev/null \
				| LC_ALL=C awk "{ for ( driveAt = 1 ; driveAt <= NF ; driveAt++ ) if ( index( \$( driveAt ), \"kept=\" ) == 1 ) { print substr( \$( driveAt ), 6, 8 ) ; exit ; } }"
		}
		drivePointer(){ ## -- the kept duty session as the tooling stored it, its own line
			local driveLine=""
			IFS= read -r driveLine 2> /dev/null < "$MMDAPP/.local/agents/schedule/duty-session/$RIG_MEMBER" || :
			printf "%s" "${driveLine:-}"
		}
		printf "FIRST_BEFORE=%s\n" "$( driveKept )"
		AgentsHarnessSessionSwitch "$RIG_MOVED" ; printf "FIRST_RC=%s\n" "$?"
		printf "FIRST_SESSION=%s\n" "$MDAT_SPAWN_SESSION_ID"
		printf "FIRST_COUNT=%s\n" "${#harnessMessages[@]}"
		printf "FIRST_MARKS=" ; printf "%s\n" "${harnessMessages[@]:-}" | LC_ALL=C grep -o "RIG-[A-Z]*-MARK" | LC_ALL=C tr "\n" " " ; printf "\n"
		printf "FIRST_POINTER=%s\n" "$( drivePointer )"
		printf "FIRST_DUTY=%s\n" "$( driveKept )"
		printf "FIRST_KEPT=" ; LC_ALL=C awk -v mode=validate "${harnessContextAwk[@]}" "$harnessContextFile" 2> /dev/null || printf "none" ; printf "\n"
		## The switch back, in the same process: the first session is the one it left, and its own record is what it sends.
		AgentsHarnessSessionSwitch "$RIG_HELD" ; printf "SECOND_RC=%s\n" "$?"
		printf "SECOND_SESSION=%s\n" "$MDAT_SPAWN_SESSION_ID"
		printf "SECOND_COUNT=%s\n" "${#harnessMessages[@]}"
		printf "SECOND_MARKS=" ; printf "%s\n" "${harnessMessages[@]:-}" | LC_ALL=C grep -o "RIG-[A-Z]*-MARK" | LC_ALL=C tr "\n" " " ; printf "\n"
		printf "SECOND_POINTER=%s\n" "$( drivePointer )"
		printf "SECOND_DUTY=%s\n" "$( driveKept )"
		## The control: a session that keeps no context is refused, and this run stays where it is.
		AgentsHarnessSessionSwitch "$RIG_BLANK" ; printf "BLANK_RC=%s\n" "$?"
		printf "BLANK_SESSION=%s\n" "$MDAT_SPAWN_SESSION_ID"
		printf "BLANK_MARKS=" ; printf "%s\n" "${harnessMessages[@]:-}" | LC_ALL=C grep -o "RIG-[A-Z]*-MARK" | LC_ALL=C tr "\n" " " ; printf "\n"
		printf "BLANK_POINTER=%s\n" "$( drivePointer )"
		rm -rf -- "$harnessScratch"
	' rigdrive 2> /dev/null
}

echo "-- 1. the switch, and both sides of it --"
rigOut="$( rigDrive )"
rigAssert "before any switch the scan reads no kept duty session for the member" "$( rigField "$rigOut" FIRST_BEFORE )" ""
rigAssert "the switch is taken" "$( rigField "$rigOut" FIRST_RC )" "0"
rigAssert "the run now is the session the duty moved to" "$( rigField "$rigOut" FIRST_SESSION )" "$rigMoved"
rigAssert "and it sends that session's own record alone" "$( rigField "$rigOut" FIRST_MARKS )" "RIG-MOVED-MARK "
rigAssert "nothing grows: the array is the target's own count" "$( rigField "$rigOut" FIRST_COUNT )" "1"
rigAssert "the kept file it continues holds exactly what it sends" "$( rigField "$rigOut" FIRST_KEPT )" "1"

echo "-- 2. the tooling's kept duty session names the session the duty went to --"
rigAssert "the tooling stored the new session, not the one it left" "$( rigField "$rigOut" FIRST_POINTER )" "$rigMoved"
rigAssert "and the supervisor's own scan now reads the duty as detached to it" "$( rigField "$rigOut" FIRST_DUTY )" "${rigMoved:0:8}"

echo "-- 3. the switch back, in the same process, grows nothing --"
rigAssert "a switch back in the same process is taken" "$( rigField "$rigOut" SECOND_RC )" "0"
rigAssert "on the first session's own record alone" "$( rigField "$rigOut" SECOND_MARKS )" "RIG-HELD-MARK "
rigAssert "and the count is that session's own, never a sum" "$( rigField "$rigOut" SECOND_COUNT )" "1"
rigAssert "and the kept duty session names it again" "$( rigField "$rigOut" SECOND_POINTER )" "$rigHeld"
rigAssert "with the scan reading the duty attached again, so its line is gone" "$( rigField "$rigOut" SECOND_DUTY )" ""

echo "-- 4. the control: a session that keeps no context refuses, and the run stays where it is --"
rigAssert "a session that keeps no context is refused" "$( rigField "$rigOut" BLANK_RC )" "1"
rigAssert "and the run stays in the session it held" "$( rigField "$rigOut" BLANK_SESSION )" "$rigHeld"
rigAssert "with that session's own record, unchanged" "$( rigField "$rigOut" BLANK_MARKS )" "RIG-HELD-MARK "
rigAssert "and the kept duty session is left exactly as it was" "$( rigField "$rigOut" BLANK_POINTER )" "$rigHeld"

printf 'DUTY_RELINK: %s (%d passed, %d failed)\n' "$([ "$rigFailCount" = 0 ] && echo OK || echo FAIL)" "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ] || exit 1
exit 0
