#!/usr/bin/env bash
## Behavioural check that a comms operation run from a plain console, on a PATH that holds no `DistroAgentsTools` command,
## reaches its own implementation. The member stubs of the comms includes hand their arm to `DistroAgentsTools`, which is a
## function of the dispatcher and no command outside it, so `--confluence-space-list`, `--jira-board-list`, `--email-check`,
## `--trello-read` and `--google-whoami` would exit 127 with `DistroAgentsTools: command not found`. Held:
##   1. the shape: the rig's console is bare, `DistroAgentsTools` is no command on its PATH, and no wrapper of the rig's supplies one;
##   2. the operations: every comms operation a console names runs past its stub, the run leaves no `command not found` mark,
##      and its status is not 127;
##   3. the implementation ran: each run answers with its own implementation's missing-credential line, so "no mark" is never
##      read off a run that stopped somewhere else;
##   4. the instrument: the mark reader is run on a log with a planted `command not found` line and on a clean one, since a
##      reader that cannot fail is no check;
##   5. the include-level sites, driven with no dispatcher function either, leave no mark;
##   6. the dispatcher's own process: no include calls back into the function;
##   7. one guard an argument: in the arms `--jira-issue-read` and `--jira-sprint-issue-search`, no `shift` carries a
##      missing-argument `{ ... }`, because a shift answers only whether a word remains and such a guard says again what the
##      `[ -n ... ]` test beside it already says. The control is the sibling arm already written that way.
## Offline: a workspace, a member set and a fake curl of the rig's own under this rig's temp directory; no socket is opened,
## and no credential is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"

rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-scripts/DistroAgentsAtlassian.fn.sh" ] || rigRefuse "no package at the origin this workspace resolves: $rigPackage"

. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsConsoleCommsReentryCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}

## The bare console. The rig's bin holds a fake curl alone: no DistroAgentsTools command, and
## no wrapper of any kind beside it.
mkdir -p "$rigTmp/bin" "$rigTmp/ws/.local/.agents" "$rigTmp/data" "$rigTmp/skills/magic-coordinator" "$rigTmp/home"
printf 'rig\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.basic.md"
printf '#!/bin/sh\nprintf "200\\n"\nexit 0\n' > "$rigTmp/bin/curl"
chmod +x "$rigTmp/bin/curl"

rigRun(){ ## tool file, then the arguments -- the console's own run of it
	local rigFile="$1" ; shift
	env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" \
		MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SPAWN_AGENT=magic-coordinator MDAT_WAIT_REMIND=off MDAT_TEAM_DATA_COMMIT_THREAD=off \
		bash "$rigPackage/sh-scripts/$rigFile.fn.sh" "$@" > "$rigTmp/call.out" 2>&1
	printf '%s' "$?"
}
rigMarkCount(){ grep -c -F 'command not found' "$rigTmp/call.out" || : ; }

echo "-- 1. the shape of the console --"
rigAssert "the rig's console has no DistroAgentsTools command on PATH" \
	"$( env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin" bash -c 'command -v DistroAgentsTools || printf none' )" "none"
rigAssert "and no file of the rig's bin stands in for it" "$( LC_ALL=C ls "$rigTmp/bin" )" "curl"

echo "-- 4. the instrument: the mark reader on logs made by hand --"
printf 'x\n/x/sh-lib/atlassian/AgentsTools.MemberCommsConfluence.exec.include: line 14: DistroAgentsTools: command not found\n' > "$rigTmp/log.plagued"
printf 'x\n# page 1: nothing to read\n' > "$rigTmp/log.clean"
rigAssert "the reader counts a planted mark" "$( grep -c -F 'command not found' "$rigTmp/log.plagued" )" 1
rigAssert "and counts nothing on a clean log" "$( grep -c -F 'command not found' "$rigTmp/log.clean" || : )" 0

