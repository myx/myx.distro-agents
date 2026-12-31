#!/usr/bin/env bash
## Behavioural check on --manager-dashboard-read [<block>...], run against a rig workspace and a rig machine: its own
## clock, process list and system commands first on PATH. Held: the rows of every block, what is kept, that no figure is
## a secret and that it only reads, the caller rule and the help pair. Offline.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRead="--manager-dashboard-read"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
rigRealDate="$( command -v date )" || rigRefuse "no date on PATH"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerDashboardCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws-here" ; rigBare="$rigTmp/ws-bare" ; rigHome="$rigTmp/home" ; rigHomeBare="$rigTmp/home-bare" ; rigSkills="$rigTmp/skills"
rigAgents="$rigWs/.local/agents" ; rigData="$rigAgents/team-data-root" ; rigQueue="$rigHome/.agents/magic-team/retest-queue"
mkdir -p "$rigTmp/bin" "$rigWs/.local/.agents" "$rigAgents/pending" "$rigAgents/spawned/t-ask" "$rigBare/.local" "$rigHomeBare" "$rigQueue/waiting" "$rigQueue/done" \
	"$rigData/board/running" "$rigData/board/review" "$rigData/board/blocked" "$rigData/board/odd-state" "$rigData/inboxes/magic-coordinator/incoming" \
	|| rigRefuse "could not create the rig"
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
## The rig's clock: 2026-10-13 12:00:00 UTC, in seconds since 1970, kept in a file so that a section moves it.
rigNow=1791892800
printf '%s\n' "$rigNow" > "$rigTmp/now"

## Sessions as an earlier call left them: s-run runs (a run in a Wait), s-ask waits on an ask, s-open has no process.
{
	printf 't-run s-run - %s keeper-rig spawn-started - sp-run - - ws-here 2026-10-13_10:00_+0000 - run-one - -\n' "$rigHost"
	printf 't-run2 s-run - %s magic-rig spawn-started - sp-run2 - - ws-here 2026-10-13_10:05_+0000 - - - -\n' "$rigHost"
	printf 't-ask s-ask - %s keeper-rig spawn-started - sp-ask - - ws-here 2026-10-12_10:00_+0000 - - - -\n' "$rigHost"
	printf 't-open s-open - %s keeper-rig spawn-started - sp-open - - ws-here 2026-10-13_09:00_+0000 - - - -\n' "$rigHost"
	printf 't-today s-today - %s magic-rig spawn-succeeded 0 sp-today - - ws-here 2026-10-13_08:00_+0000 2026-10-13_09:00_+0000 - - -\n' "$rigHost"
	printf 't-old s-old - %s keeper-rig spawn-succeeded 0 sp-old - - ws-here 2026-10-01_08:00_+0000 2026-10-01_09:00_+0000 - - -\n' "$rigHost"
	printf 't-linger s-linger - %s keeper-rig spawn-succeeded 0 sp-linger - - ws-here 2026-10-01_10:00_+0000 2026-10-01_10:30_+0000 - - -\n' "$rigHost"
} > "$rigAgents/spawned-sessions.registry"
## Stores of the runs: tokens (none for sp-run2), its Wait, control threads (s-run lives, s-ask and s-old gone), deaths.
for rigOne in "sp-run 100 200 300 400" "sp-linger 5 5 5 5" "sp-today 10 20 30 40" "sp-old 1 1 1 4997" ; do
	mkdir -p "$rigAgents/sessions/${rigOne%% *}" && printf '%s\n' "${rigOne#* }" > "$rigAgents/sessions/${rigOne%% *}/tokens"
done
mkdir -p "$rigAgents/sessions/sp-run2" "$rigAgents/sessions/s-run/control" "$rigAgents/sessions/s-ask/control" "$rigAgents/sessions/s-open/control" "$rigAgents/sessions/s-today/control" "$rigAgents/sessions/s-old/control"
## A run stopped on the provider usage limit, its flag written by the writer of AgentsTools.UsageLimit.decl.include.
rigLimitFixture="$rigPackage/sh-test/check-fixtures/provider-usage-limit.refused.txt"
[ -f "$rigLimitFixture" ] || rigRefuse "the usage-limit fixture is missing: $rigLimitFixture"
( MMDAPP="$rigWs" ; . "$rigPackage/sh-lib/session/AgentsTools.UsageLimit.decl.include" ; AgentsToolsUsageLimitMark sp-today "$( cat "$rigLimitFixture" )" ) \
	|| rigRefuse "the usage-limit flag could not be kept in the store of sp-today"
printf '1 1792000000 tool Wait\n' > "$rigAgents/sessions/sp-run2/activity"
printf '5151 Tue_Oct_13_10:00:00_2026\n' > "$rigAgents/sessions/s-run/control/pid"
printf '6161 Tue_Oct_13_09:00:00_2026\n' > "$rigAgents/sessions/s-ask/control/pid"
printf '7171 Thu_Oct__1_08:00:00_2026\n' > "$rigAgents/sessions/s-old/control/pid"
printf 'sp-open member=keeper-rig role=executor found=2026-10-13T10:00:00Z told=2026-10-13T10:01:00Z asked=ask-9\n' > "$rigAgents/sessions/s-open/control/dead"
printf 'sp-today member=magic-rig role=executor found=2026-10-13T08:30:00Z told=2026-10-13T08:31:00Z asked=none settled=2026-10-13T08:31:00Z how=told\n' > "$rigAgents/sessions/s-today/control/dead"
printf 'sp-old member=keeper-rig role=executor found=2026-10-01T08:30:00Z told=2026-10-01T08:31:00Z asked=ask-8 answer=keep answered=2026-10-01T08:40:00Z\n' > "$rigAgents/sessions/s-old/control/dead"
## The process list of the rig: the two runs of s-run, the lingering one, and a tooling line that names a run.
{
	printf '4242 /usr/local/bin/fake-cli --session-id sp-run --agent keeper-rig\n'
	printf '4243 /usr/local/bin/fake-cli --session-id sp-run2 --agent magic-rig\n'
	printf '4244 /usr/local/bin/fake-cli --resume sp-linger\n'
	printf '4245 bash /rig/DistroAgentsKnowledge.fn.sh --member-help --team-member keeper-rig --session-id sp-open\n'
} > "$rigTmp/ps.list"

## Questions: ask-1 for the human-owner, asker idle; ask-2 oldest, asker runs; ask-3 of another host; ask-4 answered.
{
	printf 'ask-1.md ask sp-ask keeper-rig reply-pending reply_from_human-owner slack:human-owner\n'
	printf 'ask-2.md ask sp-run keeper-rig reply-pending reply_from_magic-coordinator slack:magic-coordinator\n'
	printf 'ask-3.md ask sp-far keeper-rig reply-pending reply_from_magic-coordinator slack:magic-coordinator\n'
	printf 'ask-4.md ask sp-old keeper-rig reply-received reply_from_human-owner slack:human-owner\n'
} > "$rigAgents/pending-replies.registry"
rigAsk(){ ## id, status, host, asking id, address-to, asked-at
	printf -- '---\nstatus: %s\nowner: keeper-rig\nhost: %s\nsession-id: %s\nkind: question\naddress-to: %s\nasked-at: %s\n---\n\n# Question\n\nasked-at: 1999-01-01 00:00 +0000\n' "$2" "$3" "$4" "$5" "$6" > "$rigAgents/pending/$1.md"
}
rigAsk ask-1 reply-pending "$rigHost" sp-ask human-owner "2026-10-13 08:00 +0000"
rigAsk ask-2 reply-pending "$rigHost" sp-run magic-coordinator "2026-10-12 12:00 +0000"
rigAsk ask-3 reply-pending far-host sp-far magic-coordinator "2026-10-13 11:00 +0000"
rigAsk ask-4 reply-received "$rigHost" sp-old human-owner "2026-10-01 08:00 +0000"
printf -- '---\nstatus: spawn-started\nhost: %s\n---\n' "$rigHost" > "$rigAgents/spawned/t-ask/sp-ask.spawn.md"

