#!/usr/bin/env bash
## Behavioural check: a run that ends on a signal names that signal and the condition it ended on in its own
## record, which the one closer every end goes through writes (AgentsToolsSpawnProxyCloseSandboxOnce). An
## ordinary end names no signal, and each signal answers only its own exit code.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigClose=""
for rigFound in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SpawnProxyClose.decl.include ; do
	[ -f "$rigFound" ] && rigClose="$rigFound"
done
rigFixture="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -n "$rigClose" ] || rigRefuse "the package holds no closer under sh-lib/*/ at the origin this workspace resolves"
[ -f "$rigFixture" ] || rigRefuse "the store driver is missing from the package: $rigFixture"
mkdir -p "$MMDAPP/.local/temp" || exit 1
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/AgentsRunSignalRecordCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home" rigSkills="$rigTmp/skills"
mkdir -p "$rigWs/.local/.agents" "$rigHome" "$rigTmp/bin" || exit 1
for rigMember in rig-member magic-coordinator ; do
	mkdir -p "$rigSkills/$rigMember" || exit 1
	printf 'rig\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
	printf 'rig\n' > "$rigSkills/$rigMember/$rigMember.armed.md"
done

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
. "$rigFixture" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome" rigOwnerSkills="$rigSkills" rigOwnerPath="$rigTmp/bin:/usr/bin:/bin"

## One header of a record, its whole value; nothing where the record carries none.
rigHeader(){ ## record path, header name
	LC_ALL=C awk -v matchKey="$2: " '
		$0 == "---" { fence++ ; next ; }
		fence == 1 && index( $0, matchKey ) == 1 { print substr( $0, length( matchKey ) + 1 ) ; exit ; }
	' "$1" 2> /dev/null
}

## One run's record, closed once with the exit code and the reason the caller gives for it, and the record's
## path on stdout. The closer's own warnings ride stderr alone, so a reading of this function's output is the path.
rigCloseOnce(){ ## run id, exit code, reason (may be empty), extra frontmatter lines (may be empty)
	local rigOne="$1" rigExit="$2" rigWhy="$3" rigExtra="${4:-}" rigFile=""
	{
		printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: rig-member\nstatus: spawn-started\ntracking: task-rig\n' "$rigOne" "$rigOne"
		[ -z "$rigExtra" ] || printf '%s\n' "$rigExtra"
		printf -- '---\n\nrig run %s\n' "$rigOne"
	} | rigOwnerSpawnPut "$rigOne" || rigRefuse "the record of $rigOne could not be written"
	rigFile=""
	type AgentsToolsSessionStoreSpawnRecordFindInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStoreSpawnRecordFindInto.decl.include" || exit 1
	rigOwnerStore AgentsToolsSessionStoreSpawnRecordFindInto rigFile "$rigWs" "$rigOne" || rigRefuse "the record of $rigOne was not written where the store keeps it"
	[ -f "$rigFile" ] || rigRefuse "the store names no record for $rigOne"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=rig-member \
		MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDAT_SCHEDULE_THREAD=off \
		bash -c '. "$1" || exit 90
			type AgentsToolsSpawnProxyCloseSandbox > /dev/null 2>&1 || { echo NO-CLOSER >&2 ; exit 91 ; }
			AgentsToolsSpawnProxyCloseSandbox "$2" failed "$3" "$4" > /dev/null' rig "$rigClose" "$rigFile" "$rigExit" "$rigWhy" \
		|| rigRefuse "the closer of $rigOne ended with a failure, so the reading below is of no close"
	printf '%s\n' "$rigFile"
}

## 1 and 2. A signalled end names its signal, and does so inside end-reason.
rigTerm="$( rigCloseOnce 5d1e0a11-0000-4000-8000-000000000001 143 "" )" || exit 1
rigAssert "SIGTERM is named on the run's own record" "$( rigHeader "$rigTerm" end-reason )" "SIGTERM (143), no kill and no bound recorded"
rigKill="$( rigCloseOnce 5d1e0a11-0000-4000-8000-000000000002 137 "" )" || exit 1
rigAssert "SIGKILL is named on the run's own record" "$( rigHeader "$rigKill" end-reason )" "SIGKILL (137), no kill and no bound recorded"

## 3. Why it ended, beside the signal: the bound the caller gave, or a kill already on the record.
rigBound="$( rigCloseOnce 5d1e0a11-0000-4000-8000-000000000003 143 "ended at the spawn bound of 3600 seconds (SPAWN_WAIT_TIMEOUT_SECONDS)" )" || exit 1
rigAssert "the spawn bound is named as the condition" "$( rigHeader "$rigBound" end-reason )" "SIGTERM (143), ended at the spawn bound of 3600 seconds (SPAWN_WAIT_TIMEOUT_SECONDS)"
rigOther="$( rigCloseOnce 5d1e0a11-0000-4000-8000-000000000008 143 "the accept of dispatch-20261101T2300Z-acc by magic-coordinator" )" || exit 1
rigAssert "a reason no kill and no bound gave is not read as one" "$( rigHeader "$rigOther" end-reason )" "SIGTERM (143), the accept of dispatch-20261101T2300Z-acc by magic-coordinator, no kill and no bound recorded"
rigKilled="$( rigCloseOnce 5d1e0a11-0000-4000-8000-000000000004 143 "" "$( printf 'killed-by: session-control\nkilled-at: 2026-12-04 19:36 +0200' )" )" || exit 1
rigAssert "a kill already on the record keeps its own name" "$( rigHeader "$rigKilled" killed-by )" "session-control"
rigAssert "and the signal is still named beside it" "$( rigHeader "$rigKilled" end-reason )" "SIGTERM (143), no kill and no bound recorded"

## 4. Controls, both directions: an ordinary end names no signal, each signal answers only its own code,
## and no value of the tooling's own lands in killed-by, which AgentsToolsRunKilled reads as a console kill.
rigClean="$( rigCloseOnce 5d1e0a11-0000-4000-8000-000000000006 0 "" )" || exit 1
rigAssert "a clean end writes no signal" "$( rigHeader "$rigClean" end-reason )" ""
rigFailed="$( rigCloseOnce 5d1e0a11-0000-4000-8000-000000000007 1 "no agent CLI was launched" )" || exit 1
rigAssert "an ordinary failure writes no signal" "$( rigHeader "$rigFailed" end-reason )" "no agent CLI was launched"
rigAssert "a clean end carries no killer" "$( rigHeader "$rigClean" killed-by )" ""
rigAssert "a signalled end carries no killer of the tooling's own" "$( rigHeader "$rigTerm" killed-by )" ""
rigAssert "the bound's own end carries none either" "$( rigHeader "$rigBound" killed-by )" ""
rigAssert "the SIGTERM run does not read as SIGKILL" "$( rigHeader "$rigTerm" end-reason )" "SIGTERM (143), no kill and no bound recorded"
rigAssert "the SIGKILL run does not read as SIGTERM" "$( rigHeader "$rigKill" end-reason )" "SIGKILL (137), no kill and no bound recorded"

printf 'AgentsRunSignalRecordCheck: %s passed, %s failed\n' "$rigPass" "$rigFail"
[ "$rigFail" = 0 ] || exit 1
exit 0
