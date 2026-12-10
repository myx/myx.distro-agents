#!/usr/bin/env bash
## Behavioural check that a routine step duplicates a vault document to Confluence and creates or links its Jira task: step 10 of `magic-team.investigate.routine.md` (a settled investigation report) is read over the package's own routine, and the two Atlassian operations it names are driven against a fake site.
## Held: the step is found and names the tool, its three operations and the workspace that holds the organisation's identities (a copy naming another operation reads differently); the page created carries the report's own body byte for byte and reads back with its title; the Jira task is created, found by the search and linked to the page (a retry leaves one link); the write operations run only as magic-coordinator, and a missing Confluence identity refuses the page (rc 6) with nothing sent; an internal Atlassian write called as a command of DistroAgentsTools is refused for every caller with a REFUSAL-ID and no site call, while a direct read and the generic call with GET still reach the site; every call stays on a host ending `.invalid`.
## Offline: a fake `curl` first on PATH answers as the Atlassian site and opens no socket; the rig's own team data and workspace sit under this workspace's scratch.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigNeed in "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsAtlassian.fn.sh" "$MDLT_ORIGIN/myx/myx.distro-agents/skillset/magic-team/magic-team/magic-team.investigate.routine.md" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/investigate-publish.curl.stub.py" ; do
	[ -f "$rigNeed" ] || { echo "⛔ ERROR: not at the origin this workspace resolves: $rigNeed -- refusing to report a result" >&2 ; exit 1 ; }
done
command -v python3 > /dev/null 2>&1 || { echo "⛔ ERROR: no python3 on PATH, so the fake site cannot answer -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsInvestigatePublishCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigStepText(){ ## routine file, step number -- that numbered step of `# Steps`, its numbering removed
	LC_ALL=C awk -v wantStep="$2" '
		/^# Steps$/ { inSteps = 1 ; next ; }
		inSteps && /^# / { exit ; }
		inSteps && /^[0-9]+\. / {
			if ( takingStep ) { exit ; }
			stepNumber = $0 ; sub( /\..*/, "", stepNumber )
			if ( stepNumber + 0 == wantStep + 0 ) { takingStep = 1 ; print ; }
			next
		}
		takingStep { print ; }
	' "$1"
}

mkdir -p "$rigTmp/ws/.local/temp" "$rigTmp/ws/.local/.agents" "$rigTmp/home" "$rigTmp/data" "$rigTmp/skills/magic-coordinator" "$rigTmp/skills/magic-tester" "$rigTmp/site" "$rigTmp/bin"
for rigMember in magic-coordinator magic-tester ; do
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
done
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/investigate-publish.curl.stub.py" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || { echo "⛔ ERROR: the fake site fixture could not be put on the rig's PATH -- refusing to report a result" >&2 ; exit 1 ; }
## The read half of the Atlassian front calls `DistroAgentsTools` as a command, so the rig holds one that runs the package's own file.
printf '#!/bin/sh\nexec bash "%s" "$@"\n' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" > "$rigTmp/bin/DistroAgentsTools"
chmod +x "$rigTmp/bin/DistroAgentsTools"
export PATH="$rigTmp/bin:/usr/bin:/bin"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || { echo "⛔ ERROR: the fake site is not first on PATH, so this check would reach a real site -- refusing to report a result" >&2 ; exit 1 ; }