## THE MEMBERS: two that can be started, an identity record, and the team itself.
for rigOne in keeper-rig magic-rig human-owner magic-team ; do
	mkdir -p "$rigSkills/$rigOne" && printf -- '---\nname: %s\nstatus: active\n---\n# %s\n' "$rigOne" "$rigOne" > "$rigSkills/$rigOne/SKILL.md"
done
printf -- '---\nname: human-owner\nstatus: reference-only\n---\n# human-owner\n' > "$rigSkills/human-owner/SKILL.md"

## Team data: board items and a non-item, a state of no known name; and the state the main loop left.
rigOwnerBoardWrite running "one.md" -- 'x\n' ; rigOwnerBoardWrite running "two.md" -- 'x\n' ; rigOwnerBoardWrite running "notes.txt" -- 'a file of the board folder that is no item\n'
rigOwnerBoardWrite review "three.md" -- 'x\n'
## A state the board's list does not hold, still made by the owner's writer.
printf 'four\n' | rigOwnerBoardPut odd-state four.md || exit 1
printf 'MAIN_LOOP_LAST_OUTCOME=ok\nMAIN_LOOP_LAST_ITERATION_UTC=2026-10-13T11:59:00Z\nMAIN_LOOP_CONSECUTIVE_FAILURES=0\n' > "$rigAgents/main-loop.state"

## THE SERVICES: the schedule thread is gone and left its lock, the messages reader lives, and 600 messages wait to be sent.
mkdir -p "$rigAgents/schedule-thread" "$rigAgents/comms" || exit 1
( . "$rigPackage/sh-lib/common/AgentsTools.ThreadLock.decl.include" && AgentsToolsThreadLockTake "$rigAgents/schedule-thread/thread.lock" "5252 Tue_Oct_13_10:00:00_2026" && AgentsToolsThreadLockTake "$rigAgents/comms/lock" "5151 Tue_Oct_13_10:00:00_2026" \
	&& . "$rigPackage/sh-lib/comms/AgentsTools.CommsCache.decl.include" && for rigOne in {1..600} ; do AgentsToolsCommsCacheOutboxAppend "$rigWs/.local/cache/comms/slack/slack-C1" sp-run - keeper-rig bot chat.postMessage "{}" || exit 1 ; done ) || exit 1

## THE RETESTS that wait, and one that is done.
printf 'id: retest-20261013T110000Z-aaaa\nasked: 2026-10-13T11:00:00Z\nby: rig\n' > "$rigQueue/waiting/retest-20261013T110000Z-aaaa.request"
printf 'id: retest-20261013T113000Z-bbbb\nasked: 2026-10-13T11:30:00Z\nby: rig\n' > "$rigQueue/waiting/retest-20261013T113000Z-bbbb.request"
printf 'id: retest-20261001T100000Z-cccc\nasked: 2026-10-01T10:00:00Z\n' > "$rigQueue/done/retest-20261001T100000Z-cccc.request"

## A SECRET of the workspace, which no row and no message may hold, by its value or by the path of its scope.
rigSecret="xoxb-rig-SECRET-0123456789"
printf 'SLACK_BOT_TOKEN=%s\n' "$rigSecret" > "$rigWs/.local/.agents/keeper-rig.agent.env"
## a full team rig: the mode its installer sets, and a git remote for its team data
printf 'MDAT_WORKSPACE_MODE=team-rig\nTEAM_DATA_GIT_REMOTE=git@rig.invalid:team-data.git\nSPAWN_TIER_NORMAL=claude-native\n' > "$rigWs/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=claude-native\n' > "$rigWs/.local/.agents/preset-claude-native.agent.env"
chmod 770 "$rigWs/.local/.agents" ; chmod 660 "$rigWs/.local/.agents"/*.agent.env

## THE RIG'S OWN PATH: its bin, then the system's own folders. Nothing remote and no git: each would log a call.
for rigOne in curl ssh scp git ; do
	printf '#!/bin/sh\nprintf "%%s %%s\\n" "%s" "$*" >> "%s/forbidden.calls"\nexit 7\n' "$rigOne" "$rigTmp" > "$rigTmp/bin/$rigOne"
done
## The clock answers the tooling's three forms from the rig, month included; any other form is the system's own.
rigNowMonth="$( "$rigRealDate" -u -r "$rigNow" '+%Y-%m' 2> /dev/null || "$rigRealDate" -u -d "@$rigNow" '+%Y-%m' 2> /dev/null )"
[ -n "$rigNowMonth" ] || rigRefuse "the rig's clock gives no month"
printf '#!/bin/sh\ncase "$*" in\n\t"-u +%%Y-%%m") printf "%%s\\n" "%s" ;;\n\t"+%%s %%Y-%%m-%%d") printf "%%s 2026-10-13\\n" "$( cat "%s/now" )" ;;\n\t"+%%s") cat "%s/now" ;;\n\t*) exec "%s" "$@" ;;\nesac\n' "$rigNowMonth" "$rigTmp" "$rigTmp" "$rigRealDate" > "$rigTmp/bin/date"
## The process list, and when the one control thread that lives began.
printf '#!/bin/sh\ncase " $* " in\n\t*" -A "*) cat "%s/ps.list" ;;\n\t*" -p "*) case "$*" in *5151*) printf "5151 S    Tue Oct 13 10:00:00 2026\\n" ;; esac ;;\nesac\nexit 0\n' "$rigTmp" > "$rigTmp/bin/ps"
## The system: which it is and what it says of itself, from the files of the rig.
printf '#!/bin/sh\ncat "%s/sys.uname"\n' "$rigTmp" > "$rigTmp/bin/uname"
printf '#!/bin/sh\ncat "%s/sys.uptime"\n' "$rigTmp" > "$rigTmp/bin/uptime"
printf '#!/bin/sh\ncat "%s/sys.vm_stat"\n' "$rigTmp" > "$rigTmp/bin/vm_stat"
printf '#!/bin/sh\n[ "$1" = "-n" ] || exit 1\nshift\nfor oneName in "$@" ; do\n\t[ -f "%s/sysctl.$oneName" ] || exit 1\n\tcat "%s/sysctl.$oneName"\ndone\n' "$rigTmp" "$rigTmp" > "$rigTmp/bin/sysctl"
## A row for each folder asked, in order: `three` puts workspace, temp and team data on own volumes, `one` all on one.
cat > "$rigTmp/bin/df" <<DF_EOF
#!/bin/sh
printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n'
for oneFolder in "\$@" ; do
	case "\$oneFolder" in -*) continue ;; esac
	if [ "\$( cat "$rigTmp/df.mode" )" = "one" ] ; then printf '/dev/rig1 1100 500 500 50%% /rigvol/one\n' ; continue ; fi
	case "\$oneFolder" in
		*/.local/temp) printf '/dev/rig2 2000 1760 240 88%% /rigvol/two\n' ;;
		*/team-data-root) printf 'rig fs 4000 3840 160 96%% /rigvol/three space\n' ;;
		*) printf '/dev/rig1 1000 500 500 50%% /rigvol/one\n' ;;
	esac
