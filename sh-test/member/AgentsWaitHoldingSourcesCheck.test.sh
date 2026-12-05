#!/usr/bin/env bash
## Behavioural check on the one decision point of the hold (AgentsTools.MemberWaitSources.include, "HOLDING"): where a Wait sets its sources, a duty's wait
## (a wait that names the member's tagged source) under the hold takes its floor and the held source `slack:holding-calls` and nothing else, so its input
## scan and every source of its own are left out; the schedule keeps the flag's marker beside the flag. Held:
##   1. UNDER THE HOLD a duty's wait names `slack:holding-calls` alone beside the session's floor: no scan, no tags, no DM, no wake marker, no inquiry, no file.
##   2. CONTROL, no hold: the same wait keeps every source it names, so the replacement is the hold's and nothing else's.
##   3. A WAIT THAT IS NO DUTY'S (no tagged source) under the hold keeps the sources it names.
##   4. THE COLLECT OF THE DUTY'S INPUT SCAN (tags, mentions, team channel) takes the held source alone under the hold, and keeps all three with no hold.
## Red before the change: 1 lists every source the wait named.
## Offline: a Slack-shaped fake curl logs and answers any call; every tree is this rig's own. The held source cannot read the rig's Slack, so it stands in the never-read list.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitHoldingSourcesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigW="$rigTmp/ws" rigD="$rigTmp/data" rigH="$rigTmp/home"
rigMember="magic-coordinator"
mkdir -p "$rigW/.local/.agents" "$rigW/.local/agents/spawned/rig" "$rigW/.local/agents/members/$rigMember" "$rigW/.local/agents/schedule" "$rigH" "$rigD"
rigCopyTree "${rigHere%/myx/myx.distro-agents/sh-lib}" "$rigW/source" || rigRefuse "the rig's source copy could not be made"
printf '# %s\n' "$rigMember" > "$rigW/.local/agents/members/$rigMember/SKILL.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigW/.local/.agents/magic-team.agent.env"
rigQuiet="$rigTmp/quiet.txt"
: > "$rigQuiet"
## The hold is set and cleared by the schedule's own setter, which keeps the marker the Wait reads.
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigW" rigOwnerData="$rigD" rigOwnerHome="$rigH" rigOwnerOrigin="$rigW/source"
rigBind(){ ## session id -- the spawn record of the session
	printf -- '---\nspawn-id: %s\nsession-id: %s\nstatus: spawn-started\n---\n' "$1" "$1" > "$rigW/.local/agents/spawned/rig/$1.spawn.md"
}
for rigOne in rig-hold-session rig-control-session rig-other-session ; do rigBind "$rigOne" ; done
## One Wait, timeout 0, as a run of the session named; the rest are the sources and options.
rigWait(){ ## result name, session id, then the options of the wait
	local waitRc=0 waitName="$1" waitSession="$2"
	shift 2
	( cd "$rigW" && env -u MDAT_SKILLSET_ROOT -u CLAUDE_CODE_SESSION_ID HOME="$rigH" MMDAPP="$rigW" MDLT_ORIGIN="$rigW/source" MDAT_DATA_ROOT="$rigD" RIG_SCENARIO="$rigTmp" \
		MDAT_SESSION_ID="$waitSession" MDAT_SPAWN_SESSION_ID="$waitSession" MDAT_SPAWN_AGENT="$rigMember" MDAT_WAIT_REMIND=off \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigW/source/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "$waitSession" --wait-timeout 0 "$@" ) > "$rigTmp/$waitName.out" 2> "$rigTmp/$waitName.err" < /dev/null 4> /dev/null || waitRc=$?
	printf '%s' "$waitRc" > "$rigTmp/$waitName.rc"
}
rigSources(){ ## result name -- the `# sources:` line without the floor of the session (`replies:` and `chat:`)
	LC_ALL=C sed -n 's/^# sources: //p' "$rigTmp/$1.out" | head -1 | LC_ALL=C sed -e 's/replies:[^ ]* *//' -e 's/chat:[^ ]* *//' -e 's/ *$//'
}
rigKinds(){ ## result name -- the kinds of the sources, sorted, space separated
	rigSources "$1" | LC_ALL=C tr ' ' '\n' | LC_ALL=C sed 's/:.*//' | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' | LC_ALL=C sed 's/ $//'
}

## The collect of the duty's input scan: the same Wait, named by the member, the window one second, as the scan makes it.
rigCollect(){ ## result name, session id
	local collectRc=0
	( cd "$rigW" && env -u MDAT_SKILLSET_ROOT -u CLAUDE_CODE_SESSION_ID HOME="$rigH" MMDAPP="$rigW" MDLT_ORIGIN="$rigW/source" MDAT_DATA_ROOT="$rigD" RIG_SCENARIO="$rigTmp" \
		MDAT_SESSION_ID="$2" MDAT_SPAWN_SESSION_ID="$2" MDAT_SPAWN_AGENT="$rigMember" MDAT_WAIT_REMIND=off \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigW/source/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-wait-for-input "$rigMember" --wait-collect 1 \
		--wait-source "tagged:$rigMember" --wait-source "mentions:$rigMember" --wait-source slack:magic-team ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" < /dev/null 4> /dev/null || collectRc=$?
	printf '%s' "$collectRc" > "$rigTmp/$1.rc"
}
rigDuty=( --wait-source "scan:work-duty" --wait-source "tagged:$rigMember" --wait-source "dms:$rigMember" --wait-source "inquiries:$rigMember" --wait-source "wake:$rigMember" --wait-source "file:$rigQuiet" )
echo "-- 1. under the hold a duty's wait takes the held source alone beside its floor --"
rigOwnerHoldSet on || rigRefuse "the hold could not be set by its owner"
rigWait w1 rig-hold-session "${rigDuty[@]}"
rigAssert "the sources are the held source alone" "$( rigSources w1 )" "slack:holding-calls"
echo "-- 4. under the hold the collect of the duty's input scan takes the held source alone --"
rigCollect c1 rig-hold-session
rigAssert "the collect's sources are the held source alone" "$( rigSources c1 )" "slack:holding-calls"
echo "-- 3. a wait that is no duty's keeps its sources under the hold --"
rigWait w3 rig-other-session --wait-source "file:$rigQuiet"
rigAssert "the file source stays" "$( rigSources w3 )" "file:$rigQuiet"
echo "-- 2. control, no hold: every source the duty named is kept --"
rigOwnerHoldSet off || rigRefuse "the hold could not be cleared by its owner"
rigWait w2 rig-control-session "${rigDuty[@]}"
rigAssert "the scan, the tags, the DMs, the inquiries, the wake marker and the file all stand" "$( rigKinds w2 )" "dms file inquiries scan tagged wake"
rigCollect c2 rig-control-session
rigAssert "the collect keeps the tags, the mentions and the team channel" "$( rigKinds c2 )" "mentions slack tagged"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT HOLDING SOURCES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_HOLDING_SOURCES: OK (%d assertions, offline)\n' "$rigPassCount"
