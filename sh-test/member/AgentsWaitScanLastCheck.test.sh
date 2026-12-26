#!/usr/bin/env bash
## Behavioural check on the order of scans in a Wait and on the scan not begun (AgentsTools.MemberWait.decl.include, "THE SCANS ARE READ LAST" and the
## round loop). A scan is the one source whose read takes minutes, so in a session's wait it follows every other source, and it is not begun once
## something has arrived in the round, nor once the bound has passed in it. Held:
##   1. a scan named first is read last: it follows the other sources in `# sources:`
##   2. a scan is not begun once something has arrived in the round: the inbox arrival is returned, the scan is named in WAIT-NEVER-READ and none of its report is in the return
##   3. control, nothing else arrived: the same scan is read and arrives
## Red before the change: 1 lists the scan first, and 2 returns the scan too.
## The default sources (team channel, owner DM) come first in every wait and the rig's Slack cannot read them, so they stand in the never-read list.
## Offline: a Slack-shaped fake curl logs and answers any call; every tree is this rig's own; the collect window of the scan is one second.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="${rigHere%/sh-lib}/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
## A scan may start the control thread of a session of its rig that is not finished: the rig ends it.
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitScanLastCheck )" || exit 1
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
mkdir -p "$rigW/.local/.agents" "$rigW/.local/agents/spawned/rig" "$rigW/.local/agents/members/$rigMember" "$rigH"
## The rig's own workspace has a source folder: the context of the tool is detected from it.
rigCopyTree "${rigHere%/myx/myx.distro-agents/sh-lib}" "$rigW/source" || rigRefuse "the rig's source copy could not be made"
printf '# %s\n' "$rigMember" > "$rigW/.local/agents/members/$rigMember/SKILL.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nWAIT_COLLECT_SECONDS=1\n' > "$rigW/.local/.agents/magic-team.agent.env"
rigQuiet="$rigTmp/quiet.txt"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="${rigWs:-$rigTmp/ws}" rigOwnerData="${rigData:-${rigD:-${rigStore:-${rigOut:-$rigTmp/data}}}}" rigOwnerHome="${rigHome:-$rigTmp/home}" rigOwnerSkills="${rigSkills:-$rigTmp/skills}"
: > "$rigQuiet"
rigBind(){ ## session id, routine file name or empty -- the spawn record of the session
	{
		printf -- '---\nspawn-id: %s\nsession-id: %s\n' "$1" "$1"
		[ -z "$2" ] || printf 'routine: %s\n' "$2"
		printf 'status: spawn-started\n---\n'
	} > "$rigW/.local/agents/spawned/rig/$1.spawn.md"
}
## Each case waits as a session of its own: a Wait keeps when it last checked a scan for the session's next Wait, so a scan read in one
## case would stand inside its check interval in the next, and be counted read without being begun.
for rigOne in rig-plain-session rig-plain-session-2 rig-plain-session-3 ; do rigBind "$rigOne" "" ; done
## One Wait, timeout 0, as a run of the session named; the rest are the sources and options.
rigWait(){ ## result name, session id, then the options of the wait
	local waitRc=0 waitName="$1" waitSession="$2"
	shift 2
	( cd "$rigW" && env -u MDAT_SKILLSET_ROOT -u CLAUDE_CODE_SESSION_ID HOME="$rigH" MMDAPP="$rigW" MDLT_ORIGIN="$rigW/source" MDAT_DATA_ROOT="$rigD" RIG_SCENARIO="$rigTmp" \
		MDAT_SESSION_ID="$waitSession" MDAT_SPAWN_SESSION_ID="$waitSession" MDAT_SPAWN_AGENT="$rigMember" MDAT_WAIT_REMIND=off \
		python3 -I -B "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 120 -- bash "$rigW/source/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member "$rigMember" --wait-default --wait-session-id "$waitSession" --wait-timeout 0 "$@" ) > "$rigTmp/$waitName.out" 2> "$rigTmp/$waitName.err" < /dev/null 4> /dev/null || waitRc=$?
	printf '%s' "$waitRc" > "$rigTmp/$waitName.rc"
}
rigResult(){ ## result name -- the outcome word of its WAIT-RESULT line, or none
	local resultWord
	resultWord="$( LC_ALL=C sed -n 's/^WAIT-RESULT: \([A-Z]*\).*/\1/p' "$rigTmp/$1.out" | head -1 )"
	printf '%s' "${resultWord:-none}"
}
rigSources(){ ## result name -- the `# sources:` line without the floor of the session (`replies:` and `chat:`)
	sed -n 's/^# sources: //p' "$rigTmp/$1.out" | head -1 | sed -e 's/replies:[^ ]* *//' -e 's/chat:[^ ]* *//' -e 's/ *$//'
}
rigArrivals(){ ## result name -- the sources that arrived, in order, space separated
	sed -n 's/^# arrived on: //p' "$rigTmp/$1.out" | LC_ALL=C tr '\n' ' ' | sed 's/ $//'
}
rigNeverRead(){ ## result name -- the WAIT-NEVER-READ line, or none
	local neverLine
	neverLine="$( sed -n 's/^WAIT-NEVER-READ: //p' "$rigTmp/$1.out" | head -1 )"
	printf '%s' "${neverLine:-none}"
}

printf -- '---\ntype: note\nfrom: %s\n---\n\n# Note: scan last\n' "$rigMember" | rigOwnerInboxPut "$rigMember" note-20261022T1800Z-scan-last.md
echo "-- 1. a scan named first is read last --"
rigWait w1 rig-plain-session --wait-source scan:work-duty --wait-source "file:$rigQuiet"
## The other sources stand in the order of their check intervals (MemberWaitRun.include, S5.7); the scan, the slowest, is the last of them.
rigW1Sources="$( rigSources w1 )"
rigAssert "the scan follows the file" "$( case " $rigW1Sources " in (*" file:$rigQuiet "*) printf file ;; esac ) ${rigW1Sources##* }" "file scan:work-duty"
echo "-- 2. a scan is not begun once something has arrived --"
rigWait w2 rig-plain-session-2 --wait-source scan:work-duty --wait-source "inbox:$rigMember" --wait-since-utime 1
rigAssert "the inbox arrival is returned, the scan is not"        "$( rigResult w2 ):$( rigArrivals w2 ):$( rigNeverRead w2 )" "RECEIVED:inbox:$rigMember:[scan:work-duty]"
echo "-- 3. control, nothing else arrived: the scan is read --"
rm -f "$rigD/inboxes/$rigMember/incoming/note-20261022T1800Z-scan-last.md"
## The report the first case returned is kept for the member, across its sessions: forgotten here, so this one is news again.
rm -f "$rigW/.local/agents/member-pointers/$rigMember.pointers"
rigWait w3 rig-plain-session-3 --wait-source scan:work-duty --wait-source "inbox:$rigMember" --wait-since-utime 1
rigAssert "the scan arrives, nothing is named as never read"      "$( rigResult w3 ):$( rigArrivals w3 ):$( rigNeverRead w3 )" "RECEIVED:scan:work-duty:none"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT SCAN LAST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_SCAN_LAST: OK (%d assertions, offline)\n' "$rigPassCount"
