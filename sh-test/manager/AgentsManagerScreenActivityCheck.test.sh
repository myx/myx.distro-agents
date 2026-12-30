#!/usr/bin/env bash
## Behavioural check on the `Magic-Team (Agents)` root and its Activity section of the console app, run through the screen's own code (sh-lib/manager/LocalManagerScreen.py)
## on the stand-in terminal and dispatcher of check-fixtures/manager-screen.*: the root order, the lists of sessions and agents, a participant's Summary, CheckList, Transcript and Permissions, a member's own tree, Member Settings.
## Offline: no operation of the real tooling is called.
set -u
## The runner gives every test a team rig as the default workspace mode (AgentsRunTests.sh); a run by hand takes the same default, so the result is the same either way.
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigFixtures="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures"
rigDriver="$rigFixtures/manager-screen.driver.py"
rigTools="$rigFixtures/manager-screen.tools.stub.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigDriver" ] || rigRefuse "the driver of the screen tests is missing: $rigDriver"
[ -f "$rigTools" ] || rigRefuse "the stand-in for the dispatcher is missing: $rigTools"
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenActivityCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRow(){ ## the fields of one row, joined by TAB
	local rowText="$1" ; shift
	while [ $# -gt 0 ] ; do rowText="$rowText"$'\t'"$1" ; shift ; done
	printf '%s\n' "$rowText"
}
rigSessionOne=11111111-0000-4000-8000-000000000001 ; rigSessionTwo=22222222-0000-4000-8000-000000000002 ; rigSessionThree=33333333-0000-4000-8000-000000000003
rigSessionFour=44444444-0000-4000-8000-000000000004 ; rigSessionFive=55555555-0000-4000-8000-000000000005
rigAgentOne=a1a1a1a1-0000-4000-8000-0000000000a1 ; rigAgentTwo=a2a2a2a2-0000-4000-8000-0000000000a2
rigAgentThree=b1b1b1b1-0000-4000-8000-0000000000b1 ; rigAgentFour=b2b2b2b2-0000-4000-8000-0000000000b2
rigAgentFive=d1d1d1d1-0000-4000-8000-0000000000d1 ; rigAgentSix=e1e1e1e1-0000-4000-8000-0000000000e1
rigFixtureDir="$rigTmp/fixture" ; mkdir -p "$rigFixtureDir"
## Five sessions, newest first, with their tokens as the list gives them: a named running one (agents waiting, working, ended), an unnamed waiting one (a run not counted in), a finished lone run, one of another host, an unclosed lone run.
{
	rigRow session "$rigSessionOne" daily_of_Monday running 2026-10-12_16:57_+0300 - 3 running=2,finished=1 - - alive 1500000 - - - active
	rigRow run "$rigSessionOne" "$rigAgentOne" magic-coordinator spawn-started running waiting 2026-10-12_16:57_+0300 - rig-host ws-rig waiting
	rigRow run "$rigSessionOne" "$rigAgentTwo" magic-tester spawn-started running thinking 2026-10-12_17:05_+0300 - rig-host ws-rig working
	rigRow run "$rigSessionOne" - keeper-myx spawn-succeeded no-spawn-id finished 2026-10-12_17:06_+0300 2026-10-12_18:00_+0300 rig-host ws-rig -
	rigRow session "$rigSessionTwo" - waiting 2026-10-12_09:00_+0300 - 2 finished=2 - - none 40000+ - - - active
	rigRow run "$rigSessionTwo" "$rigAgentThree" magic-librarian spawn-succeeded no-process finished 2026-10-12_09:00_+0300 2026-10-12_09:30_+0300 rig-host ws-rig -
	rigRow run "$rigSessionTwo" "$rigAgentFour" magic-developer spawn-failed no-process finished 2026-10-12_09:10_+0300 2026-10-12_09:20_+0300 rig-host ws-rig -
	rigRow session "$rigSessionThree" - finished 2026-10-11_14:28_+0300 2026-10-11_14:51_+0300 1 finished=1 - - none 9000000 - - - closed
	rigRow run "$rigSessionThree" "$rigSessionThree" magic-devops spawn-succeeded no-process finished 2026-10-11_14:28_+0300 2026-10-11_14:51_+0300 rig-host ws-rig -
	rigRow session "$rigSessionFour" far_away unknown-foreign 2026-10-10_08:00_+0300 - 1 unknown-foreign=1 - - none - - - - closed
	rigRow run "$rigSessionFour" "$rigAgentFive" keeper-sou spawn-started unknown-foreign unknown-foreign 2026-10-10_08:00_+0300 - other-host ws-rig -
	rigRow session "$rigSessionFive" - unclosed 2026-09-30_10:34_+0300 - 1 unclosed=1 - - none 500 - - - active
	rigRow run "$rigSessionFive" "$rigAgentSix" keeper-app spawn-started no-process unclosed 2026-09-30_10:34_+0300 - rig-host ws-rig -
	rigRow counters 1 0 1 1 3 0.42
} > "$rigFixtureDir/rows.--manager-session-list"
## The read of the run that sits in a Wait on an ask since 21:00 UTC, an hour and a half before the time of the rig: the run, its store and its check list.
{
	rigRow run "$rigSessionOne" "$rigAgentOne" magic-coordinator spawn-started running waiting 2026-10-12_16:57_+0300 - rig-host ws-rig waiting
	rigRow store "$rigAgentOne" store claude 10 20 30 40 - - 2026-10-12T21:00:00Z wait-going-idle ask-7-of-keeper-myx - - -
	rigRow checklist "$rigSessionOne" magic-coordinator '- [x] the first thing is done'
	rigRow checklist "$rigSessionOne" magic-coordinator '- [ ] the second thing is not'
} > "$rigFixtureDir/rows.--manager-session-read"
## The transcript of that run, a log line, and the feed.
{
	rigRow source "$rigAgentOne" magic-coordinator transcript /rig/transcript.jsonl
	rigRow log "$rigAgentOne" magic-coordinator 'the_raw_line_one'
	rigRow feed 2026-10-12T21:00:00Z "$rigAgentOne" magic-coordinator tool - 'the_feed_line_one'
} > "$rigFixtureDir/rows.--manager-session-transcript-read"
printf '# Check list\n\n- [x] the first thing is done\n- [ ] the second thing is not\n' > "$rigFixtureDir/rows.--manager-session-checklist-read"
## One member whole: its sessions and runs, its grants (a session that runs, a session that has finished, a standing one) and the digest of its scope.
{
	rigRow member magic-coordinator - - - - - here here active - 
	rigRow session "$rigSessionOne" daily_of_Monday running 2026-10-12_16:57_+0300 - 1 running=1 - - - '' - - - active
	rigRow run "$rigSessionOne" "$rigAgentOne" magic-coordinator spawn-started running waiting 2026-10-12_16:57_+0300 - rig-host ws-rig waiting
	rigRow grant standing read /rig/ws_rig/docs docs:. standing_by_owner none
	rigRow grant session read /rig/ws_rig/a - "ref-1_by_magic-coordinator" "until_session_${rigSessionOne}_ends"
	rigRow grant session write /rig/ws_rig/b - "ref-2_by_magic-coordinator" "until_session_${rigSessionThree}_ends"
	rigRow grant session read /rig/ws_rig/c - "ref-3_by_magic-coordinator" "until_session_${rigSessionTwo}_ends"
} > "$rigFixtureDir/rows.--manager-team-member-read"
rigRow member magic-coordinator - - - - - here here active - > "$rigFixtureDir/rows.--manager-team-member-list"
## The grants that apply to that member in the first session: the standing one, one of the session, one of a session that has finished.
{
	rigRow standing read /rig/ws_rig/docs docs:. "standing by owner" none
	rigRow session read /rig/ws_rig/a - "ref-1 by magic-coordinator" "until session ${rigSessionOne} ends"
	rigRow session write /rig/ws_rig/b - "ref-2 by magic-coordinator" "until session ${rigSessionThree} ends"
} > "$rigFixtureDir/rows.--list-permissions --member magic-coordinator --session-id ${rigSessionOne}"
{
	rigRow subject scopes 2
	rigRow line scopes magic-coordinator EMAIL_USER set coordinator@rig.example Email_User 'The_address_it_writes_from.' yes text user default - /rig/user.env settings
	rigRow line scopes magic-coordinator SLACK_BOT_TOKEN secret-set - Slack_bot_token - 'no:set_at_deployment' - - - - - configuration
	rigRow line scopes magic-tester OTHER_KEY set elsewhere - - 'no:x' - - - - - settings
} > "$rigFixtureDir/rows.--manager-config-digest"
rigRow counters 0 0 0 0 0 0.42 > "$rigFixtureDir/rows"
## A fresh rig for one case: a copy of the fixtures, no call noted yet.
rigCase(){ ## name
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	cp "$rigFixtureDir"/* "$MANAGER_SCREEN_RIG/"
	: > "$MANAGER_SCREEN_RIG/calls"
	: > "$MANAGER_SCREEN_RIG/words"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
}
rigScript(){ ## the commands of the driver on standard input, after the ones that name the stand-in, the time and the size; what it printed is kept in rigOut
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize 120 40\n' "$rigTools" ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ ## name -- the value of the first `<name>=` line
	printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p
}
rigCalled(){ ## the arguments of a start -- how many times the stand-in was started with exactly those
	grep -c -x -F -- "$1" "$MANAGER_SCREEN_RIG/calls" || :
}
rigPaneHolds(){ ## tag, text -- how many lines of the left pane of that screen hold the text
	printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1|//p" | sed -e 's/^│/ /' -e 's/^║/ /' -e 's/│.*$//' -e 's/║.*$//' | grep -c -F -- "$2" || :
}

echo "-- 1. Magic-Team (Agents) is a root: after the Dashboard and Pending Questions, which is second --"
rigCase roots
rigScript <<'RIGSCRIPT'
at
rowids roots
at @magic-team
turn
rowids team
cells row1 3 85 119
cells row2 4 85 119
cells gap 5 85 119
cells row3 6 85 119
table list:pending --read-pending-reply --team-member magic-coordinator --any-owner
at @pending
wait list 30
rowids pend
RIGSCRIPT
rigAssert "the roots, in order: the Dashboard, Pending Questions second, Magic-Team (Agents), and none of Sessions, Team Members, Team Data" \
	"$( rigVal roots )" "dashboard pending magic-team places consoles workspace machine settings configuration features manuals"
rigAssert "Magic-Team (Agents) holds Activity, Launchpad, Team Members and Routines, and Team Data, Contacts, Planning and Schedule, disabled where the team data is not there" \
	"$( rigVal team )" ".. activity launch team teamdata contacts rigclients products outside search tools routines planning schedule"
rigAssert "each shows by its name, and a spacer stands under Launchpad, setting it apart from the members" "[$( rigVal row1 )][$( rigVal row2 )][$( rigVal gap | sed 's/ *$//' )][$( rigVal row3 )]" "[ Activity                        ►][ Launchpad                       ►][][ Team Members                    ►]"
rigAssert "Pending Questions at the root reads the questions, and Magic-Team holds no copy of it" \
	"$( rigCalled "--read-pending-reply --team-member magic-coordinator --any-owner" ) $( printf '%s\n' "$( rigVal team )" | LC_ALL=C tr ' ' '\n' | grep -c -x -- 'pending' )" "1 0"

echo "-- 2. Activity: the lists; Launchpad stands above, under Magic-Team; its left pane is the table of the sessions --"
rigCase activity
rigScript <<'RIGSCRIPT'
at @activity
wait sessions 30
rowids act
cells row2 3 85 119
cells row3 4 85 119
cells row4 5 85 119
cells row5 6 85 119
cells row6 7 85 119
cells row7 8 85 119
cells row8 9 85 119
cells head 2 1 83
RIGSCRIPT
rigAssert "Active Sessions, Closed Sessions, Top Tokens, Active Agents, Waiting Agents, Failed Agents, Closed Agents, and no Launchpad of its own" \
	"$( rigVal act )" ".. active-sessions closed-sessions top-tokens active-agents waiting-agents failed-agents closed-agents"
rigAssert "they show by those names" "[$( rigVal row2 )][$( rigVal row3 )][$( rigVal row4 )][$( rigVal row5 )][$( rigVal row6 )][$( rigVal row7 )][$( rigVal row8 )]" \
	"[ Active Sessions                 ►][ Closed Sessions                 ►][ Top Tokens                      ►][ Active Agents                   ►][ Waiting Agents                  ►][ Failed Agents                   ►][ Closed Agents                   ►]"
rigAssert "the left pane on Activity is the table every root draws: its subsections and what each holds, and no session of any of them" "$( printf '%s' "$( rigVal head )" | sed 's/  */ /g' )" " FOLDER WHAT"

echo "-- 3. the lists of sessions --"
rigCase sessions
rigScript <<'RIGSCRIPT'
at @activity active-sessions
wait sessions 30
rowids active
cells head 2 1 83
cells r1 3 85 119
cells r2 4 85 119
cells r3 5 85 119
cells r4 6 85 119
keys DOWN
show sel
at @activity closed-sessions
rowids closed
at @activity top-tokens
rowids top
RIGSCRIPT
rigAssert "Active Sessions are those that are not closed: the running one, the waiting one, the one of another host and the one whose record is open, in the order of the list" \
	"$( rigVal active )" ".. $rigSessionOne $rigSessionTwo $rigSessionFour $rigSessionFive"
rigAssert "Closed Sessions are the finished ones" "$( rigVal closed )" ".. $rigSessionThree"
rigAssert "Top Tokens are the sessions whose tokens are known, the ones that ate most first; the one with no figure is left out, one counted with a + keeps its number" \
	"$( rigVal top )" ".. $rigSessionThree $rigSessionOne $rigSessionTwo $rigSessionFive"
rigAssert "one read of the list of the sessions makes them all" "$( rigCalled --manager-session-active-list )" "1"
rigAssert "a session shows by its name and its state, with its tokens at the end" "[$( rigVal r1 )][$( rigVal r2 )][$( rigVal r3 )][$( rigVal r4 )]" \
	"[ daily of Monday  running   1.5M ►][ 22222222-0000-4… waiting   40K+ ►][ far away unknown-foreign      - ►][ keeper-app 555… unclosed    500 ►]"
rigAssert "the left pane shows the table of that list: its sessions only" "[$( rigVal head )]" "[ SESSION             STATE AGE AGENTS TOKENS MEMBERS          WORKSPACE MACHINE]"
rigAssert "the pane names no keys of the row in a line of its own: the status line has them" "$( rigPaneHolds sel 'keys:' ) $( rigPaneHolds sel ' k Kill' )" "0 1"

echo "-- 4. the lists of agents --"
rigCase agents
rigScript <<'RIGSCRIPT'
at @activity active-agents
wait sessions 30
rowids active
cells head 2 1 83
cells r1 3 85 119
cells r2 4 85 119
at @activity waiting-agents
rowids waiting
at @activity closed-agents
rowids closed
RIGSCRIPT
rigBoth="" ; rigActiveIds=" $( rigVal active ) "
for rigOne in $( rigVal waiting ) ; do
	if [ "$rigOne" != ".." ] && [ "${rigActiveIds#*" $rigOne "}" != "$rigActiveIds" ] ; then rigBoth="$rigBoth $rigOne" ; fi
done
rigAssert "Active Agents are the runs that work, not the one that waits; the lists of Active and Waiting Agents share no run" "$( rigVal active ) /$rigBoth" ".. $rigAgentTwo $rigAgentFive $rigAgentSix /"
rigAssert "Waiting Agents are the ones that sit in a Wait" "$( rigVal waiting )" ".. $rigAgentOne"
rigAssert "Closed Agents are the ones whose run is finished, one with no id of its own by the session it is in and its place there" \
	"$( rigVal closed )" ".. -$rigSessionOne.2 $rigAgentThree $rigAgentFour $rigSessionThree"
rigAssert "an agent shows by its member and the session it works in, with its state" "[$( rigVal r1 )][$( rigVal r2 )]" \
	"[ magic-tester  daily o… thinking ►][ keeper-sou  fa… unknown-foreign ►]"
rigAssert "the left pane shows the table of the agents of that list" "[$( rigVal head )]" "[ AGENT         STATE            SESSION              AGE]"

echo "-- 5. diving into a session: its participants, each with a Summary; one in a Wait says what it waits on, and for how long --"
rigCase participants
rigScript <<RIGSCRIPT
at @activity active-sessions
wait sessions 30
callsreset
keys DOWN ENTER
get in
rowids ids
keys DOWN
advance 0.3
turn
waitinfo 5
show a1
RIGSCRIPT
rigAssert "Enter on a session lists its agents, and stays in the tree of Activity" "$( rigVal in.path ) | $( rigVal ids )" "magic-team/activity/active-sessions/$rigSessionOne | .. $rigAgentOne $rigAgentTwo -2"
rigAssert "the Summary of the one that waits says what it waits on and for how long" "$( rigPaneHolds a1 'waits on   ask-7-of-keeper-myx for 5h' )" "1"
rigAssert "and it holds its own CheckList, as the session Summary holds the lists of its members" "$( rigPaneHolds a1 'CheckList' ) $( rigPaneHolds a1 'the first thing is done' ) $( rigPaneHolds a1 'the second thing is not' )" "1 1 1"
rigAssert "the read of that agent asks for that one run" "$( rigCalled "--manager-session-read --session-id $rigAgentOne --run" )" "1"
rigAssert "the agent and the session have their Summary alone: the keys of the modes are not in the status line" "$( rigPaneHolds a1 ' l Log' ) $( rigPaneHolds a1 ' k Kill' )" "0 1"

echo "-- 6. a participant is a folder of CheckList, Transcript, Permissions --"
rigCase folder
rigScript <<RIGSCRIPT
at @activity active-sessions $rigSessionOne $rigAgentOne
turn
rowids items
cells i1 3 85 119
cells i2 4 85 119
cells i3 5 85 119
keys DOWN
advance 0.3
turn
waittext 5
show chk
at @activity active-agents $rigAgentOne
advance 0.3
turn
rowids items2
at @team magic-coordinator sessions $rigSessionOne $rigAgentOne
turn
rowids items3
get memberFolder
RIGSCRIPT
rigAssert "it holds CheckList, Transcript and Permissions" "$( rigVal items )" ".. checklist.md transcript permissions"
rigAssert "which show by those names, the last a folder" "[$( rigVal i1 )][$( rigVal i2 )][$( rigVal i3 )]" "[ CheckList][ Transcript][ Permissions                     ►]"
rigAssert "the same folder is under an agent of a list of agents, and under a session of a member" "$( rigVal items2 ) | $( rigVal items3 )" ".. checklist.md transcript permissions | .. checklist.md transcript permissions"
## The level of that folder is the member folder `MEMBER_FOLDERS` declares (Roots.py): the participant under a member's session stands at the same depth, under that folder's own id.
rigAssert "the folder under a member's session stands under the member folder MEMBER_FOLDERS declares" \
	"$( rigVal memberFolder.path )" "magic-team/team/magic-coordinator/sessions/$rigSessionOne/$rigAgentOne"
rigAssert "CheckList asks for the check list of that member in that session" "$( rigCalled "--manager-session-checklist-read --session-id $rigSessionOne magic-coordinator" )" "1"
rigAssert "and shows it as Markdown: the text of its heading and its items, without the marks that write them" "$( rigPaneHolds chk 'Check list' ) $( rigPaneHolds chk '[x] the first thing is done' ) $( rigPaneHolds chk '# Check list' )" "1 1 0"
## One member of that session kept no check list: the pane says so in the member's own name, not `no data`.
rigCase kept none
: > "$MANAGER_SCREEN_RIG/rows.--manager-session-checklist-read --session-id $rigSessionOne magic-tester"
rigScript <<RIGSCRIPT
at @activity active-sessions $rigSessionOne $rigAgentTwo
advance 0.3
turn
waitrows 2 5
keys DOWN
advance 0.3
turn
waittext 5
show none
at @activity active-sessions $rigSessionOne $rigAgentOne
advance 0.3
turn
keys DOWN
advance 0.3
turn
waittext 5
show kept
RIGSCRIPT
rigAssert "a participant who kept no check list says so in the member's own name, and not as `no data`" "$( rigPaneHolds none 'magic-tester has no checklist in this session.' ) $( rigPaneHolds none 'no data' )" "1 0"
rigAssert "guard: a participant who kept one shows its items, and no such sentence" "$( rigPaneHolds kept 'the first thing is done' ) $( rigPaneHolds kept 'has no checklist' )" "1 0"

echo "-- 7. Transcript is the log and the raw log, switchable from the Summary --"
rigCase transcript
rigScript <<RIGSCRIPT
at @activity active-sessions $rigSessionOne $rigAgentOne
turn
turn
waitrows 4 5
keys DOWN DOWN
advance 0.3
waitinfo 5
turn
border t1 1 0 84
show s1
keys l
waitlines 5
wait feed 30
border t2 1 0 84
show s2
keys g
wait feed 30
border t3 1 0 84
show s3
keys b
wait view 30
border t4 1 0 84
RIGSCRIPT
rigAssert "Transcript opens at the Summary of the participant, with the waiting it shows, and the status line offers the log and the raw log" \
	"$( rigVal t1 ) $( rigPaneHolds s1 'waits on' ) $( rigPaneHolds s1 ' l Log' ) $( rigPaneHolds s1 ' g Raw log' )" "Transcript [summary] [wrap] 1 1 1"
rigAssert "l shows the log, the feed of that run, and the status line offers the Summary" "$( rigVal t2 ) $( rigPaneHolds s2 'the_feed_line_one' ) $( rigPaneHolds s2 ' b Summary' )" "Transcript [log] [wrap] 1 1"
rigAssert "g shows the raw log, which asks for the lines of the session log besides" "$( rigVal t3 ) $( rigCalled "--manager-session-transcript-read --session-id $rigAgentOne --run --log" )" "Transcript [raw] [wrap] 1"
rigAssert "b is back at the Summary" "$( rigVal t4 )" "Transcript [summary] [wrap]"
rigAssert "the feed of the run is asked for by the run alone" "$( rigCalled "--manager-session-transcript-read --session-id $rigAgentOne --run" )" "1"

echo "-- 8. Permissions of a participant: the member's grants, a session grant shows the status of its session --"
rigCase permissions
rigScript <<RIGSCRIPT
at @activity active-sessions $rigSessionOne $rigAgentOne permissions
wait list 30
turn
rowids perm
show pp
RIGSCRIPT
rigAssert "the grants of the member stand under a heading for each kind, as they are read" "$( rigVal perm )" ".. kind:standing 0 kind:session 1 2"
rigAssert "a grant of a session shows the status of that session, active or finished, and not the condition; a standing one shows what it showed" \
	"$( rigPaneHolds pp '/rig/ws_rig/a  read    ref-1 by magic-coordinator  active' ) $( rigPaneHolds pp '/rig/ws_rig/b  write   ref-2 by magic-coordinator  finished' ) $( rigPaneHolds pp 'until session' ) $( rigPaneHolds pp 'docs:.         read    standing by owner           none' ) $( rigPaneHolds pp '/rig/ws_rig/c' )" "1 1 0 1 0"
rigAssert "the grants are those that apply to the member of that participant in its session, not all it holds: asked for that session once, never for the member alone, and the whole read of the member is not made for it" "$( rigCalled "--list-permissions --member magic-coordinator --session-id $rigSessionOne" ) $( rigCalled "--list-permissions --member magic-coordinator" ) $( rigCalled "--manager-team-member-read --full magic-coordinator" )" "1 0 0"
rigCase memberpermissions
rigScript <<RIGSCRIPT
at @team magic-coordinator permissions
wait list 30
turn
show mp
RIGSCRIPT
rigAssert "the Permissions of the member show the same, and the grant it holds in another session besides, which the participant's do not" "$( rigPaneHolds mp '/rig/ws_rig/a  read    ref-1 by magic-coordinator  active' ) $( rigPaneHolds mp '/rig/ws_rig/b  write   ref-2 by magic-coordinator  finished' ) $( rigPaneHolds mp 'until session' ) $( rigPaneHolds mp '/rig/ws_rig/c  read    ref-3 by magic-coordinator  active' )" "1 1 0 1"

echo "-- 9. Team Members: a session of a member opens in the tree of the member, and a member holds Member Settings before Member Help --"
rigCase member
rigScript <<RIGSCRIPT
at @team
wait list 30
get tg
rowids team
at @team magic-coordinator
turn
rowids member
at @team magic-coordinator sessions
wait list 30
keys DOWN ENTER
get ses
rowids sesids
at @team magic-coordinator settings
wait list 30
turn
rowids setids
show st
keys DOWN ENTER
get dlg
RIGSCRIPT
rigAssert "Team Members stands under Magic-Team (Agents), and lists the members" "$( rigVal tg.path ) | $( rigVal team )" "magic-team/team | .. magic-coordinator"
rigAssert "a member holds its folders, Member Settings before Member Help" "$( rigVal member )" ".. permissions files sessions settings help"
rigAssert "Enter on a session of a member stays in the tree of the member, and lists the agents of that session" "$( rigVal ses.path ) | $( rigVal sesids )" "magic-team/team/magic-coordinator/sessions/$rigSessionOne | .. $rigAgentOne"
rigAssert "Member Settings lists the lines of the scope of that member, and none of another" "$( rigVal setids )" ".. EMAIL_USER SLACK_BOT_TOKEN"
rigAssert "as a table of the settings, a credential only as configured" "$( rigPaneHolds st 'Email User       coordinator@rig.example  default  EMAIL_USER' ) $( rigPaneHolds st 'Slack bot token  configured' )" "1 1"
rigAssert "Enter on a line opens the form of that setting, on its value" "$( rigVal dlg.dialog ) | $( rigVal dlg.dialogTitle )" "setting-text:words|coordinator@rig.example | Email User"

echo "-- 9b. Member Settings: every setting is changed with Enter, the ones the digest does not change by the scope that holds them --"
rigCase memberedit
{
	rigRow subject scopes 4
	rigRow line scopes magic-coordinator TEAM_DATA_GIT_REMOTE set git@rig.example:board.git Team_Data_Git_Remote 'The_clone_URL.' 'no:set_at_deployment' - - - - - configuration
	rigRow line scopes magic-coordinator ROOT_HARNESS_VERBOSITY set none Root_Harness_Verbosity 'Whether_the_root_harness_reports.' 'no:set_at_deployment' - - - - - configuration
	rigRow line scopes magic-coordinator TEAM_DATA_ROOT set /rig/ws/team-data Team_Data_Root 'The_folder.' 'no:set_at_deployment' - - - - - configuration
	rigRow line scopes magic-coordinator SLACK_BOT_TOKEN secret-set 'xoxb-1************' Slack_Bot_Token 'The_token.' 'no:set_at_deployment' - - - - - configuration
	rigRow subject control 1 Session_Control
	rigRow line control channel ROOT_HARNESS_VERBOSITY set none Root_Harness_Verbosity 'Whether_the_root_harness_reports.' yes choice workspace default 'none=Printback,track=Tooling_Thread,full=Team_Thread' /rig/ws/.local/.agents/magic-team.agent.env settings
} > "$MANAGER_SCREEN_RIG/rows.--manager-config-digest"
printf 'git@rig.example:board.git\n' > "$MANAGER_SCREEN_RIG/rows.--manager-scope-reveal agents:magic-coordinator TEAM_DATA_GIT_REMOTE"
printf 'none\n' > "$MANAGER_SCREEN_RIG/rows.--manager-scope-reveal agents:magic-coordinator ROOT_HARNESS_VERBOSITY"
printf '/rig/ws/team-data\n' > "$MANAGER_SCREEN_RIG/rows.--manager-scope-reveal agents:magic-coordinator TEAM_DATA_ROOT"
rigScript <<'RIGSCRIPT'
at @team magic-coordinator settings
wait list 30
turn
rowids setids
cells mrow1 3 85 119
cells mrow2 4 85 119
cells mrow3 5 85 119
cells mrow4 6 85 119
keys DOWN
advance 0.3
turn
get plainSel
keys ENTER
advance 0.3
turn
get plain
wait plan 30
advance 0.3
turn
get plainLoaded
keys BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE b o a r d
advance 0.3
turn
get plainTyped
keys ENTER
advance 0.3
turn
wait action 30
turn 2
get plainSaved
keys DOWN ENTER
advance 0.3
turn
get enum
show enum
keys DOWN SPACE
advance 0.3
turn
get enumPicked
keys ENTER
advance 0.3
turn
wait action 30
turn 2
get enumSaved
keys DOWN ENTER
advance 0.3
turn
get path
wait plan 30
advance 0.3
turn
get pathLoaded
keys ESC
keys DOWN ENTER
advance 0.3
turn
get cred
RIGSCRIPT

rigAssert "every line of the scope of a member is a row that Enter opens, the plain, the enum and the path ones, whatever the digest says of changing it" "$( rigVal setids ) [$( rigVal mrow1 )][$( rigVal mrow2 )][$( rigVal mrow3 )][$( rigVal mrow4 )]" ".. TEAM_DATA_GIT_REMOTE ROOT_HARNESS_VERBOSITY TEAM_DATA_ROOT SLACK_BOT_TOKEN [ TEAM_DATA_GIT_REMOTE...][ ROOT_HARNESS_VERBOSITY...][ TEAM_DATA_ROOT...][ SLACK_BOT_TOKEN...]"
rigAssert "Enter on a plain one opens its form, its value read whole, typed over, and saved in the scope of the member by the operation of the scope, the value on the standard input alone" "$( rigVal plain.dialog ) / $( rigVal plainLoaded.dialog ) / $( rigVal plainTyped.dialog ) / $( rigCalled '--manager-scope-set agents:magic-coordinator TEAM_DATA_GIT_REMOTE' ) [$( rigVal plainSaved.dialog )] $( grep -c -F -- 'board' "$MANAGER_SCREEN_RIG/calls" || : )" "scope-edit:words| / scope-edit:words|git@rig.example:board.git / scope-edit:words|board / 1 [] 0"
rigAssert "Enter on an enum one opens the form of a choice on the value it holds, with the values the digest declares for the key, and saves the one chosen in that scope" "$( rigVal enum.dialog ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^enum|' | grep -c -F -e ' Printback' ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^enum|' | grep -c -F -e 'Tooling Thread' ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^enum|' | grep -c -F -e 'Team Thread' ) / $( rigVal enumPicked.dialog ) / $( rigCalled '--manager-scope-set agents:magic-coordinator ROOT_HARNESS_VERBOSITY' ) [$( rigVal enumSaved.dialog )] [$( LC_ALL=C tr -d '\n' < "$MANAGER_SCREEN_RIG/stdin.--manager-scope-set" 2> /dev/null )]" "setting:choice|none 1 1 1 / setting:choice|track / 1 [] [boardtrack]"
rigAssert "Enter on a path one opens the form of a text with its value read whole" "$( rigVal path.dialog ) / $( rigVal pathLoaded.dialog )" "scope-edit:words| / scope-edit:words|/rig/ws/team-data"
rigAssert "Enter on a credential of the scope opens the form of a credential, its one form in the field, with Reveal, as in Scope Settings" "$( rigVal cred.dialog )" "scope-credential:words|xoxb-1************"

echo "-- 10. the key that takes all or only the active is not offered on the lists made whole of the one read; it stays where it has something to take --"
rigCase unfiltered
rigScript <<'RIGSCRIPT'
at @activity closed-sessions
turn
cells stClosed 39 0 120
at @activity active-agents
turn
cells stAgents 39 0 120
at @activity active-sessions
turn
keys m RIGHT RIGHT
advance 0.3
turn
show viewmenu
keys ESC
at @team
advance 0.3
turn
cells stTeam 39 0 120
keys m RIGHT RIGHT
advance 0.3
turn
show viewmenuTeam
RIGSCRIPT
rigAssert "not in the status line of Closed Sessions or of the agents, not in the menu View of Active Sessions; in the status line of the members" \
	"$( printf '%s' "$( rigVal stClosed )" | grep -c -F ' a Active' ) $( printf '%s' "$( rigVal stAgents )" | grep -c -F ' a Active' ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^viewmenu|' | grep -c -F 'All or active' || : ) $( printf '%s' "$( rigVal stTeam )" | grep -c -F ' a Active' ) $( printf '%s\n' "$rigOut" | LC_ALL=C grep '^viewmenuTeam|' | grep -c -F 'All or active' || : )" "0 0 0 1 1"

echo
if [ "$rigFailCount" -gt 0 ] ; then
	echo "⛔ MANAGER SCREEN ACTIVITY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)"
	exit 1
fi
echo "✅ MANAGER SCREEN ACTIVITY CHECK: all $rigPassCount assertions hold"
exit 0
