#!/usr/bin/env bash
## Behavioural check that the report tools' posts are filled from the report template in the
## state a spawned run meets, and that a fill which cannot fill says what is missing
## (task-20261206T083000Z, statements "The token a RECHECK line issues fills the template",
## "the handback is posted", and "A fill that fails names what is missing, never an empty
## line"). Held:
##   1. a handback of a routine whose frontmatter says `handback-recheck: yes` is turned back,
##      naming the value recheck_confirmed must carry, and nothing is posted
##   2. the same handback, carrying that value, is filled and posted, and the posted body
##      carries its outcome text
##   3. a served PushNotification of severity info raised by a spawned run is filled and
##      posted, and the posted body carries its headline
##   4. the defect itself as a property of the harness: no name is both guarded on in the ask
##      include and stubbed by the harness, which is the pair that re-enters its own name
##   5. function level: a fill asked through the harness's own lazy stub, where one still stands,
##      returns a body
##   6. function level, both directions: a composer that fails is not reported as success and
##      leaves its reason on the fill's error line, and a composer that exits 0 is a success
## Red: with AgentsHarnessAskPost both guarded on and stubbed, the fill re-enters its own name
## until the process dies. Measured on live at 2026-12-06 13:20 +0200: 6 of 13 assertions
## failed. Rows 2 and 3 reported a fill failure and no body on the wire, row 4 named
## `AgentsHarnessAskPost` as the guarded-and-stubbed pair, and row 5's fill ended 139 with no
## body. All 13 pass on the repaired tree at 13:14 +0200.
## Its sibling, AgentsHarnessHandbackRecheckCheck, is the second witness of rows 1 and 2.
## Offline: a rig workspace, a Slack-shaped fake curl first on PATH, a skillset and a spawn
## record of this rig's own; nothing is posted and no socket is opened.
## Guards: sh-lib/harness/AgentsUniversalHarness.sh sh-lib/harness/AgentsHarnessReports.include sh-lib/harness/AgentsHarnessAsk.include
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"

rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigHarness="$rigPackage/sh-lib/harness/AgentsUniversalHarness.sh"
rigReports="$rigPackage/sh-lib/harness/AgentsHarnessReports.include"
rigAsk="$rigPackage/sh-lib/harness/AgentsHarnessAsk.include"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigTest="$rigPackage/sh-test"
rigMember="rig-helper"
rigThread="CSESS001:1700000002.000202"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## Every subject the check reads is opened here, so a subject that is absent refuses loudly
## instead of reading as a clean result.
for rigFile in "$rigHarness" "$rigReports" "$rigAsk" "$rigTool" \
	"$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTest/check-fixtures/rig-temp.include.sh" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done

. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
export MDLT_ORIGIN
rigTmp="$( rigTempDir AgentsHarnessReportFillCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigSkills="$rigTmp/skills" rigHome="$rigTmp/home" rigBin="$rigTmp/bin"
rigScen="$rigTmp/scenario" rigScenPush="$rigTmp/scenario-push" rigFillDir="$rigTmp/fill"
rigOutcome="rig handback outcome marker-$$-$( date +%s )"
rigHeadline="rig push headline marker-$$-$( date +%s )"
mkdir -p "$rigSkills/$rigMember/reference" "$rigSkills/magic-coordinator" \
	"$rigWs/.local/.agents" "$rigWs/.local/agents/spawned/child-folder" "$rigHome/.agents/magic-team" \
	"$rigBin" "$rigScen" "$rigScenPush" "$rigFillDir" || rigRefuse "could not make the rig at $rigTmp"

## The skillset of the rig: the member that hands back, whose routine asks for the recheck and
## names the reference its rejection quotes, and the coordinator a post may route to.
printf 'rig-helper\n' > "$rigSkills/$rigMember/$rigMember.basic.md" || rigRefuse "could not write the rig skillset"
printf 'magic-coordinator\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
printf -- '---\ntype: routine\nhandback-recheck: yes\nreferences: %s/reference/rig-rules.md\n---\n# rig recheck routine\n' "$rigMember" \
	> "$rigSkills/$rigMember/$rigMember.recheck.routine.md" || rigRefuse "could not write the rig routine"
