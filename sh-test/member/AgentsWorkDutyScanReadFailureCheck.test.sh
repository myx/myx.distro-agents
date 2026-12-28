#!/usr/bin/env bash
## Behavioural check on two reads of the work-duty input scan (--intern-op-work-duty-input-scan): a read that FAILS is an error
## in the scan's result, never an empty section.
##   1. THE CONTROL: a quiet Slack and an empty board say `Nothing new in Slack.` and `# ready: 0`, exit 0.
##   2. A team channel Slack refuses: the scan says Slack could not be read, never `Nothing new in Slack.`, and exits non-zero.
##   3. A review folder that cannot be listed: the scan says the handbacks could not be read, gives no ready count for them, and exits non-zero.
## Offline: a Slack-shaped fake curl first on PATH.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTest="$rigOrigin/myx/myx.distro-agents/sh-test"
rigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWorkDutyScanReadFailureCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's control-thread fixture is missing from the package"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; chmod -R u+rwx -- "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home" "$rigTmp/skills/keeper-rig"
printf 'rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.basic.md" ; printf 'rig\n' > "$rigTmp/skills/keeper-rig/keeper-rig.armed.md"
cp "$rigTest/check-fixtures/work-duty.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigScene(){ ## name
	rigDir="$rigTmp/$1"
	rigWs="$rigDir/ws" rigData="$rigDir/data"
	mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigWs/.local/agents/sessions/rig-session" "$rigData/board"
	rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills" rigOwnerMember=keeper-rig
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigWs/.local/.agents/magic-team.agent.env"
	rigOwnerBoardReady
}
rigScan(){ ## the scan of keeper-rig: out and err kept in the scene, its status printed
	local scanRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigDir" MDAT_WAIT_REMIND=off MDAT_WAIT_POLL_SECONDS=1 python3 -I -B "$rigTest/check-fixtures/rig-exec.py" --alarm 180 -- \
		bash "$rigTool" --intern-op-work-duty-input-scan keeper-rig --session-id rig-session < /dev/null ) > "$rigDir/scan.out" 2> "$rigDir/scan.err" || scanRc=$?
	[ "$scanRc" = 0 ] && printf zero || printf nonzero
}
rigCount(){ ## the lines of the scan's report holding the text
	grep -c -F -- "$1" "$rigDir/scan.out" || :
}
rigHandbacks(){ ## the handbacks section of the report
	awk '/^## / { inSection = ( $0 == "## Handbacks ready for the duty" ) ; next ; } inSection && NF' "$rigDir/scan.out"
}

echo "-- 1. the control: a quiet Slack and an empty board --"
rigScene quiet
rigAssert "the scan exits 0" "$( rigScan )" zero
rigAssert "Slack has nothing new" "$( rigCount 'Nothing new in Slack.' )" 1
rigAssert "no handback is ready" "$( rigHandbacks | tr '\n' '|' )" "(none)|# ready: 0|"

echo "-- 2. a team channel Slack refuses --"
rigScene slack
printf '{"ok":false,"error":"internal_error"}\n' > "$rigDir/history.CRIG00001.json"
rigAssert "the scan exits non-zero" "$( rigScan )" nonzero
rigAssert "it says Slack could not be read, and never that nothing is new" "$( rigCount 'Slack could not be read' ):$( rigCount 'Nothing new in Slack.' )" "1:0"

echo "-- 3. a review folder that cannot be listed --"
rigScene handbacks
chmod 000 "$rigData/board/review" || rigRefuse "the review folder could not be closed"
rigBusyRc="$( rigScan )"
chmod 755 "$rigData/board/review"
rigAssert "the scan exits non-zero" "$rigBusyRc" nonzero
rigAssert "it says so, with no ready count of its own" "$( rigHandbacks | tr '\n' '|' )" "(the handbacks could not be read)|"

printf '\n  %s passed, %s failed\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" -eq 0 ] || exit 1
printf 'WORK_DUTY_SCAN_READ_FAILURE: OK\n'