echo "-- 2 and 3. every comms operation a console names --"
## tool file, operation, the status its implementation answers with, the words of its own line
rigCase(){
	local rigFile="$1" rigOp="$2" rigWantRc="$3" rigWantText="$4"
	shift 4
	local rigRc ; rigRc="$( rigRun "$rigFile" "$rigOp" "$@" )"
	rigAssert "$rigFile $rigOp leaves no command-not-found mark" "$( rigMarkCount )" 0
	rigAssert "$rigFile $rigOp answers as its implementation does, not 127" "$rigRc" "$rigWantRc"
	rigAssert "$rigFile $rigOp reaches its own implementation's line" \
		"$( grep -c -F -- "$rigWantText" "$rigTmp/call.out" )" 1
}
rigCase DistroAgentsAtlassian --confluence-space-list 6 "--confluence-space-list: CONFLUENCE_SITE/CONFLUENCE_USER/CONFLUENCE_API_TOKEN missing"
rigCase DistroAgentsAtlassian --confluence-page-read 6 "--confluence-page-read: CONFLUENCE_SITE/CONFLUENCE_USER/CONFLUENCE_API_TOKEN missing" 12345
rigCase DistroAgentsAtlassian --jira-board-list 6 "--jira-board-list: JIRA_SITE/JIRA_USER/JIRA_API_TOKEN missing"
rigCase DistroAgentsAtlassian --jira-board-read 6 "--jira-board-read: JIRA_SITE/JIRA_USER/JIRA_API_TOKEN missing" 7
rigCase DistroAgentsAtlassian --jira-board-issue-search 6 "--jira-board-issue-search: JIRA_SITE/JIRA_USER/JIRA_API_TOKEN missing" 7
rigCase DistroAgentsAtlassian --jira-issue-read 6 "--jira-issue-read: JIRA_SITE/JIRA_USER/JIRA_API_TOKEN missing" ABC-1
rigCase DistroAgentsAtlassian --jira-sprint-list 6 "--jira-sprint-list: JIRA_SITE/JIRA_USER/JIRA_API_TOKEN missing" 7
rigCase DistroAgentsAtlassian --jira-sprint-issue-search 6 "--jira-sprint-issue-search: JIRA_SITE/JIRA_USER/JIRA_API_TOKEN missing" 7
rigCase DistroAgentsMail --email-check 1 "--email-check: EMAIL_IMAP_HOST/EMAIL_USER/EMAIL_APP_PASSWORD not fully set"
rigCase DistroAgentsMail --email-read 1 "--email-read: EMAIL_IMAP_HOST/EMAIL_USER/EMAIL_APP_PASSWORD not fully set" 5
rigCase DistroAgentsTrello --trello-read 1 "--trello-read: TRELLO_KEY/TRELLO_TOKEN not fully set" abc123
rigCase DistroAgentsGoogle --google-whoami 1 "--google-whoami: GOOGLE_CLIENT_ID/GOOGLE_CLIENT_SECRET/GOOGLE_REFRESH_TOKEN not fully set"

echo "-- 5. the include-level sites, driven with no dispatcher function either --"
## A shell that sources the include and calls the function holding the site. DistroAgentsTools is
## neither a command here nor a function: an include that calls the tool's own function works only
## inside the dispatcher.
rigDrive(){ ## the snippet, its stdout and stderr into call.out, then its status
	env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" \
		MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SPAWN_AGENT=magic-coordinator MDAT_WAIT_REMIND=off MDAT_TEAM_DATA_COMMIT_THREAD=off \
		MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDSC_CMD=probe RIG_SH="$rigPackage/sh-lib" RIG_TMP="$rigTmp" \
		bash -c "$1" > "$rigTmp/call.out" 2>&1
	printf '%s' "$?"
}
mkdir -p "$rigTmp/skills/client-rig" "$rigTmp/temp"
printf 'rig\n' > "$rigTmp/skills/client-rig/client-rig.basic.md"
rigAssert "the measured shell defines no dispatcher function" \
	"$( env -i PATH="$rigTmp/bin:/usr/bin:/bin" bash -c 'type DistroAgentsTools > /dev/null 2>&1 && printf function || printf none' )" "none"