done
DF_EOF
## The size of a folder: 123 blocks of 1024, and each walk logged.
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s/du.calls"\nfor oneName in "$@" ; do lastName="$oneName" ; done\nprintf "123\\t%%s\\n" "$lastName"\n' "$rigTmp" > "$rigTmp/bin/du"
## A vendor CLI present in the path, which the digest of the settings reads usable.
printf '#!/bin/sh\nexit 0\n' > "$rigTmp/bin/claude"
chmod +x "$rigTmp/bin"/*
rigSystem(){ ## darwin or freebsd -- what the stand-ins of the system say
	rm -f "$rigTmp"/sysctl.* "$rigTmp"/sys.*
	case "$1" in
		darwin)
			printf 'Darwin\n' > "$rigTmp/sys.uname"
			printf '12:00  up 1 day,  1:00, 2 users, load averages: 4.00 12.50 25.00\n' > "$rigTmp/sys.uptime"
			printf '10\n' > "$rigTmp/sysctl.hw.ncpu" ; printf '16000000000\n' > "$rigTmp/sysctl.hw.memsize"
			printf '{ sec = %s, usec = 0 } Mon Oct 12 11:00:00 2026\n' "$(( rigNow - 90000 ))" > "$rigTmp/sysctl.kern.boottime"
			printf 'Mach Virtual Memory Statistics: (page size of 16384 bytes)\nPages free:                                1000.\nPages active:                            900000.\nPages inactive:                            2000.\nPages speculative:                          500.\nPages wired down:                         70000.\n' > "$rigTmp/sys.vm_stat"
		;;
		freebsd)
			printf 'FreeBSD\n' > "$rigTmp/sys.uname"
			printf '12:00PM  up 3 days,  1:00, 1 user, load averages: 0.50, 0.25, 0.10\n' > "$rigTmp/sys.uptime"
			printf '4\n' > "$rigTmp/sysctl.hw.ncpu" ; printf '8000000000\n' > "$rigTmp/sysctl.hw.physmem" ; printf '4096\n' > "$rigTmp/sysctl.hw.pagesize"
			printf '500000\n' > "$rigTmp/sysctl.vm.stats.vm.v_free_count" ; printf '250000\n' > "$rigTmp/sysctl.vm.stats.vm.v_inactive_count"
			printf '{ sec = %s, usec = 0 } Mon Oct 12 11:00:00 2026\n' "$(( rigNow - 90000 ))" > "$rigTmp/sysctl.kern.boottime"
		;;
	esac
}
rigSystem darwin
printf 'three\n' > "$rigTmp/df.mode"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigPre=() ; rigRunWs="$rigWs" ; rigRunHome="$rigHome"
rigRun(){ ## tool arguments... -- one dispatcher call from the rig workspace; returns its status; stdout in out, stderr in err
	( cd "$rigRunWs" && env -i HOME="$rigRunHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigRunWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" ${rigPre[@]+"${rigPre[@]}"} \
		bash "$rigTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigTroubles(){ ## -- how many lines of the last stderr are an error or a warning, but for the one every rig of this package gets
	LC_ALL=C grep -E -- 'ERROR|WARNING' "$rigTmp/err" | grep -c -v -F -- 'SystemContext.SetInputSpec' || :
}
rigWhole(){ ## file, text -- how many lines of the file are that text, whole
	grep -c -x -F -- "$2" "$1" 2> /dev/null || :
}
rigLead(){ ## block -- the `lead` row of the last output that names it, TABs as blanks
	awk -F'\t' -v wantBlock="$1" '$1 == "lead" && $2 == wantBlock { gsub( /\t/, " " ) ; print ; }' "$rigTmp/out"
}
rigBlock(){ ## block, file (the last output where not given) -- its `block` row and its figures, TABs as blanks, a `/` after each row
	awk -F'\t' -v wantBlock="$1" '( $1 == "block" || $1 == "figure" ) && $2 == wantBlock { gsub( /\t/, " " ) ; printf "%s/", $0 ; }' "${2:-$rigTmp/out}"
}
rigBlocks(){ ## file (the last output where not given) -- the blocks printed, in their order
	awk -F'\t' '$1 == "block" { printf "%s%s", ( saidCount++ ? " " : "" ), $2 ; }' "${1:-$rigTmp/out}"
}
rigTree(){ ## -- every file of the rig's workspaces, homes and member set but the temp folders, each with the sum of its bytes, and every folder
	( cd "$rigTmp" && { find ws-here ws-bare home home-bare skills -type f ! -path '*/.local/temp/*' ! -path '*/.local/agents/common-options/index' 2> /dev/null | LC_ALL=C sort | while IFS= read -r treeFile ; do printf '%s %s\n' "$treeFile" "$( cksum < "$treeFile" )" ; done ; find ws-here ws-bare home home-bare skills -type d ! -path '*/.local/temp' ! -path '*/.local/agents/common-options' ! -path 'ws-bare/.local/agents' 2> /dev/null | LC_ALL=C sort ; } ) | cksum
}
rigTreeBefore="$( rigTree )"

echo "-- 1. every block, by known stores --"
rigRun "$rigRead" ; rigRc=$?
cp "$rigTmp/out" "$rigTmp/whole" ; cp "$rigTmp/err" "$rigTmp/whole.err"
rigAssert "the read ends rc 0 with no error and no warning, and prints its ten blocks in the declared order" "$rigRc $( rigTroubles ) $( rigBlocks )" "0 0 sessions pending tokens team team-data loop services machine disk testing"
rigAssert "sessions: one runs, one waits on an ask, one is unclosed, and a process left behind a closed record makes none run; one agent works and one waits; a control thread alive and two gone, one of them of a session that ended long ago; one death unanswered; a run stopped on the provider usage limit, with the date it reopens" "$( rigBlock sessions )" \
	"block sessions Sessions_And_Agents 10/figure sessions sessions-running Sessions_Running 1 count - -/figure sessions sessions-waiting Sessions_Waiting 1 count - -/figure sessions sessions-unclosed Sessions_Unclosed 1 count warn -/figure sessions sessions-paused Sessions_Paused 0 count - -/figure sessions agents-working Agents_Working 1 count - 50/figure sessions agents-waiting Agents_Waiting 1 count - 50/figure sessions control-alive Control_Threads_Alive 1 count - -/figure sessions control-gone Control_Threads_Gone 2 count warn -/figure sessions deaths-unanswered Deaths_Unanswered 1 count warn -/figure sessions usage-limit Stopped_On_Provider_Usage_Limit_Reopens 2026-11-01_00:00_UTC - warn -/"