printf '# rig rules\n' > "$rigSkills/$rigMember/reference/rig-rules.md"
printf '%s\t%s\n' "$rigMember" "$rigSkills/$rigMember" "magic-coordinator" "$rigSkills/magic-coordinator" \
	> "$rigHome/.agents/magic-team/members.registry" || rigRefuse "could not write the rig member registry"
printf '%s\n' 'magic-coordinator 🐭 Magic Vane dispatchr' "$rigMember 🔬 Vera Sharpe bugsniff" \
	> "$rigWs/.local/agents/team-members-names.registry"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' \
	> "$rigWs/.local/.agents/magic-team.agent.env"

cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigBin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/harness-ask-check.curl.stub.sh"
chmod +x "$rigBin/curl"
printf '#!/bin/sh\nshift\nexec "$@"\n' > "$rigBin/timeout"
chmod +x "$rigBin/timeout"
PATH="$rigBin:/usr/bin:/bin"
export PATH
[ "$( command -v curl )" = "$rigBin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would post for real"

## The run's own record: its routine asks for the recheck, its thread is the rig's, and it
## reports to the coordinator, so a delivered post goes to that thread through the fake curl
## and no dismissal keeps the run alive for a verdict.
printf -- '---\nspawn-id: rig-child-id\nparent-spawn-id: none\nsession-thread: %s\nowner: %s\nroutine: %s\nreports-to: magic-coordinator\n---\n' \
	"$rigThread" "$rigMember" "$rigMember.recheck.routine.md" > "$rigWs/.local/agents/spawned/child-folder/rig-child-id.spawn.md" \
	|| rigRefuse "could not write the rig spawn record"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## ---- 1 and 2: the handback, through the real tool ----
## MDAT_SPAWN_CALLER_WAITS is what a delivered handback needs here: without it the run parks
## after handing back with a sleeper behind it, and the slot keeper fails the whole check for
## leaked processes although every assertion passed.
rigCall(){ ## the extra JSON fields
	rm -f "$rigScen"/post.* 2>/dev/null || :
	( cd "$rigWs" && printf '{"outcome":"%s"%s}' "$rigOutcome" "${1:-}" | \
		env -u MDAT_DATA_ROOT -u MDAT_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT \
		RIG_SCENARIO="$rigScen" RIG_CURL_LOG="$rigScen/curl.log" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SESSION_THREAD="$rigThread" \
		MDAT_SPAWN_SESSION_ID=rig-child-id MDAT_SPAWN_AGENT="$rigMember" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDAT_SPAWN_CALLER_WAITS=true HOME="$rigHome" \
		timeout 120 bash "$rigHarness" --intern-tool SubagentHandback > "$rigScen/tool.out" 2> "$rigScen/tool.err" )
}
rigTurnedBack(){ LC_ALL=C grep -c '^RECHECK: ' "$rigScen/tool.out" 2>/dev/null ; }
rigSentinel(){ LC_ALL=C sed -n 's/.*recheck_confirmed set to \([A-Za-z0-9-]*\).*/\1/p' "$rigScen/tool.out" 2>/dev/null | sed -n 1p ; }
rigPosts(){ LC_ALL=C ls "$rigScen"/post.* 2>/dev/null | LC_ALL=C awk 'END { print NR + 0 ; }' ; }
rigFillFails(){ LC_ALL=C grep -c 'could not be filled from its template' "$rigScen/tool.out" 2>/dev/null ; }

echo "-- 1. a handback of a routine that asks for the recheck is turned back --"
rigCall ''
rigAssert "the handback is turned back" "$( rigTurnedBack )" "1"
rigValue="$( rigSentinel )"
rigAssert "it names the value recheck_confirmed must carry" "$( [ -n "$rigValue" ] && printf named || printf unnamed )" "named"
rigAssert "and nothing was posted" "$( rigPosts )" "0"

echo "-- 2. that value fills the template, and the handback is posted with its outcome --"
rigCall ",\"recheck_confirmed\":\"$rigValue\""
rigAssert "no fill failure is reported" "$( rigFillFails )" "0"
rigAssert "the handback is not turned back" "$( rigTurnedBack )" "0"
rigAssert "the posted body carries the outcome text" \
	"$( [ "$( rigPosts )" = 1 ] && LC_ALL=C grep -F -q -- "$rigOutcome" "$rigScen/post.1" && printf carried || printf not-carried )" "carried"

## ---- 3: the notification of a spawned run, through the served MCP server ----
## One server life, the wire shape AgentsHarnessPushNotificationCheck uses. The recursion marker
## is cleared because this rig IS the directly registered server; the spawn record and the spawn
## session stay, since a notification raised by a spawned run is the case that fails. The server
## is bounded by the wall clock, so a fill that never ends fails the row instead of the run.
{
	printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	printf '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"PushNotification","arguments":{"to":"event-track","severity":"info","headline":"%s"}}}\n' "$rigHeadline"
} | (
	unset MDAT_MCP_SERVED_MARKER MDAT_DATA_ROOT
	cd "$rigWs" && RIG_SCENARIO="$rigScenPush" RIG_CURL_LOG="$rigScenPush/curl.log" HOME="$rigHome" MMDAPP="$rigWs" MDAT_SKILLSET_ROOT="$rigSkills" \
		MDAT_SESSION_THREAD="$rigThread" MDAT_SPAWN_SESSION_ID=rig-child-id MDAT_SPAWN_AGENT="$rigMember" \
		MDAT_SPAWN_CALLER_WAITS=true \
		timeout 120 bash "$rigTool" --intern-mcp-server --run > "$rigScenPush/serve.wire" 2> "$rigScenPush/serve.err"
) || :
LC_ALL=C grep -q '"id":1,' "$rigScenPush/serve.wire" 2>/dev/null || {
	sed 's/^/    /' "$rigScenPush/serve.err" >&2
	rigRefuse "the server did not answer initialize, so nothing was served"
}

echo "-- 3. a served notification of severity info from a spawned run is filled and posted --"
rigAssert "no fill failure is reported" \
	"$( LC_ALL=C grep -c 'could not be filled from its template' "$rigScenPush/serve.wire" 2>/dev/null )" "0"
rigAssert "the posted body carries the headline" \
	"$( LC_ALL=C grep -l -F -- "$rigHeadline" "$rigScenPush"/post.* 2>/dev/null | LC_ALL=C awk 'END { print NR + 0 ; }' )" "1"

## ---- 4 and 5: the fill at function level ----
## The fill runs as its own short script under the rig, so a composer that never ends is bounded
## by the wall clock rather than by the suite's patience, and a death is reported as one.
rigFillScript="$rigTmp/fill.sh"
cat > "$rigFillScript" <<'RIGFILL'
#!/usr/bin/env bash
## The fill under test: the reports include, the harness's own lazy stub for the ask names
## where the caller asks for it, and the composer first on PATH. Prints "<status> <bodybytes>".
set -u
harnessScratch="$RIG_FILL_DIR"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReports.include" || exit 9
[ -z "${RIG_FILL_STUB:-}" ] || eval "$RIG_FILL_STUB"
[ -z "${RIG_FILL_AWK:-}" ] || PATH="$RIG_FILL_AWK:/usr/bin:/bin"
rm -f "$RIG_FILL_DIR/report-post.err"
ASKP_F_outcome='rig outcome' AgentsHarnessFormalBody "Skeleton/SubagentHandback" \
	> "$RIG_FILL_DIR/body.out" 2> "$RIG_FILL_DIR/fill.err"
printf '%s %s' "$?" "$( wc -c < "$RIG_FILL_DIR/body.out" | tr -d ' ' )"
RIGFILL
chmod +x "$rigFillScript"
rigStubLine="$( LC_ALL=C grep -m1 '^AgentsHarnessAskPost(){ .*AgentsHarnessAsk\.include' "$rigHarness" )"
rigFill(){ ## stub (yes|no), composer folder (may be empty) -- prints "<status> <bodybytes>"
	local fillStub="" fillAwk=""
	[ "$1" != yes ] || fillStub="$rigStubLine"
	[ -z "${2:-}" ] || fillAwk="$2"
	( cd "$rigFillDir" || exit 9
		RIG_FILL_DIR="$rigFillDir" RIG_FILL_STUB="$fillStub" RIG_FILL_AWK="$fillAwk" \
			timeout 60 bash "$rigFillScript" 2> "$rigFillDir/run.err" )
}

## The defect itself, as a property of the harness: a name the ask include loads behind its
## own `type` guard, and that the harness stubs to load that very include, is never replaced.
## The stub satisfies its own guard, so every caller that tests the name on-loads forever. Red
## on the unfixed tree, where AgentsHarnessAskPost is that pair; green where the include loads
## the file unconditionally.
echo "-- 4. no name is both guarded on and stubbed --"
rigStubbed="$( LC_ALL=C awk '/^[A-Za-z][A-Za-z0-9_]*\(\) *\{ *\. .*AgentsHarnessAsk\.include/ { name = $0 ; sub( /\(\).*/, "", name ) ; printf "%s\n", name }' "$rigHarness" )"
rigGuarded="$( LC_ALL=C awk '/^type [A-Za-z][A-Za-z0-9_]* > \/dev\/null 2>&1 \|\| \. .*AgentsHarnessAskPost\.include/ { name = $2 ; printf "%s\n", name }' "$rigAsk" )"
rigBoth=""
for rigStubName in $rigStubbed ; do
	case $'\n'"$rigGuarded"$'\n' in
		*$'\n'"$rigStubName"$'\n'*) rigBoth="$rigBoth $rigStubName" ;;
	esac