## The client operation is driven the console's own way, through its tool file: the include relies
## on the bare-name gate its caller has loaded, as every include of the family does.
rigRc="$( rigRun AgentDispatcherTools --client-operation-run magic-coordinator --client-comms-trello-check client-rig )"
rigAssert "MagicClient --client-operation-run leaves no command-not-found mark" "$( rigMarkCount )" 0
rigAssert "and it reaches the client stub's own line" \
	"$( grep -c -F 'TRELLO_KEY/TRELLO_TOKEN not fully set' "$rigTmp/call.out" )" 1

rigAssert "MemberWaitChat's scan probe leaves no command-not-found mark" \
	"$( rigDrive 'probe(){ local MDSC_CMD=probe
	. "$RIG_SH/wait/AgentsTools.MemberWaitChat.decl.include" > /dev/null 2>&1
	AgentsToolsMemberWaitChatProbeScan magic-coordinator grooming "$RIG_TMP/temp/p.out" "$RIG_TMP/temp/p.out" ; }
	probe' > /dev/null ; grep -c -F 'command not found' "$rigTmp/call.out" || : )" "0"

rigDrive 'probe(){ local MDSC_CMD=probe ; set -- --intern-op-slack-check-scopes magic-coordinator --scope-source --slack-read --context probe
	. "$RIG_SH/slack/AgentsTools.CommsSlack.decl.include" ; }
	probe' > /dev/null
rigAssert "CommsSlack reads a --scope-source's declaration, rather than finding none" \
	"$( grep -c -F 'returned no scope declaration' "$rigTmp/call.out" || : )" 0

rigDrive 'probe(){ local MDSC_CMD=probe ; set -- --intern-root-harness --non-interactive --routine magic-team.coworking.routine
	. "$RIG_SH/harness/AgentsTools.InternRootHarness.exec.include" ; }
	probe' > /dev/null
rigAssert "InternRootHarness's root pass leaves no command-not-found mark" "$( rigMarkCount )" 0

## The row is `<mark> <first> <family> <alias>`. Read with no override stored, then with one: a
## site that cannot reach the setting's own include answers its default both times.
rigRow(){ rigDrive 'probe(){ local MDSC_CMD=probe ; set -- --get-roster
	. "$RIG_SH/team-data/AgentsTools.Registries.decl.include" ; . "$RIG_SH/team-data/AgentsTools.RegistryTeamMembers.decl.include" ; . "$RIG_SH/team-data/AgentsTools.RegistryMemberNames.decl.include" ; . "$RIG_SH/session/AgentsTools.RegistrySpawnedSessions.decl.include" ; . "$RIG_SH/team-data/AgentsTools.RegistryPendingReplies.decl.include"; . "$RIG_SH/questions/AgentsTools.RegistryPendingRepliesRows.decl.include" > /dev/null 2>&1
	AgentsToolsRegistryMemberNamesRead magic-coordinator ; }
	probe' > /dev/null ; tail -1 "$rigTmp/call.out" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' ; }
rigAssert "Registries answers the default alias when none is stored, and no mark" "$( rigRow ):$( rigMarkCount )" "- - - -:0"
env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" \
	MDAT_SKILLSET_ROOT="$rigTmp/skills" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_TEAM_DATA_COMMIT_THREAD=off \
	bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --agents-config-option magic-coordinator --upsert ALIAS rigalias > /dev/null 2>&1
rigAssert "Registries answers the stored alias once one is set, and no mark" "$( rigRow ):$( rigMarkCount )" "- - - rigalias:0"