rigAssert "pending: three open, the answered one not counted; one asker gone, the ask of another host not measured; one for the human-owner; the oldest a day old, by its header and not by its text" "$( rigBlock pending )" \
	"block pending Pending_Questions 4/figure pending open Questions_Open 3 count - -/figure pending asker-gone Asker_Is_Gone 1 count warn 33/figure pending human-owner For_The_Human_Owner 1 count - 33/figure pending oldest-age Oldest_Question_Age 86400 seconds - -/"
rigAssert "tokens: the running session, today's finished one, and one session not whole; the sessions that ended long ago are in no total" "$( rigBlock tokens )" \
	"block tokens Session_Tokens 3/figure tokens running Running_Sessions_Tokens 1000 count - -/figure tokens finished-today Finished_Today_Tokens 100 count - -/figure tokens not-whole Sessions_Not_Whole 1 count - -/"
rigAssert "team: three members, the team itself not counted; two can be started, the identity record cannot; two run" "$( rigBlock team )" \
	"block team Team_Members 3/figure team members Members_Known 3 count - -/figure team startable Members_To_Start 2 count - 66/figure team running Members_Running_Now 2 count - 100/"
rigAssert "team data: its root, present, its size from the stand-in, the board by state, a file that is no item not counted, a state of no known name last" "$( rigBlock team-data )" \
	"block team-data Team_Data 8/figure team-data root Team_Data_Root $rigData - - -/figure team-data mode Workspace_Mode team-rig - - -/figure team-data present Team_Data_Present yes - ok -/figure team-data size Team_Data_Size 125952 bytes - -/figure team-data board-running Board_Items_Running 2 count - -/figure team-data board-review Board_Items_Review 1 count - -/figure team-data board-blocked Board_Items_Blocked 0 count - -/figure team-data board-odd-state Board_Items_Odd_State 1 count - -/"
rigAssert "loop: the last outcome of the main loop, its age and its failures" "$( rigBlock loop )" \
	"block loop Main_Loop 3/figure loop main-loop-outcome Main_Loop_Last_Outcome ok - ok -/figure loop main-loop-age Main_Loop_Last_Iteration 60 seconds - -/figure loop main-loop-failures Main_Loop_Consecutive_Failures 0 count ok -/"
rigAssert "machine, by the stand-ins of macOS: a load under the processors ok, over them warn, over twice them bad, each with its true share, past 100 too, its limit and where the two levels begin; the memory in use above its bad threshold; the uptime" "$( rigBlock machine )" \
	"block machine The_Machine 7/figure machine load-1 Load_One_Minute 4.00 - ok 40 10 10 20/figure machine load-5 Load_Five_Minutes 12.50 - warn 125 10 10 20/figure machine load-15 Load_Fifteen_Minutes 25.00 - bad 250 10 10 20/figure machine processors Processors_Online 10 count - -/figure machine memory-used Memory_In_Use 15942656000 bytes bad 100 16000000000 14400000000 15520000000/figure machine memory-free Memory_To_Use 57344000 bytes - -/figure machine uptime Machine_Up_For 90000 seconds - -/"
rigAssert "disk: three volumes, the workspace's ok, its temp folder's above the warn threshold, the team data's above the bad one, its file system and mount named with blanks" "$( rigBlock disk )" \
	"block disk Disk_Space 9/figure disk workspace-size Workspace_Volume_Size 1024000 bytes - -/figure disk workspace-used Workspace_Volume_Used 512000 bytes ok 50 1024000 870400 972800/figure disk workspace-free Workspace_Volume_Free 512000 bytes - -/figure disk temp-size Temp_Folder_Volume_Size 2048000 bytes - -/figure disk temp-used Temp_Folder_Volume_Used 1802240 bytes warn 88 2048000 1740800 1945600/figure disk temp-free Temp_Folder_Volume_Free 245760 bytes - -/figure disk team-data-size Team_Data_Volume_Size 4096000 bytes - -/figure disk team-data-used Team_Data_Volume_Used 3932160 bytes bad 96 4096000 3481600 3891200/figure disk team-data-free Team_Data_Volume_Free 163840 bytes - -/"
rigAssert "testing: two retests wait, the one that is done not counted, and the oldest has waited an hour" "$( rigBlock testing )" \
	"block testing Retest_Queue 2/figure testing waiting Retests_Waiting 2 count - -/figure testing oldest-age Oldest_Retest_Age 3600 seconds - -/"

rigAssert "the Dashboard ends with its submenus that apply: Agents: Tokens, which holds two panels" "$( awk -F'\t' '$1 == "group" { gsub( /\t/, " " ) ; printf "%s/", $0 ; }' "$rigTmp/whole" )" "group tokens Agents:_Tokens 2/"

rigModeFile="$( cat "$rigWs/.local/.agents/magic-team.agent.env" )"
printf 'MDAT_WORKSPACE_MODE=team-rig\n' > "$rigWs/.local/.agents/magic-team.agent.env"
rigRun "$rigRead" loop ; rigRc=$?
rigAssert "a team rig whose team data has no git remote shows its loop plain: no figure of it is judged" "$( rigBlock loop )" \
	"block loop Main_Loop 3/figure loop main-loop-outcome Main_Loop_Last_Outcome ok - - -/figure loop main-loop-age Main_Loop_Last_Iteration 60 seconds - -/figure loop main-loop-failures Main_Loop_Consecutive_Failures 0 count - -/"

rigAssert "services: the schedule thread whose lock names no living process is stopped, bad; the messages reader runs; the messages that wait are a part of their limit" "$( rigBlock services "$rigTmp/whole" )" \
	"block services Services 3/figure services schedule-thread Schedule_Thread stopped - bad -/figure services comms-reader Messages_Reader runs - ok -/figure services comms-outbox Messages_To_Send 600 count warn 60 1000 500 1000/"
printf '%s\nMDAT_SCHEDULE_PLANNED_MAINTENANCE=until %s\nMDAT_SCHEDULE_HOLDING=on\n' "$rigModeFile" "$(( rigNow + 3600 ))" > "$rigWs/.local/.agents/magic-team.agent.env"
rigRun "$rigRead" services ; rigRc=$?
rigAssert "while planned maintenance holds the same figures stand and none is judged; it says how long it lasts, and that starts are held with no end" "$rigRc $( rigTroubles ) $( rigBlock services )" \
	"0 0 block services Services 5/figure services schedule-thread Schedule_Thread stopped - - -/figure services comms-reader Messages_Reader runs - - -/figure services comms-outbox Messages_To_Send 600 count - 60 1000 500 1000/figure services planned-maintenance Planned_Maintenance_Left 3600 seconds - -/figure services starts-held Starts_Held no-end - - -/"
for rigOne in just-agents rig-client ; do
	printf 'MDAT_WORKSPACE_MODE=%s\nTEAM_DATA_GIT_REMOTE=git@rig.invalid:team-data.git\n' "$rigOne" > "$rigWs/.local/.agents/magic-team.agent.env"
	rigRun "$rigRead" loop team-data ; rigRc=$?
	rigAssert "a workspace in the mode $rigOne has no main loop: no loop block, though its team data is there" "$rigRc $( rigBlocks )" "0 team-data"
done
printf '%s\n' "$rigModeFile" > "$rigWs/.local/.agents/magic-team.agent.env"