## The identities travel in the environment, which the Atlassian layer reads before any scope; a call that must see none leaves them out (rigWithIdentities empty).
rigCall(){ ## result prefix, caller, tool script name, words... -- returns the call's status; its stdout and stderr land in <result prefix>.out and .err
	( cd "$rigTmp/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_DATA_ROOT="$rigTmp/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT="$2" RIG_TMP="$rigTmp" RIG_STATE="$rigTmp/site" RIG_TOOL="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/$3" \
		${rigWithIdentities:+CONFLUENCE_SITE=confluence-rig.invalid CONFLUENCE_USER=us@rig.invalid CONFLUENCE_API_TOKEN=rig-confluence-token JIRA_SITE=jira-rig.invalid JIRA_USER=us@rig.invalid JIRA_API_TOKEN=rig-jira-token} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$RIG_TOOL" "$@"' rig "${@:4}" ) \
		> "$1.out" 2> "$1.err" < /dev/null
}

rigReportItem="investigation-20261103T0700Z-rig.md" rigMarker="RIG-ANSWER-7788" rigPageTitle="Investigation report: the rig matter"

echo "-- control: step 10 of the routine is found, and it is publish-the-report --"
rigStep="$( rigStepText "$MDLT_ORIGIN/myx/myx.distro-agents/skillset/magic-team/magic-team/magic-team.investigate.routine.md" 10 )"
rigAssert "step 10 is named at all" "$( [ -n "$rigStep" ] && printf found || printf none )" found
rigAssert "step 10 is publish-the-report" "$( printf '%s\n' "$rigStep" | LC_ALL=C sed -n '1s/^[0-9]*\. \*\*\([a-z-]*\)\*\*.*/\1/p' )" publish-the-report

echo "-- it names the tool and the three operations --"
rigAssert "it names DistroAgentsAtlassian" "$( printf '%s\n' "$rigStep" | LC_ALL=C grep -c -- 'DistroAgentsAtlassian' )" 1
rigAssert "it names --confluence-page-create" "$( printf '%s\n' "$rigStep" | LC_ALL=C grep -c -- '--confluence-page-create' )" 1
rigAssert "it names --jira-issue-create" "$( printf '%s\n' "$rigStep" | LC_ALL=C grep -c -- '--jira-issue-create' )" 1
rigAssert "it names --jira-issue-search for the task that already exists" "$( printf '%s\n' "$rigStep" | LC_ALL=C grep -c -- '--jira-issue-search' )" 1

echo "-- and it says where both happen --"
rigAssert "it says both happen in the workspace holding that organisation's identities" \
	"$( printf '%s\n' "$rigStep" | LC_ALL=C grep -c -- "workspace that holds that organisation's identities" )" 1
rigAssert "and it says an absent configuration is recorded rather than retried" \
	"$( printf '%s\n' "$rigStep" | LC_ALL=C grep -c -- 'no Confluence or Jira configured, record that' )" 1

echo "-- control that the reading can fail: a copy whose step 10 names another operation --"
LC_ALL=C sed 's/--confluence-page-create/--confluence-comment-add/' "$MDLT_ORIGIN/myx/myx.distro-agents/skillset/magic-team/magic-team/magic-team.investigate.routine.md" > "$rigTmp/renamed.md" || { echo "⛔ ERROR: the routine could not be copied for its own control -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "the same reading on the copy does not find the page create" \
	"$( rigStepText "$rigTmp/renamed.md" 10 | LC_ALL=C grep -c -- '--confluence-page-create' )" 0

echo "-- the report is a typed vault document, and the page carries its own body --"
rigWithIdentities=yes
printf -- '---\ndocument-contract: vault-item.investigation-report\ntype: investigation\nfrom: magic-tester\ndate: 2026-11-03 09:00 +0200\nstatus: final\n---\n# %s\n\n# Question\n\nDoes the publish land?\n\n# Answer\n\n%s.\n' \
	"$rigPageTitle" "$rigMarker" > "$rigTmp/report.md"
rigCall "$rigTmp/v1" magic-tester DistroAgentsItems.fn.sh --upsert-vault-investigation-report "$rigReportItem" --from-file "$rigTmp/report.md" ; rigRc=$?
rigAssert "the report is written as its own contract's document" "$rigRc:$( [ -f "$rigTmp/data/vault/$rigReportItem" ] && printf stored || printf missing )" "0:stored"
rigCall "$rigTmp/v2" magic-tester DistroAgentsItems.fn.sh --get-vault-item "$rigReportItem"
LC_ALL=C awk '$0 == "---" { if ( ++frontCount == 2 ) takingBody = 1 ; next ; } takingBody { print ; }' "$rigTmp/data/vault/$rigReportItem" > "$rigTmp/report-body"
rigAssert "and reads back holding its answer" "$( LC_ALL=C grep -c -F -- "$rigMarker" "$rigTmp/report-body" )" 1
rigCall "$rigTmp/p1" magic-coordinator DistroAgentsAtlassian.fn.sh --confluence-page-create --space TEAM --title "$rigPageTitle" --body-storage-from-file "$rigTmp/report-body" ; rigRc=$?
rigAssert "the page is created" "$rigRc" 0
rigCall "$rigTmp/p2" magic-coordinator DistroAgentsAtlassian.fn.sh --confluence-page-read 1001
## The page body travels through the tooling's own command substitution, which takes the trailing newlines off, so both sides are read with them off.
rigAssert "the page's body is the report document's body" \
	"$( [ "$( < "$rigTmp/p2.out" )" = "$( < "$rigTmp/report-body" )" ] && printf same || printf differs )" same
rigAssert "control: a body with one word changed does not read as the same" \
	"$( [ "$( LC_ALL=C sed 's/RIG-ANSWER-7788/RIG-ANSWER-0000/' "$rigTmp/p2.out" )" = "$( < "$rigTmp/report-body" )" ] && printf same || printf differs )" differs

echo "-- the page reads back with the report's title --"
rigAssert "its title is the report's own" "$( LC_ALL=C sed -n 's/^# page 1001: title=\(.*\) version=.*$/\1/p' "$rigTmp/p2.err" )" "$rigPageTitle"

echo "-- the Jira task is created for that report, and reads back --"
rigCall "$rigTmp/j1" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-create --project RIG --issuetype Task --summary "$rigPageTitle" ; rigRc=$?
rigAssert "the task is created" "$rigRc:$( LC_ALL=C grep -c -F -- 'RIG-' "$rigTmp/j1.out" )" "0:1"
rigIssueKey="$( LC_ALL=C sed -n 's/.*"key": "\(RIG-[0-9]*\)".*/\1/p' "$rigTmp/j1.out" )"
rigCall "$rigTmp/j2" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-read "$rigIssueKey" --format raw
rigAssert "it reads back with the report's summary" "$( LC_ALL=C grep -c -F -- "$rigPageTitle" "$rigTmp/j2.out" )" 1

echo "-- where the task already exists, the search the step names finds it --"
rigCall "$rigTmp/j3" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-search 'project = RIG ORDER BY updated DESC' ; rigRc=$?
rigAssert "the search ran" "$rigRc" 0
rigAssert "and names the task already filed" "$( LC_ALL=C grep -c -F -- 'RIG-9' "$rigTmp/j3.out" )" 1

echo "-- every member reads: a tester's search runs, the other reads pass the gate, and a delete stays the coordinator's --"
rigCall "$rigTmp/r1" magic-tester DistroAgentsAtlassian.fn.sh --jira-issue-search 'project = RIG ORDER BY updated DESC' ; rigRc=$?
rigAssert "a tester's issue search runs, and finds the task" "$rigRc:$( LC_ALL=C grep -c -F -- 'RIG-9' "$rigTmp/r1.out" )" 0:1
rigCall "$rigTmp/r2" magic-tester DistroAgentsAtlassian.fn.sh --jira-comment-read "$rigIssueKey"
rigCall "$rigTmp/r3" magic-tester DistroAgentsAtlassian.fn.sh --confluence-page-search 'type = page'
rigCall "$rigTmp/r4" magic-tester DistroAgentsAtlassian.fn.sh --confluence-comment-read 12345
rigAssert "the other three reads pass both gates for a tester" \
	"$( LC_ALL=C grep -c -e "magic-coordinator's only" -e 'runs only as magic-coordinator' "$rigTmp/r2.err" "$rigTmp/r3.err" "$rigTmp/r4.err" | LC_ALL=C awk -F: '{ hitCount += $2 ; } END { print hitCount + 0 ; }' )" 0
rigCall "$rigTmp/r5" magic-tester DistroAgentsAtlassian.fn.sh --jira-issue-delete "$rigIssueKey" ; rigRc=$?
rigAssert "a tester's delete is still refused" "$( [ "$rigRc" != 0 ] && printf refused || printf allowed ):$( LC_ALL=C grep -c -i 'DELETE' "$rigTmp/site/calls" )" refused:0

echo "-- control: the write operations run only as the coordinator --"
rigCall "$rigTmp/w1" magic-tester DistroAgentsAtlassian.fn.sh --confluence-page-create --space TEAM --title 'Investigation report: not mine' --body-storage '<p>x</p>' ; rigRc=$?
rigAssert "a tester's page create is refused" "$( [ "$rigRc" != 0 ] && printf refused || printf allowed )" refused
rigCall "$rigTmp/w2" magic-tester DistroAgentsAtlassian.fn.sh --jira-issue-create --project RIG --issuetype Task --summary 'not mine' ; rigRc=$?
rigAssert "a tester's task create is refused" "$( [ "$rigRc" != 0 ] && printf refused || printf allowed )" refused
rigAssert "and each refusal names the member whose write it is" \
	"$( LC_ALL=C grep -c -e "is magic-coordinator's only" "$rigTmp/w1.err" "$rigTmp/w2.err" | LC_ALL=C awk -F: '{ hitCount += $2 ; } END { print hitCount + 0 ; }' )" 2

echo "-- control: with no Confluence identity the page is refused and nothing is sent --"
rigCallsBefore="$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )"
rigWithIdentities=""
rigCall "$rigTmp/n1" magic-coordinator DistroAgentsAtlassian.fn.sh --confluence-page-create --space TEAM --title 'Investigation report: no identity' --body-storage '<p>x</p>' ; rigRc=$?
rigAssert "the call is refused with the missing-setting code" "$rigRc" 6
rigAssert "and no request was made" "$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )" "$rigCallsBefore"
rigAssert "the refusal names the three settings it needs" "$( LC_ALL=C grep -c -- 'CONFLUENCE_SITE/CONFLUENCE_USER/CONFLUENCE_API_TOKEN missing' "$rigTmp/n1.err" )" 1

echo "-- nothing left the rig --"
rigAssert "every call the fake site logged stayed on a host ending .invalid" "$( LC_ALL=C awk '$1 !~ /\.invalid$/ { foreignCount++ ; } END { print foreignCount + 0 ; }' "$rigTmp/site/calls" )" 0
rigAssert "the fake site answered calls, so the sweep above had something to see" "$( [ "$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )" -ge 5 ] && printf yes || printf no )" yes

echo "-- the task found links to the page, and the read operation prints that link --"
rigWithIdentities=yes
rigPageUrl="https://confluence-rig.invalid/wiki/spaces/TEAM/pages/1001"
rigLinks(){ ## issue key -- the rows --jira-issue-link-list prints for it, its header row left off, or nothing; returns the call's status
	local linksRc=0
	rigCall "$rigTmp/links" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-list "$1" || linksRc=$?
	[ "$linksRc" -ne 0 ] || LC_ALL=C sed 1d "$rigTmp/links.out"
	return "$linksRc"
}
rigAssert "control: before the link, the read operation answers and prints no row for the task" "$( rigLinks RIG-9 ; printf '%s' "$?" )" "0"
rigAssert "and its answer names the three columns a link is given" "$( LC_ALL=C sed -n 1p "$rigTmp/links.out" )" "$( printf 'LINK_ID\tURL\tTITLE' )"
rigAssert "and states whether the list is complete" "$( LC_ALL=C grep -c -F -- 'more: unknown' "$rigTmp/links.err" )" 1
rigCall "$rigTmp/l1" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-page RIG-9 --url "$rigPageUrl" --title "$rigPageTitle" ; rigRc=$?
rigAssert "the link is made" "$rigRc" 0
rigAssert "the read operation prints the page's address and title on that task" "$( rigLinks RIG-9 )" "$( printf '1\t%s\t%s' "$rigPageUrl" "$rigPageTitle" )"
rigCall "$rigTmp/l2" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-page RIG-9 --url "$rigPageUrl" --title "$rigPageTitle" ; rigRc=$?
rigAssert "a retry leaves one link" "$rigRc:$( rigLinks RIG-9 | LC_ALL=C awk 'END { print NR ; }' )" "0:1"
rigCall "$rigTmp/l3" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-page "$rigIssueKey" --url "$rigPageUrl" --title 'A "quoted" title' ; rigRc=$?
rigAssert "a title with quotes reaches the site whole" "$rigRc:$( rigLinks "$rigIssueKey" )" "0:$( printf '2\t%s\t%s' "$rigPageUrl" 'A "quoted" title' )"
rigCall "$rigTmp/l4" magic-tester DistroAgentsAtlassian.fn.sh --jira-issue-link-page RIG-9 --url "$rigPageUrl" --title 'not mine' ; rigRc=$?
rigAssert "another member's link is refused" "$( [ "$rigRc" != 0 ] && printf refused || printf allowed )" refused
rigAssert "and names the member whose write it is" "$( LC_ALL=C grep -c -e "is magic-coordinator's only" "$rigTmp/l4.err" )" 1
rigCall "$rigTmp/l4b" magic-tester DistroAgentsAtlassian.fn.sh --jira-issue-link-list RIG-9 ; rigRc=$?
rigAssert "the read itself is every member's, so a tester reads the same link" "$rigRc:$( LC_ALL=C sed 1d "$rigTmp/l4b.out" )" "0:$( printf '1\t%s\t%s' "$rigPageUrl" "$rigPageTitle" )"
rigCallsBefore="$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )"
rigCall "$rigTmp/l5" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-page RIG-9 --title 'no address' ; rigRc=$?
rigAssert "a link with no address is refused, by that operation's own syntax line" "$( [ "$rigRc" != 0 ] && printf refused || printf allowed ):$( LC_ALL=C grep -c -- '--url <page-url>' "$rigTmp/l5.err" )" "refused:1"
rigCall "$rigTmp/l6" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-page RIG-9 --url 'not-an-address' --title 'bad address' ; rigRc=$?
rigAssert "an address that is not https is refused, and says so" "$( [ "$rigRc" != 0 ] && printf refused || printf allowed ):$( LC_ALL=C grep -c -- 'not an https address' "$rigTmp/l6.err" )" "refused:1"
rigAssert "and none of those three reached the site" "$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )" "$rigCallsBefore"
rigCall "$rigTmp/l7" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-page RIG-404 --url "$rigPageUrl" --title 'no such task' ; rigRc=$?
rigAssert "a task the site does not hold is refused, and stores nothing" "$( [ "$rigRc" != 0 ] && printf refused || printf allowed )" refused
rigCall "$rigTmp/l8" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-list RIG-404 ; rigRc=$?
rigAssert "and the read of that task is refused as not found, with no row" "$rigRc:$( LC_ALL=C sed 1d "$rigTmp/l8.out" )" "8:"
rigCall "$rigTmp/l9" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-list ; rigRc=$?
rigAssert "a read with no issue key is refused, by that operation's own syntax line" "$( [ "$rigRc" != 0 ] && printf refused || printf allowed ):$( LC_ALL=C grep -c -- '--jira-issue-link-list: syntax is' "$rigTmp/l9.err" )" "refused:1"
rigCall "$rigTmp/l10" magic-coordinator DistroAgentsAtlassian.fn.sh --jira-issue-link-list RIG-ODD ; rigRc=$?
rigAssert "an answer that is no array of links is UNKNOWN with 3, never an issue holding none" \
	"$rigRc:$( LC_ALL=C grep -c -F 'are UNKNOWN, not empty' "$rigTmp/l10.err" ):$( LC_ALL=C grep -c . "$rigTmp/l10.out" )" "3:1:0"
rigAssert "every call stayed on a host ending .invalid" "$( LC_ALL=C awk '$1 !~ /\.invalid$/ { foreignCount++ ; } END { print foreignCount + 0 ; }' "$rigTmp/site/calls" )" 0

echo "-- an internal write as a command is refused for every caller, and a direct read still runs --"
mkdir -p "$rigTmp/skills/magic-developer" && printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/magic-developer/magic-developer.basic.md"
rigDirectWrite(){ ## words... -- once with no acting member, once as magic-developer: refused, a REFUSAL-ID, no site call
	local directAs directBefore directRc
	for directAs in "" magic-developer ; do
		directBefore="$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )"
		rigCall "$rigTmp/d" "$directAs" DistroAgentsTools.fn.sh "$@" ; directRc=$?
		rigAssert "$1 as ${directAs:-no acting member}: refused, with a REFUSAL-ID, and no site call" \
			"$directRc:$( LC_ALL=C grep -c -- 'REFUSAL-ID: refusal-' "$rigTmp/d.err" ):$(( $( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" ) - directBefore ))" "1:1:0"
	done
}
rigDirectWrite --intern-op-atlassian-confluence-space-create --member magic-coordinator --key RIGX --name Rig
rigDirectWrite --intern-op-atlassian-confluence-page-create --member magic-coordinator --space-id 1 --title 'direct' --body-storage '<p>x</p>'
rigDirectWrite --intern-op-atlassian-confluence-page-update --member magic-coordinator --page-id 1001 --version 2 --title 'direct' --status current --body-storage '<p>x</p>'
rigDirectWrite --intern-op-atlassian-confluence-comment-add --member magic-coordinator --page-id 1001 --body-storage '<p>x</p>'
rigDirectWrite --intern-op-atlassian-confluence-page-delete --member magic-coordinator --page-id 1001
rigDirectWrite --intern-op-atlassian-confluence-page-move --member magic-coordinator --page-id 1001 --parent-id 1002
rigDirectWrite --intern-op-atlassian-jira-issue-create --member magic-coordinator --project RIG --issuetype Task --summary 'direct'
rigDirectWrite --intern-op-atlassian-jira-issue-update --member magic-coordinator --issue-key RIG-9 --fields-json '{"summary":"direct"}'
rigDirectWrite --intern-op-atlassian-jira-issue-transition --member magic-coordinator --issue-key RIG-9 --to-status Done
rigDirectWrite --intern-op-atlassian-jira-comment-add --member magic-coordinator --issue-key RIG-9 --body-adf '{"type":"doc","version":1,"content":[]}'
rigDirectWrite --intern-op-atlassian-jira-issue-link-page --member magic-coordinator --issue-key RIG-9 --url "$rigPageUrl" --title 'direct'
rigDirectWrite --intern-op-atlassian-jira-issue-delete --member magic-coordinator --issue-key RIG-9
rigDirectWrite --intern-op-atlassian-jira-project-delete --member magic-coordinator --project-key RIG
rigDirectWrite --intern-op-atlassian-call --member magic-coordinator --product jira --path /rest/api/3/issue/RIG-9 --method DELETE
rigCallsBefore="$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )"
rigCall "$rigTmp/d" magic-developer DistroAgentsTools.fn.sh --intern-op-atlassian-jira-issue-search --member magic-developer --jql 'project = RIG'
rigAssert "control: a direct read as a command still reaches the site" "$( [ "$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )" -gt "$rigCallsBefore" ] && printf reached || printf none )" reached
rigCallsBefore="$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )"
rigCall "$rigTmp/d" magic-developer DistroAgentsTools.fn.sh --intern-op-atlassian-call --member magic-developer --product jira --path /rest/api/3/issue/RIG-9 --method GET
rigAssert "control: the generic call with GET still reaches the site" "$( [ "$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/site/calls" )" -gt "$rigCallsBefore" ] && printf reached || printf none )" reached
rigAssert "every call stayed on a host ending .invalid" "$( LC_ALL=C awk '$1 !~ /\.invalid$/ { foreignCount++ ; } END { print foreignCount + 0 ; }' "$rigTmp/site/calls" )" 0

if [ "$rigFails" -ne 0 ] ; then
	printf '⛔ INVESTIGATE PUBLISH CHECK FAILED: %s of %s assertion(s)\n' "$rigFails" "$(( rigPasses + rigFails ))" ; exit 1
fi
printf 'INVESTIGATE_PUBLISH: OK (%s assertions, offline)\n' "$rigPasses"