done
rigAssert "no name is both guarded on in the ask include and stubbed by the harness" \
	"${rigBoth:-none}" "none"

echo "-- 5. a fill asked through the harness's own lazy stub, where one still stands, returns a body --"
rigStubOut="$( rigFill yes '' )"
rigAssert "the fill through the lazy stub returns a body" \
	"$( [ "$( printf '%s' "$rigStubOut" | awk 'END { print $2 + 0 }' )" -gt 0 ] && printf body || printf empty )" "body"

echo "-- 6. a failing fill is no success and carries its reason; a filling one succeeds --"
rigFailBin="$rigTmp/awk-refuses" rigOkBin="$rigTmp/awk-fills"
mkdir -p "$rigFailBin" "$rigOkBin" || rigRefuse "could not make the composer stand-ins at $rigTmp"
printf '#!/bin/sh\necho "rig composer: the block under test could not be read" >&2\nexit 3\n' > "$rigFailBin/awk"
printf '#!/bin/sh\nexit 0\n' > "$rigOkBin/awk"
chmod +x "$rigFailBin/awk" "$rigOkBin/awk"
rigFailStatus="$( rigFill no "$rigFailBin" )"
rigAssert "a failing fill is not reported as success" \
	"$( [ "${rigFailStatus%% *}" = 0 ] && printf success || printf failure )" "failure"
rigAssert "and its reason reaches the fill's error line" \
	"$( LC_ALL=C grep -F -q -- 'rig composer: the block under test could not be read' "$rigFillDir/report-post.err" 2>/dev/null && printf named || printf unnamed )" "named"
rigOkStatus="$( rigFill no "$rigOkBin" )"
rigAssert "control: a composer that exits 0 is a success" \
	"$( [ "${rigOkStatus%% *}" = 0 ] && printf success || printf failure )" "success"

if [ "$rigFailCount" -ne 0 ] ; then
	printf '⛔ REPORT FILL CHECK FAILED: %s of %s assertion(s)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))" >&2
	printf '  statement: the token a RECHECK line issues fills the template, and the handback is posted\n' >&2
	printf '  statement: a notification of a spawned run is filled and posted, carrying its headline\n' >&2
	printf '  statement: a fill that fails names what is missing, never an empty line\n' >&2
	printf '  fix: repair the lazy stub and the template fill -- never the assertion\n' >&2
	exit 1
fi
printf 'HARNESS_REPORT_FILL: OK (%d assertions, offline)\n' "$rigPassCount"