echo "-- 2. the names --"
rigRun "$rigRead" disk sessions machine ; rigRc=$?
rigAssert "named blocks alone are printed, in the declared order whatever the order given, each as the whole read has it" "$rigRc $( rigBlocks ) $( [ "$( rigBlock sessions )$( rigBlock machine )$( rigBlock disk )" = "$( rigBlock sessions "$rigTmp/whole" )$( rigBlock machine "$rigTmp/whole" )$( rigBlock disk "$rigTmp/whole" )" ] && echo same )" "0 sessions machine disk same"
rigRun "$rigRead" disk no-such-block ; rigRc=$?
rigAssert "a word that is no block refuses the call, rc 1, nothing on stdout, in one line that lists the blocks and does not repeat the word" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( rigWhole "$rigTmp/err" "⛔ ERROR: DistroAgentsTools $rigRead: a word given is none of its blocks -- nothing was printed. Its blocks: sessions, pending, tokens, team, team-data, team-data-git, loop, services, machine, disk, testing" ) $( rigTroubles ) $( grep -c -F -e 'no-such-block' "$rigTmp/err" || : )" "1 0 1 1 0"

echo "-- 2b. a refusal that is no usage limit is flagged too, with its reason (sketch 3.6) --"
( MMDAPP="$rigWs" ; . "$rigPackage/sh-lib/session/AgentsTools.UsageLimit.decl.include" ; AgentsToolsUsageLimitMark sp-today 'openai refused the request -- invalid_request_error: your account is suspended' ) \
	|| rigRefuse "the refusal flag could not be kept in the store of sp-today"
rigRun "$rigRead" sessions ; rigRc=$?
rigAssert "the sessions panel carries a figure for the refusal, naming its reason (blanks as _), and none for a usage limit" "$( rigBlock sessions | LC_ALL=C grep -o -e '/figure sessions provider-refusal [^/]*' -e '/figure sessions usage-limit [^/]*' | LC_ALL=C tr '\n' ' ' )" "/figure sessions provider-refusal Stopped_By_A_Provider_Refusal invalid_request_error:_your_account_is_suspended - warn - "
## the usage limit again, so the later sections read what they always did
( MMDAPP="$rigWs" ; . "$rigPackage/sh-lib/session/AgentsTools.UsageLimit.decl.include" ; AgentsToolsUsageLimitMark sp-today "$( cat "$rigLimitFixture" )" ) || rigRefuse "the usage-limit flag could not be put back"

echo "-- 3. the machine by the stand-ins of FreeBSD, and the volumes on one --"
rigSystem freebsd ; printf 'one\n' > "$rigTmp/df.mode"
rigRun "$rigRead" machine disk ; rigRc=$?
rigAssert "machine, by the stand-ins of FreeBSD: its load averages written with commas, its processors, its memory by pages free and inactive, its uptime" "$rigRc $( rigBlock machine )" \
	"0 block machine The_Machine 7/figure machine load-1 Load_One_Minute 0.50 - ok 13 4 4 8/figure machine load-5 Load_Five_Minutes 0.25 - ok 6 4 4 8/figure machine load-15 Load_Fifteen_Minutes 0.10 - ok 3 4 4 8/figure machine processors Processors_Online 4 count - -/figure machine memory-used Memory_In_Use 4928000000 bytes ok 62 8000000000 7200000000 7760000000/figure machine memory-free Memory_To_Use 3072000000 bytes - -/figure machine uptime Machine_Up_For 90000 seconds - -/"
rigAssert "the three folders on one volume: that volume once, under the workspace; what the system keeps back is of its size and not of its limit" "$( rigBlock disk )" \
	"block disk Disk_Space 3/figure disk workspace-size Workspace_Volume_Size 1126400 bytes - -/figure disk workspace-used Workspace_Volume_Used 512000 bytes ok 50 1024000 870400 972800/figure disk workspace-free Workspace_Volume_Free 512000 bytes - -/"
rm -f "$rigTmp"/sysctl.* "$rigTmp"/sys.vm_stat ; printf 'Plan9\n' > "$rigTmp/sys.uname" ; printf '12:00 up 1 day\n' > "$rigTmp/sys.uptime"
rigRun "$rigRead" machine ; rigRc=$?
rigAssert "a system that gives no answer has no block of the machine: nothing is guessed" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( rigTroubles )" "0 0 0"
rigSystem darwin ; printf 'three\n' > "$rigTmp/df.mode"

echo "-- 4. a host with no team data root, no registry of sessions and no queue --"
rigRunWs="$rigBare" ; rigRunHome="$rigHomeBare"
rigRun "$rigRead" ; rigRc=$?
rigAssert "it prints what it has: the members, the team data, the machine, the volume; no tokens, no loop, no retests; the sessions and the questions stand with no figure" "$rigRc $( rigTroubles ) $( rigBlocks ) $( rigBlock sessions )$( rigBlock pending )" "0 0 sessions pending team team-data services machine disk block sessions Sessions_And_Agents 0/block pending Pending_Questions 0/"
rigAssert "a panel with no figure says in words what stands there later, and where to go" "$( rigLead sessions ) | $( rigLead pending )" "lead sessions @activity No_session_was_read_here_yet._Press_Enter_on_this_line_for_the_list,_or_start_a_routine_from_the_Launchpad. | lead pending @pending Nobody_has_asked_anything_here_yet._A_question_that_waits_for_an_answer_is_counted_here."
rigAssert "a panel with nothing to say without a figure leads on all the same, and one that names no place has no such row" "$( rigLead team ) | $( rigLead team-data ) | $( rigLead machine )" "lead team @team - | lead team-data @teamdata - | "
rigAssert "the team data says where its root would be and that it is not there, bad, with no size and no board" "$( rigBlock team-data )" "block team-data Team_Data 3/figure team-data root Team_Data_Root $rigBare/.local/agents/team-data-root - - -/figure team-data mode Workspace_Mode just-agents - - -/figure team-data present Team_Data_Present no - bad -/"
rigAssert "the members with no figure of who runs, since no session was read; and the folder that is not there has no volume" "$( rigBlock team )|$( grep -c -e 'team-data-size' "$rigTmp/out" || : )" "block team Team_Members 2/figure team members Members_Known 3 count - -/figure team startable Members_To_Start 2 count - 66/|0"
rigAssert "a workspace that started no service says so, and nothing of it is judged but the empty queue" "$( rigBlock services )" "block services Services 3/figure services schedule-thread Schedule_Thread not-started - - -/figure services comms-reader Messages_Reader not-started - - -/figure services comms-outbox Messages_To_Send 0 count ok 0 1000 500 1000/"
rigRunWs="$rigWs" ; rigRunHome="$rigHome"