echo "-- 6. the dispatcher's own process: no include calls back into the function --"
## A shell that defines the dispatcher function, records every call to it, and then drives the
## include. On a console the call can only fail; here it succeeds and is seen, which is how such a
## call stays invisible to every check that only runs a console.
rigReenter(){ ## the snippet -- how many calls reached the recorded function
	: > "$rigTmp/reentry.log"
	env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" \
		MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SPAWN_AGENT=magic-coordinator MDAT_WAIT_REMIND=off MDAT_TEAM_DATA_COMMIT_THREAD=off \
		MDAT_COMMS_READER=off MDAT_COLLECT_THREAD=off MDSC_CMD=probe RIG_SH="$rigPackage/sh-lib" RIG_TMP="$rigTmp" \
		bash -c "$1" > "$rigTmp/call.out" 2>&1
	LC_ALL=C grep -c . "$rigTmp/reentry.log" || :
}
rigProbeReenter='DistroAgentsTools(){ printf "%s\n" "$*" >> "$RIG_TMP/reentry.log" ; return 0 ; }
	type AgentsToolsBareName > /dev/null 2>&1 || . "$RIG_SH/member/AgentsTools.BareName.decl.include"
	type AgentsToolsMemberWorkspace > /dev/null 2>&1 || . "$RIG_SH/member/AgentsTools.MemberWorkspace.decl.include"
	probe(){ local MDSC_CMD=probe ; set -- --client-operation-run magic-coordinator --client-comms-trello-check client-rig
		. "$RIG_SH/client/AgentsTools.ClientOperationRun.exec.include" ; }
	probe'
rigProbeControl='DistroAgentsTools(){ printf "%s\n" "$*" >> "$RIG_TMP/reentry.log" ; return 0 ; }
	probe(){ local MDSC_CMD=probe ; DistroAgentsTools --context control ; }
	probe'
rigAssert "the dispatcher's own process: a driven include calls the recorded function no time" \
	"$( rigReenter "$rigProbeReenter" )" "0"
rigAssert "control: a probe that does call it is seen, so a quiet result is a result" \
	"$( rigReenter "$rigProbeControl" )" "1"
rigReenter "$rigProbeReenter" > /dev/null
cp "$rigTmp/call.out" "$rigTmp/include-run.out"
rigAssert "and the include reaches the stub itself, its own missing-credential line and no mark" \
	"$( grep -c -F 'TRELLO_KEY/TRELLO_TOKEN not fully set' "$rigTmp/include-run.out" ):$( grep -c -F 'command not found' "$rigTmp/include-run.out" || : )" "1:0"

## One arm's `shift` guards that carry a missing-argument block, counted in the arm's own lines. A guard of that shape says
## again what the `[ -n ... ]` test beside it says, and a shift that answers only whether a word remains cannot tell an empty
## one. Read from the file's text, so an arm that regains the shape is caught before a run.
rigArmShiftGuards(){ ## file, arm name -- how many such guards that arm holds
	awk -v armName="$2" '
		{ lineText = $0 ; sub( /^[ \t]+/, "", lineText ) ; }
		index( lineText, "--" armName ")" ) == 1 { insideFlag = 1 ; next ; }
		insideFlag && lineText ~ /^;;/ { exit ; }
		insideFlag && lineText !~ /^##/ && lineText ~ /shift \|\| \{/ { guardCount++ ; }
		END { print guardCount + 0 ; }
	' "$1"
}

echo "-- 7. one guard an argument, in the two arms --"
## The positive here is the file under test; the control is a sample holding the shape, since a reader that cannot count
## a planted guard would report zero for both and prove nothing.
printf -- '\t\t--intern-op-comms-jira-issue-read)\n\t\t\tshift || { : ; }\n\t\t;;\n' > "$rigTmp/armed.sh"
rigAssert "control: the reader counts a guard of that shape when one is there" "$( rigArmShiftGuards "$rigTmp/armed.sh" intern-op-comms-jira-issue-read )" 1
rigAssert "--jira-issue-read carries no shift guard"  "$( rigArmShiftGuards "$rigPackage/sh-lib/atlassian/AgentsTools.MemberCommsJira.exec.include" intern-op-comms-jira-issue-read )" 0
rigAssert "--jira-sprint-issue-search carries none"   "$( rigArmShiftGuards "$rigPackage/sh-lib/atlassian/AgentsTools.MemberCommsJira.exec.include" intern-op-comms-jira-sprint-issue-search )" 0
rigAssert "and the arm already written that way, the control arm, carries none either" \
	"$( rigArmShiftGuards "$rigPackage/sh-lib/atlassian/AgentsTools.MemberCommsJira.exec.include" intern-op-comms-jira-issue-link-list )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ CONSOLE COMMS REENTRY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'CONSOLE_COMMS_REENTRY: OK (%d assertions, 17 sites, offline)\n' "$rigPassCount"
