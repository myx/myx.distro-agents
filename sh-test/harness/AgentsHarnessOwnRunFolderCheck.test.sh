#!/usr/bin/env bash
## Behavioural check on what the file tools read of a spawned run's own folders: its input scan, brief and output, by every path form the tooling prints, and the output of a run its member started.
## A refused read names the folders the run holds and the one ask that widens them; the write gate is not widened by any of it.
## Offline: a fake curl first on PATH, and its own HOME, workspace, team data and member set.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh" ] || { echo "⛔ ERROR: harness not found at the origin this workspace resolves: $MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.WorkDutyDispatch.include" ] || { echo "⛔ ERROR: the dispatch include is not at the origin this workspace resolves: $MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.WorkDutyDispatch.include -- refusing to report a result" >&2 ; exit 1 ; }

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessOwnRunFolderCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || { echo "⛔ ERROR: the fake curl fixture is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
chmod +x "$rigTmp/bin/curl"
export PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || { echo "⛔ ERROR: the fake curl is not first on PATH, so this check could issue real requests -- refusing to report a result" >&2 ; exit 1 ; }
export RIG_CURL_LOG="$rigTmp/curl.log"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The rig's own HOME, member set and workspace, with the sandbox of one run laid out as the spawner lays it (InternOpAgentSpawnProxy: input/<spawn id>/, output/).
rigHome="$rigTmp/home"
rigSkills="$rigTmp/skills"
mkdir -p "$rigHome" "$rigSkills/magic-tester"
printf '# magic-tester\n' > "$rigSkills/magic-tester/magic-tester.basic.md"
rigWs="$rigTmp/ws"
rigRunId="aaaaaaaa-1111-4222-8333-bbbbbbbbbbbb"
mkdir -p "$rigWs/.local/.agents" "$rigWs/OUT" "$rigWs/.local/agents/spawned/$rigRunId/input/$rigRunId" "$rigWs/.local/agents/spawned/$rigRunId/output/magic-tester"
: > "$rigWs/.local/agents/members.registry"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' > "$rigWs/.local/.agents/magic-team.agent.env"
: > "$rigWs/.local/agents/permissions.registry"
printf 'rig-seed outside\n' > "$rigWs/OUT/seed.txt"
printf 'rig-seed scan\n' > "$rigTmp/scan.md"
printf 'rig-seed brief\n' > "$rigWs/.local/agents/spawned/$rigRunId/input/$rigRunId/dispatch.md"
printf 'rig-seed own output\n' > "$rigWs/.local/agents/spawned/$rigRunId/output/magic-tester/note.txt"
ln -s "$rigWs" "$rigTmp/wslink"

## The scan path as the dispatch names it to the run: the variables block is made by the spawner with the run's sandbox in the environment, then the file moves there.
rigScanNamed(){ ## the workspace path the spawner runs in
	( export MMDAPP="$1" MDLT_ORIGIN MDAT_SPAWN_SANDBOX_ROOT="$1/.local/agents/spawned/$rigRunId"
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/schedule/AgentsTools.WorkDutyDispatch.include"
		AgentsToolsWorkDutyDispatchVariables rig-session "$rigRunId" "2026-12-01 10:00 UTC" "$rigTmp/scan.md" magic-tester ) | LC_ALL=C awk '$1 == "scan-result:" { print $2 ; exit ; }'
}
cp "$rigTmp/scan.md" "$rigWs/.local/agents/spawned/$rigRunId/input/$rigRunId/input-scan.md"

## One served call of the run: the member, its session and its sandbox as the spawner exports them (`rigRealUnset=- rigRead ...`: without the resolved name of the sandbox). Output in out.
rigCall(){ ## workspace path the run was started in, tool, argument object
	( cd "$rigWs" && printf '%s' "$3" | env -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_HARNESS_RUN_TIMEOUT \
		HOME="$rigHome" MDAT_SKILLSET_ROOT="$rigSkills" MMDAPP="$1" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SPAWN_AGENT=magic-tester MDAT_SPAWN_SESSION_ID="$rigRunId" \
		MDAT_SPAWN_SANDBOX_ROOT="$1/.local/agents/spawned/$rigRunId" MDAT_SPAWN_SANDBOX_ROOT_REAL="${rigRealUnset:-$rigWs/.local/agents/spawned/$rigRunId}" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh" --intern-tool "$2" ) > "$rigTmp/out" 2> "$rigTmp/err"
}
rigVerdict(){
	case "$( cat "$rigTmp/out" )" in
		*'not in the allowed access-root set'*) printf refused ;;
		*'not in the allowed write-root set'*) printf refused ;;
		*ERROR*|'') printf other ;;
		*) printf passed ;;
	esac
}
rigRead(){ ## workspace, path
	rigCall "$1" Read "{\"path\":\"$2\"}" ; rigVerdict
}
rigGrep(){ ## workspace, directory
	rigCall "$1" Grep "{\"pattern\":\"rig-seed\",\"path\":\"$2\",\"output_mode\":\"content\"}" ; rigVerdict
}
rigGlob(){ ## workspace, directory
	rigCall "$1" Glob "{\"pattern\":\"*\",\"path\":\"$2\"}" ; rigVerdict
}
rigWrite(){ ## workspace, path
	rigCall "$1" Write "{\"path\":\"$2\",\"content\":\"rig-seed written\"}" ; rigVerdict
}