echo "-- 5. what is kept, by the rig's clock --"
rigAssert "the whole read walked the team data once" "$(( $( wc -l < "$rigTmp/du.calls" ) ))" "1"
mkdir -p "$rigSkills/keeper-new" && printf -- '---\nname: keeper-new\nstatus: active\n---\n' > "$rigSkills/keeper-new/SKILL.md"
printf '%s\n' "$(( rigNow + 599 ))" > "$rigTmp/now"
rigRun "$rigRead" team team-data ; rigRc=$?
rigAssert "within ten minutes the size and the counts of the members are read from what was kept: no walk, and a member set up since is not counted yet" "$rigRc $(( $( wc -l < "$rigTmp/du.calls" ) )) $( awk -F'\t' '$3 == "size" || $3 == "members" { printf "%s=%s ", $3, $5 ; }' "$rigTmp/out" )" "0 1 members=3 size=125952 "
printf '%s\n' "$(( rigNow + 600 ))" > "$rigTmp/now"
rigRun "$rigRead" team team-data ; rigRc=$?
rigAssert "after ten minutes both are read again: one more walk, and the new member is counted" "$rigRc $(( $( wc -l < "$rigTmp/du.calls" ) )) $( awk -F'\t' '$3 == "size" || $3 == "members" || $3 == "startable" { printf "%s=%s ", $3, $5 ; }' "$rigTmp/out" )" "0 2 members=4 startable=3 size=125952 "
rm -rf "$rigSkills/keeper-new"
printf '%s\n' "$rigNow" > "$rigTmp/now"
## `ps-args.txt` beside them is the family's own 10 s process list (AgentsTools.Registries.decl.include), not this read's.
rigAssert "what is kept lies in the temp folder of the workspace: three files (the size of the team data, the counts of the members, that a CLI service is set up), beside the family's own 10 s list of processes, and nothing else is left there" "$( cd "$rigWs/.local/temp" && LC_ALL=C ls | LC_ALL=C grep -v -x -e 'ps-args.txt' | LC_ALL=C tr '\n' ' ' )" "mdat-manager-dashboard.cli-service mdat-manager-dashboard.team-data-size mdat-manager-dashboard.team-members "
chmod 555 "$rigWs/.local/temp" ; rm -f "$rigTmp/du.calls"
printf '%s\n' "$(( rigNow + 5000 ))" > "$rigTmp/now"
rigRun "$rigRead" team-data ; rigRc=$?
rigKeptBad="$( [ -w "$rigWs/.local/temp" ] && echo writable )"
chmod 755 "$rigWs/.local/temp" ; printf '%s\n' "$rigNow" > "$rigTmp/now"
if [ -z "$rigKeptBad" ] ; then
	rigAssert "where the answer cannot be kept the team data is not walked at all, and has no size" "$rigRc $( [ -f "$rigTmp/du.calls" ] && echo walked || echo no-walk ) $( grep -c -e 'Team_Data_Size' "$rigTmp/out" || : ) $( grep -c -e 'Team_Data_Present' "$rigTmp/out" || : )" "0 no-walk 0 1"
else
	printf '  NOTE  whoever runs this check writes into a folder no mode lets it: the read with nowhere to keep its answer is not held here\n'
fi

echo "-- 6. no figure is a secret, and it only reads --"
rigAssert "no row and no message of the whole read holds the value of a setting or the path of a scope" "$( grep -c -F -e "$rigSecret" -e '.agent.env' -e '.local/.agents' "$rigTmp/whole" "$rigTmp/whole.err" | LC_ALL=C tr '\n' ' ' | LC_ALL=C sed -e "s|$rigTmp/||g" )" "whole:0 whole.err:0 "
rm -rf "$rigBare/.local/temp"
rigAssert "every file of the rig but the kept ones is as it was: no registry rebuilt, no record and no store touched" "$( rigTree )" "$rigTreeBefore"
rigAssert "no git command and nothing remote was run" "$( [ -f "$rigTmp/forbidden.calls" ] && cat "$rigTmp/forbidden.calls" || echo none )" "none"

echo "-- 6b. the audit and the vault of the team data, and its git state, named alone --"
mkdir -p "$rigData/audit/2026-10" "$rigData/audit/2026-09"
: > "$rigData/audit/artifact-20261013T1100Z-one.md" ; : > "$rigData/audit/2026-10/transcript-20261012T0900Z-two.md" ; : > "$rigData/audit/2026-09/transcript-20260930T0900Z-three.md"
rigOwnerVaultWrite "fact-one.md" -- '---\ntype: note\n---\n\nfact one\n' ; rigOwnerVaultWrite "fact-two.md" -- '---\ntype: note\n---\n\nfact two\n' ; : > "$rigData/audit/2026-10/session-20261013T0800Z-four.log"
touch -t 202610010000 "$rigData/vault/fact-one.md" "$rigData/vault/fact-two.md"
rigRun "$rigRead" team-data ; rigRc=$?
rigAssert "the audit by its items, those of this month, and the age of its newest by the stamp of its name; the vault by its files" "$( rigBlock team-data | LC_ALL=C tr '/' '\n' | LC_ALL=C grep -e audit -e vault | LC_ALL=C sed 's/vault-newest Vault_Newest_Item [0-9]* /vault-newest Vault_Newest_Item N /' | LC_ALL=C tr '\n' '/' )" "figure team-data audit-items Audit_Items 4 count - -/figure team-data audit-month Audit_Items_This_Month 3 count - -/figure team-data audit-newest Audit_Newest_Item 3600 seconds - -/figure team-data vault-items Vault_Items 2 count - -/figure team-data vault-newest Vault_Newest_Item N seconds - -/"
rigRun "$rigRead" team-data-git ; rigRc=$?
rigAssert "the git state is a block of its own, printed only where it is named: where git says the store is no repository, that alone" "$rigRc $( rigBlock team-data-git )" "0 block team-data-git Team_Data_Git 1/figure team-data-git repository Team_Data_Repository no - - -/"

echo "-- 6c. the submenu Agents: Tokens, and the hosts where no CLI service is set up --"
rigRun "$rigRead" --group tokens ; rigRc=$?
rigAssert "the group prints its own two panels: the longer Session Tokens, and the sessions that took the most, the most first: the one that finished long ago and took the most (5000) is not ranked, nor the one that left a control thread (20); the one not whole ends in +, and each has its share of all that count" "$rigRc $( rigTroubles ) $( rigBlocks ) | $( rigBlock tokens )$( rigBlock top-sessions )" \
	"0 0 tokens top-sessions | block tokens Session_Tokens 7/figure tokens running Running_Sessions_Tokens 1000 count - -/figure tokens running-sessions Running_Sessions_Counted 1 count - -/figure tokens running-average Average_Per_Running_Session 1000 count - -/figure tokens finished-today Finished_Today_Tokens 100 count - -/figure tokens finished-today-sessions Finished_Today_Sessions_Counted 1 count - -/figure tokens finished-today-average Average_Per_Finished_Session 100 count - -/figure tokens not-whole Sessions_Not_Whole 1 count - -/block top-sessions Top_Sessions_By_Tokens 2/figure top-sessions top-1 run-one+ 1000 count - 91/figure top-sessions top-2 s-today 100 count - 9/"
rigRun "$rigRead" --group tokens top-sessions ; rigRc=$?
rigAssert "named in the group, a panel alone" "$rigRc $( rigBlocks )" "0 top-sessions"
for rigOne in 1 2 3 4 5 ; do
	printf 't-more%s s-more%s - %s magic-rig spawn-succeeded 0 sp-more%s - - ws-here 2026-10-13_08:00_+0000 2026-10-13_09:00_+0000 - - -\n' "$rigOne" "$rigOne" "$rigHost" "$rigOne" >> "$rigAgents/spawned-sessions.registry"
	mkdir -p "$rigAgents/sessions/sp-more$rigOne" && printf '0 0 0 %s00\n' "$rigOne" > "$rigAgents/sessions/sp-more$rigOne/tokens"
done
printf 't-long s-long - %s magic-rig spawn-succeeded 0 sp-long - - ws-here 2026-10-13_08:00_+0000 2026-10-13_09:00_+0000 aЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖ - -\n' "$rigHost" >> "$rigAgents/spawned-sessions.registry"
mkdir -p "$rigAgents/sessions/sp-long" && printf '0 0 0 2400\n' > "$rigAgents/sessions/sp-long/tokens"
rigRun "$rigRead" --group tokens top-sessions
rigAssert "past five sessions the others stand as one sum, with their share and how many they are; a long name is cut between two letters" "$( rigBlock top-sessions )" \
	"block top-sessions Top_Sessions_By_Tokens 7/figure top-sessions top-1 aЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖЖ 2400 count - 48/figure top-sessions top-2 run-one+ 1000 count - 20/figure top-sessions top-3 s-more5 500 count - 10/figure top-sessions top-4 s-more4 400 count - 8/figure top-sessions top-5 s-more3 300 count - 6/figure top-sessions rest Other_Sessions_Tokens 400 count - 8/figure top-sessions rest-sessions Other_Sessions_Counted 3 count - -/"
rigRun "$rigRead" --group tokens sessions ; rigRc=$?
rigAssert "a panel of the Dashboard is no panel of the group: refused, rc 1, nothing on stdout, the line lists the panels of the group" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( rigWhole "$rigTmp/err" "⛔ ERROR: DistroAgentsTools $rigRead: a word given is none of its blocks -- nothing was printed. Its blocks: tokens, top-sessions" )" "1 0 1"
rigRun "$rigRead" --group no-such-group ; rigRc=$?
rigAssert "a group the list does not declare is refused, rc 1, nothing on stdout, in one line that lists the groups" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( rigWhole "$rigTmp/err" "⛔ ERROR: DistroAgentsTools $rigRead: the group given is none of its groups -- nothing was printed. Its groups: root, tokens" )" "1 0 1"
rigRun "$rigRead" --group ; rigRc=$?
rigAssert "--group with no group is refused" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( rigWhole "$rigTmp/err" "⛔ ERROR: DistroAgentsTools $rigRead: --group needs a group -- nothing was printed" )" "1 0 1"
## No AI CLI service usable here: no tokens and no submenu; a service setting or a tier's preset names a CLI.
rigSetupFile="$( cat "$rigWs/.local/.agents/magic-team.agent.env" )"
rigNoCli(){ ## the Dashboard and the submenu, read afresh (nothing kept): `<dashboard>|<group>`
	rm -f "$rigWs/.local/temp/mdat-manager-dashboard.cli-service"
	rigRun "$rigRead"
	printf '%s %s %s %s|' "$?" "$( rigTroubles )" "$( rigBlocks )" "$( grep -c '^group' "$rigTmp/out" || : )"
	rigRun "$rigRead" --group tokens
	printf '%s %s %s' "$?" "$(( $( wc -c < "$rigTmp/out" ) ))" "$( rigTroubles )"
}
rigWithoutTokens="0 0 sessions pending team team-data loop services machine disk testing 0"
printf '%s\n' "$rigSetupFile" | LC_ALL=C grep -v -e '^SPAWN_TIER_NORMAL=' > "$rigWs/.local/.agents/magic-team.agent.env"
rigNoCliSaid="$( rigNoCli )"
rigAssert "with no tier named, the Dashboard has no panel of tokens and no submenu for them, and the rest as it was" "${rigNoCliSaid%|*}" "$rigWithoutTokens"
rigAssert "and the group, asked for by its name, prints nothing" "${rigNoCliSaid#*|}" "0 0 0"
printf '%s\n' "$rigSetupFile" > "$rigWs/.local/.agents/magic-team.agent.env"
mv "$rigTmp/bin/claude" "$rigTmp/claude.away"
rigNoCliSaid="$( rigNoCli )"
rigAssert "a CLI service that is set but not usable on this host (a vendor CLI that is not in the path) is none: no panel of tokens, no submenu" "${rigNoCliSaid%|*}" "$rigWithoutTokens"
rigAssert "and the group, asked for by its name, prints nothing" "${rigNoCliSaid#*|}" "0 0 0"
mv "$rigTmp/claude.away" "$rigTmp/bin/claude"
## a tier setting names a preset, and the preset a CLI that is usable: the same as the service setting
printf '%s\n' "$rigSetupFile" | LC_ALL=C grep -v -e '^SPAWN_TIER_NORMAL=' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-tier:high\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=claude-native\n' > "$rigWs/.local/.agents/preset-rig-tier.agent.env"
rigNoCliSaid="$( rigNoCli )"
rigAssert "a tier setting whose preset names a usable CLI sets one up: the panel of tokens and the submenu are there" "${rigNoCliSaid%|*}" "0 0 sessions pending tokens team team-data loop services machine disk testing 1"
rigAssert "and the group prints its two panels" "$( rigBlocks )" "tokens top-sessions"
mv "$rigTmp/bin/claude" "$rigTmp/claude.away"
rigAssert "the same preset where its CLI is not usable here sets none up" "$( rigNoCli | sed 's/|.*//' )" "$rigWithoutTokens"
mv "$rigTmp/claude.away" "$rigTmp/bin/claude"
rm -f "$rigWs/.local/.agents/preset-rig-tier.agent.env"
printf '%s\n' "$rigSetupFile" > "$rigWs/.local/.agents/magic-team.agent.env"
rm -f "$rigWs/.local/temp/mdat-manager-dashboard.cli-service"