echo "-- the run reads what its spawner made for it, from its first round --"
rigScanReal="$( rigScanNamed "$rigWs" )"
rigScanLink="$( rigScanNamed "$rigTmp/wslink" )"
rigAssert "the dispatch names the input scan in the run's own input folder" "$rigScanReal" "$rigWs/.local/agents/spawned/$rigRunId/input/$rigRunId/input-scan.md"
rigAssert "Read of the input scan by the path the dispatch names"           "$( rigRead "$rigWs" "$rigScanReal" )" passed
rigAssert "the same, the run started through a link to the workspace"       "$( rigRead "$rigTmp/wslink" "$rigScanLink" )" passed
rigAssert "Read of its brief"                                               "$( rigRead "$rigWs" "$rigWs/.local/agents/spawned/$rigRunId/input/$rigRunId/dispatch.md" )" passed
rigAssert "Glob and Grep of its own input folder"                           "$( rigGlob "$rigWs" "$rigWs/.local/agents/spawned/$rigRunId/input/$rigRunId" ):$( rigGrep "$rigWs" "$rigWs/.local/agents/spawned/$rigRunId/input/$rigRunId" )" passed:passed
rigAssert "Read, Glob and Grep of its own output folder"                    "$( rigRead "$rigWs" "$rigWs/.local/agents/spawned/$rigRunId/output/magic-tester/note.txt" ):$( rigGlob "$rigWs" "$rigWs/.local/agents/spawned/$rigRunId/output" ):$( rigGrep "$rigWs" "$rigWs/.local/agents/spawned/$rigRunId/output" )" passed:passed:passed
rigAssert "Read of its own output through the link"                         "$( rigRead "$rigTmp/wslink" "$rigTmp/wslink/.local/agents/spawned/$rigRunId/output/magic-tester/note.txt" )" passed
## The Bash tool is the one writer of a session's processes/ folder: its own claim makes the file a reply names.
rigProcessLib="$( LC_ALL=C grep -l '^AgentsHarnessProcessClaimHandle()' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include 2> /dev/null )"
[ -f "$rigProcessLib" ] || { echo "⛔ ERROR: no include of the package defines AgentsHarnessProcessClaimHandle -- refusing to report a result" >&2 ; exit 1 ; }
rigProcessHandle="$( MMDAPP="$rigWs" bash -c '. "$1" || exit 9 ; AgentsHarnessProcessClaimHandle "$2"' rig "$rigProcessLib" "$rigRunId" )" || { echo "⛔ ERROR: the Bash tool's claim made no output file for the run -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "Read of its own background output, where a tool's reply sends it"   "$( rigRead "$rigWs" "$rigWs/.local/agents/sessions/$rigRunId/processes/$rigProcessHandle.out" )" passed
rigAssert "with no resolved name of the sandbox exported, scan and output pass" "$( rigRealUnset=- rigRead "$rigTmp/wslink" "$rigScanLink" ):$( rigRealUnset=- rigRead "$rigWs" "$rigWs/.local/agents/spawned/$rigRunId/output/magic-tester/note.txt" )" passed:passed

echo "-- a path outside the roots is refused and the refusal says what works --"
rigTarget="$rigWs/OUT/seed.txt"
rigAssert "a Read outside the roots is refused"                             "$( rigRead "$rigWs" "$rigTarget" )" refused
rigAssert "the first line opens with the path"                   "$( LC_ALL=C head -1 "$rigTmp/out" | LC_ALL=C cut -c1-$(( ${#rigTarget} + 48 )) )" "ERROR: path not in the allowed access-root set: $rigTarget"
rigAssert "the refusal lists the folders the run holds as roots"            "$( LC_ALL=C grep -q -F -- "The folders this run holds as roots: " "$rigTmp/out" && printf yes || printf no )" yes
rigAssert "they include the run's own input and output folders"             "$( LC_ALL=C grep -q -F -- "$rigWs/.local/agents/spawned/$rigRunId/input, $rigWs/.local/agents/spawned/$rigRunId/output" "$rigTmp/out" && printf yes || printf no )" yes
rigAssert "and no root that lies away from the path, as the skillset does"    "$( LC_ALL=C grep -q -F -- "$rigSkills" "$rigTmp/out" && printf yes || printf no )" no
rigAssert "the refusal id and the ask that widens the roots are kept"       "$( LC_ALL=C grep -q -F -- 'REFUSAL-ID: refusal-' "$rigTmp/out" && printf yes || printf no ):$( LC_ALL=C grep -q -F -- 'RequestPermission refusal_id=refusal-' "$rigTmp/out" && printf yes || printf no )" yes:yes
rigAssert "Grep and Glob outside the roots say it too"                      "$( rigGrep "$rigWs" "$rigWs/OUT" ):$( LC_ALL=C grep -q -F -- 'The folders this run holds as roots: ' "$rigTmp/out" && printf yes || printf no ):$( rigGlob "$rigWs" "$rigWs/OUT" ):$( LC_ALL=C grep -q -F -- 'The folders this run holds as roots: ' "$rigTmp/out" && printf yes || printf no )" refused:yes:refused:yes
rigAssert "the whole spawned store is not a root"                           "$( rigGlob "$rigWs" "$rigWs/.local/agents/spawned" )" refused

echo "-- a run reads the output of a run its own member started, and nothing else of it --"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigStarted="cccccccc-1111-4222-8333-dddddddddddd"
rigForeign="eeeeeeee-1111-4222-8333-ffffffffffff"
mkdir -p "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops" "$rigWs/.local/agents/spawned/$rigForeign/output/magic-devops"
printf -- '---\nspawn-id: %s\nsession-id: %s\nparent-member: magic-tester\n---\n' "$rigStarted" "$rigStarted" | rigOwnerSpawnPut "$rigStarted" || { echo "⛔ ERROR: the record of the started run could not be written -- refusing to report a result" >&2 ; exit 1 ; }
printf -- '---\nspawn-id: %s\nsession-id: %s\nparent-member: magic-architect\n---\n' "$rigForeign" "$rigForeign" | rigOwnerSpawnPut "$rigForeign" || { echo "⛔ ERROR: the record of the foreign run could not be written -- refusing to report a result" >&2 ; exit 1 ; }
printf 'rig-seed reported\n' > "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops/CHECK.md"
printf 'rig-seed foreign\n' > "$rigWs/.local/agents/spawned/$rigForeign/output/magic-devops/CHECK.md"
rigAssert "Read, Glob and Grep of the started run's output pass"            "$( rigRead "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops/CHECK.md" ):$( rigGlob "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/output" ):$( rigGrep "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/output" )" passed:passed:passed
rigAssert "its record, outside its output, is refused"                      "$( rigRead "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/$rigStarted.spawn.md" )" refused
rigAssert "the output of a run another member started is refused"           "$( rigRead "$rigWs" "$rigWs/.local/agents/spawned/$rigForeign/output/magic-devops/CHECK.md" )" refused
rigAssert "the started run's output is not writable"                        "$( rigWrite "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops/new.txt" ):$( [ -e "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops/new.txt" ] && printf yes || printf no )" refused:no

echo "-- the write gate holds --"
rigAssert "a Write outside the write roots is refused"                      "$( rigWrite "$rigWs" "$rigWs/OUT/new.txt" )" refused
rigAssert "it names the write-root set and writes nothing"                  "$( LC_ALL=C grep -q -F -- 'ERROR: path not in the allowed write-root set' "$rigTmp/out" && printf yes || printf no ):$( [ -e "$rigWs/OUT/new.txt" ] && printf yes || printf no )" yes:no
rigAssert "the run's own input folder is not writable"                      "$( rigWrite "$rigWs" "$rigWs/.local/agents/spawned/$rigRunId/input/$rigRunId/new.txt" )" refused
rigAssert "a Write into the run's own output folder passes"                 "$( rigWrite "$rigWs" "$rigWs/.local/agents/spawned/$rigRunId/output/magic-tester/new.txt" ):$( [ -f "$rigWs/.local/agents/spawned/$rigRunId/output/magic-tester/new.txt" ] && printf yes || printf no )" passed:yes

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ OWN RUN FOLDER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'HARNESS_OWN_RUN_FOLDER: OK (%d assertions, offline)\n' "$rigPassCount"