echo "-- 7. the caller rule of the family, and its place in it --"
rigPre=( "MDAT_SPAWN_AGENT=keeper-rig" )
rigRun "$rigRead" ; rigRc=$?
rigPre=()
rigAssert "from inside a member's session it is refused, rc 1, nothing on stdout, in the one line of the family" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F -- "a --manager-* operation is the console's own, never run from inside a member's session" "$rigTmp/err" )" "1 0 1"
rigAssert "the family's include has one arm for the dashboard, which names the list of panels of the console and sources the include of the local tools" "$( grep -c -x -e '	--manager-dashboard-\*)' "$rigHere/manager/AgentsTools.Manager.exec.include" || : ) $( grep -c -F -e 'managerConsoleDashboardList="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/dashboard-panels.list"' "$rigHere/manager/AgentsTools.Manager.exec.include" || : ) $( grep -c -F -e '. "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalTools.ManagerDashboard.include"' "$rigHere/manager/AgentsTools.Manager.exec.include" || : )" "1 1 1"
rigRun --manager-dashboard-no-such ; rigRc=$?
rigAssert "an operation its subject does not have is refused by name, rc 1" "$rigRc $( rigWhole "$rigTmp/err" "DistroAgentsTools: ⛔ ERROR: invalid option: --manager-dashboard-no-such" )" "1 1"
rigList="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/dashboard-panels.list"
rigAssert "the panels have one declaration, the list of the console: each reader it names is a function of the include it names, the local tools' where it names none; each submenu's condition is one too" "$( awk -F'\t' '$1 == "panel" { panelCount++ ; } END { print panelCount + 0 ; }' "$rigList" ) $( awk -F'\t' '$1 == "panel" { print $5 "\t" $6 ; }' "$rigList" | while IFS=$'\t' read -r rigReader rigInclude ; do rigFile="$MDLT_ORIGIN/myx/$rigInclude" ; [ "$rigInclude" != "-" ] || rigFile="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalTools.ManagerDashboard.include" ; LC_ALL=C grep -c -e "^$rigReader(){" "$rigFile" || : ; done | LC_ALL=C tr -d '\n' ) $( awk -F'\t' '$1 == "group" { print $4 "\t" $5 ; }' "$rigList" | while IFS=$'\t' read -r rigReader rigInclude ; do LC_ALL=C grep -c -e "^$rigReader(){" "$MDLT_ORIGIN/myx/$rigInclude" || : ; done | LC_ALL=C tr -d '\n' )" "13 1111111111111 1"

echo "-- 8. the help pair --"
rigHelpMd="$rigHere/help/Help.DistroAgentsTools.help.md"
rigEntry(){ ## heading -- that operation's entry in the help.md, from under its heading to the next operation's
	awk -v entryHead="$( printf '\t\t%s' "$1" )" '$0 == entryHead { inEntry = 1 ; next ; } inEntry && /^\t\t--/ { exit ; } inEntry { print ; }' "$rigHelpMd"
}
rigForm(){ ## heading, row kind -- the form line of that row in that entry, its back quotes and its indent taken off
	rigEntry "$1" | sed -n -e 's/^[[:space:]]*`\('"$2"' <.*>]\{0,1\}\)`$/\1/p'
}
rigSyntax="📘 syntax: DistroAgentsTools.fn.sh $rigRead [--group <group>] [<block>...]"
rigAssert "it has its syntax echo, its syntax line and its entry, once each" "$( grep -c -x -F -- "echo \"$rigSyntax\" >&2" "$rigHere/help/Help.DistroAgentsTools.exec.include" || : ) $( grep -c -x -F -- "$rigSyntax" "$rigHelpMd" || : ) $( grep -c -x -F -- "$( printf '\t\t%s' "$rigRead [--group <group>] [<block>...]" )" "$rigHelpMd" || : )" "1 1 1"
rigAssert "the entry gives the forms of its four rows" "$( rigForm "$rigRead [--group <group>] [<block>...]" block ) | $( rigForm "$rigRead [--group <group>] [<block>...]" figure ) | $( rigForm "$rigRead [--group <group>] [<block>...]" group ) | $( rigForm "$rigRead [--group <group>] [<block>...]" lead )" "block <block> <label> <figures> | figure <block> <figure> <label> <value> <unit> <level> <share> [<limit> <warn-from> <bad-from>] | group <group> <label> <panels> | lead <block> <place> <words>"
rigAssert "and every row of the whole read has exactly the fields its form names, those in brackets all or none, each block counting its figures" "$( for rigOne in block figure group lead ; do awk -F'\t' -v wantKind="$rigOne" -v wantForm="$( rigForm "$rigRead [--group <group>] [<block>...]" "$rigOne" )" 'BEGIN { mostFields = split( wantForm, formWords, " " ) ; sub( / \[.*/, "", wantForm ) ; leastFields = split( wantForm, formWords, " " ) ; } $1 == wantKind { rowCount++ ; if ( NF != leastFields && NF != mostFields ) badCount++ ; } END { printf "%s:%s:%s ", wantKind, ( rowCount > 0 ? "rows" : "none" ), badCount + 0 ; }' "$rigTmp/whole" ; done ; awk -F'\t' '$1 == "block" { if ( openBlock != "" && leftFigures != 0 ) badCount++ ; openBlock = $2 ; leftFigures = $4 ; next ; } $1 == "figure" { if ( $2 != openBlock ) badCount++ ; leftFigures-- ; next ; } $1 == "group" || $1 == "lead" { next ; } { badCount++ ; } END { if ( leftFigures != 0 ) badCount++ ; printf "counts:%s", badCount + 0 ; }' "$rigTmp/whole" )" "block:rows:0 figure:rows:0 group:rows:0 lead:rows:0 counts:0"
rigAssert "every unit and every level of the whole read is one the entry names, and every share a whole number or -, past 100 for a load alone" "$( LC_ALL=C awk -F'\t' '$1 == "figure" { if ( $6 != "count" && $6 != "bytes" && $6 != "seconds" && $6 != "-" ) badCount++ ; if ( $7 != "ok" && $7 != "warn" && $7 != "bad" && $7 != "-" ) badCount++ ; if ( $8 != "-" && ( $8 !~ /^[0-9]+$/ || $3 !~ /^load-/ && $8 + 0 > 100 ) ) badCount++ ; } END { print badCount + 0 ; }' "$rigTmp/whole" ) $( for rigWord in count bytes seconds ok warn bad ; do rigEntry "$rigRead [--group <group>] [<block>...]" | grep -c -F -- "\`$rigWord\`" | awk '{ printf "%s", ( $1 > 0 ) ? "y" : "n" ; }' ; done )" "0 yyyyyy"
rigAssert "the entry names each block by its key and its label, and says that it only reads, runs no git command, and what it keeps" "$( for rigOne in "sessions:Sessions And Agents" "pending:Pending Questions" "tokens:Session Tokens" "team:Team Members" "team-data:Team Data" "loop:Main Loop" "services:Services" "machine:The Machine" "disk:Disk Space" "testing:Retest Queue" ; do rigEntry "$rigRead [--group <group>] [<block>...]" | grep -c -F -- "\`${rigOne%%:*}\`, ${rigOne#*:}:" | awk '{ printf "%s", ( $1 == 1 ) ? "y" : "n" ; }' ; done ) $( rigEntry "$rigRead [--group <group>] [<block>...]" | LC_ALL=C tr -s ' \t\n' ' ' | grep -c -F -e 'no git command is run' || : ) $( rigEntry "$rigRead [--group <group>] [<block>...]" | LC_ALL=C tr -s ' \t\n' ' ' | grep -c -F -e 'is kept for ten minutes' || : )" "yyyyyyyyyy 1 1"
rigAssert "the labels of the blocks in the entry are those the read prints" "$( awk -F'\t' '$1 == "block" { gsub( /_/, " ", $3 ) ; printf "%s:%s/", $2, $3 ; }' "$rigTmp/whole" )" "sessions:Sessions And Agents/pending:Pending Questions/tokens:Session Tokens/team:Team Members/team-data:Team Data/loop:Main Loop/services:Services/machine:The Machine/disk:Disk Space/testing:Retest Queue/"
rigRun --help-syntax ; rigRc=$?
rigAssert "--help-syntax prints its line, once" "$rigRc $( grep -c -x -F -- "$rigSyntax" "$rigTmp/err" || : )" "0 1"
[ "$( uname -s 2> /dev/null )" = "Linux" ] || printf '  NOTE  the reader of the machine for Linux reads /proc of the host itself and is not run by this check on a host that is not Linux\n'

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER DASHBOARD CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_DASHBOARD: OK (%d assertions, offline)\n' "$rigPasses"
