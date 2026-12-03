#!/usr/bin/env bash
## Behavioural check on what the file tools read of a spawned run's own folders, and what a refused read says.
## A run reads what its spawner made for it with Read, Glob and Grep from its first round, by every path form the tooling prints to it: the input scan
## the dispatch names, its brief, and its own output folder. A path outside the roots is refused in words that say what the run holds and the one ask
## that widens it. The write gate is not touched: a Write outside the write roots is refused as before, and the run's own output is writable.
##
## Offline and self-contained: the Slack-shaped fake curl is first on PATH and no event-track is configured. HOME, the workspace, the team data and
## the member set are this check's own, so no live grant row, team store or skillset is read or written.
##
## Red recipe, run: take the roots text out of the refusal in AgentsHarnessReadGate (sh-lib/harness/AgentsHarnessAccess.include): the refusal rows fail.
## The roots it names are those beside the path, so the skillset, a root away from it, fails the row where it is named.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigDutyInclude="$rigHere/schedule/AgentsTools.WorkDutyDispatch.include"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -f "$rigDutyInclude" ] || rigRefuse "the dispatch include is not at the origin this workspace resolves: $rigDutyInclude"

. "$rigTest/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessOwnRunFolderCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"
RIG_CURL_LOG="$rigTmp/curl.log"
export RIG_CURL_LOG
: > "$RIG_CURL_LOG"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHas(){ ## file, text
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	case "$( cat "$1" )" in *"$2"*) printf yes ;; *) printf no ;; esac
}

## The rig's own HOME, member set and workspace, with the sandbox of one run laid out as the spawner lays it (InternOpAgentSpawnProxy: input/<spawn id>/, output/).
rigHome="$rigTmp/home"
rigSkills="$rigTmp/skills"
mkdir -p "$rigHome" "$rigSkills/magic-tester"
printf '# magic-tester\n' > "$rigSkills/magic-tester/magic-tester.basic.md"
rigWs="$rigTmp/ws"
rigRunId="aaaaaaaa-1111-4222-8333-bbbbbbbbbbbb"
rigSandbox="$rigWs/.local/agents/spawned/$rigRunId"
mkdir -p "$rigWs/.local/.agents" "$rigWs/OUT" "$rigSandbox/input/$rigRunId" "$rigSandbox/output/magic-tester"
: > "$rigWs/.local/agents/members.registry"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' > "$rigWs/.local/.agents/magic-team.agent.env"
: > "$rigWs/.local/agents/permissions.registry"
printf 'rig-seed outside\n' > "$rigWs/OUT/seed.txt"
printf 'rig-seed scan\n' > "$rigTmp/scan.md"
printf 'rig-seed brief\n' > "$rigSandbox/input/$rigRunId/dispatch.md"
printf 'rig-seed own output\n' > "$rigSandbox/output/magic-tester/note.txt"
ln -s "$rigWs" "$rigTmp/wslink"

## The scan path as the dispatch names it to the run: the variables block is made by the spawner with the run's sandbox in the environment, then the file moves there.
rigScanNamed(){ ## the workspace path the spawner runs in
	( export MMDAPP="$1" MDLT_ORIGIN MDAT_SPAWN_SANDBOX_ROOT="$1/.local/agents/spawned/$rigRunId"
		. "$rigDutyInclude"
		AgentsToolsWorkDutyDispatchVariables rig-session "$rigRunId" "2026-12-01 10:00 UTC" "$rigTmp/scan.md" magic-tester ) | LC_ALL=C awk '$1 == "scan-result:" { print $2 ; exit ; }'
}
cp "$rigTmp/scan.md" "$rigSandbox/input/$rigRunId/input-scan.md"

## One served call of the run: the member, its session and its sandbox as the spawner exports them (rigRealUnset: without the resolved name of the sandbox). Output in out.
rigRealUnset=""
rigCall(){ ## workspace path the run was started in, tool, argument object
	( cd "$rigWs" && printf '%s' "$3" | env -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT -u MDAT_HARNESS_RUN_TIMEOUT \
		HOME="$rigHome" MDAT_SKILLSET_ROOT="$rigSkills" MMDAPP="$1" MDAT_DATA_ROOT="$rigTmp/data" MDAT_SPAWN_AGENT=magic-tester MDAT_SPAWN_SESSION_ID="$rigRunId" \
		MDAT_SPAWN_SANDBOX_ROOT="$1/.local/agents/spawned/$rigRunId" MDAT_SPAWN_SANDBOX_ROOT_REAL="${rigRealUnset:-$rigSandbox}" \
		bash "$rigHarness" --intern-tool "$2" ) > "$rigTmp/out" 2> "$rigTmp/err"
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
rigAssert "the dispatch names the input scan in the run's own input folder" "$rigScanReal" "$rigSandbox/input/$rigRunId/input-scan.md"
rigAssert "Read of the input scan by the path the dispatch names"           "$( rigRead "$rigWs" "$rigScanReal" )" passed
rigAssert "the same, the run started through a link to the workspace"       "$( rigRead "$rigTmp/wslink" "$rigScanLink" )" passed
rigAssert "Read of its brief"                                               "$( rigRead "$rigWs" "$rigSandbox/input/$rigRunId/dispatch.md" )" passed
rigAssert "Glob and Grep of its own input folder"                           "$( rigGlob "$rigWs" "$rigSandbox/input/$rigRunId" ):$( rigGrep "$rigWs" "$rigSandbox/input/$rigRunId" )" passed:passed
rigAssert "Read, Glob and Grep of its own output folder"                    "$( rigRead "$rigWs" "$rigSandbox/output/magic-tester/note.txt" ):$( rigGlob "$rigWs" "$rigSandbox/output" ):$( rigGrep "$rigWs" "$rigSandbox/output" )" passed:passed:passed
rigAssert "Read of its own output through the link"                         "$( rigRead "$rigTmp/wslink" "$rigTmp/wslink/.local/agents/spawned/$rigRunId/output/magic-tester/note.txt" )" passed
## The Bash tool is the one writer of a session's processes/ folder: its own claim makes the file a reply names.
rigProcessLib="$( LC_ALL=C grep -l '^AgentsHarnessProcessClaimHandle()' "$rigHere"/*/*.include 2> /dev/null )"
[ -f "$rigProcessLib" ] || rigRefuse "no include of the package defines AgentsHarnessProcessClaimHandle"
rigProcessHandle="$( MMDAPP="$rigWs" bash -c '. "$1" || exit 9 ; AgentsHarnessProcessClaimHandle "$2"' rig "$rigProcessLib" "$rigRunId" )" || rigRefuse "the Bash tool's claim made no output file for the run"
rigAssert "Read of its own background output, where a tool's reply sends it"   "$( rigRead "$rigWs" "$rigWs/.local/agents/sessions/$rigRunId/processes/$rigProcessHandle.out" )" passed
rigRealUnset="-"
rigAssert "with no resolved name of the sandbox exported, scan and output pass" "$( rigRead "$rigTmp/wslink" "$rigScanLink" ):$( rigRead "$rigWs" "$rigSandbox/output/magic-tester/note.txt" )" passed:passed
rigRealUnset=""

echo "-- a path outside the roots is refused and the refusal says what works --"
rigTarget="$rigWs/OUT/seed.txt"
rigAssert "a Read outside the roots is refused"                             "$( rigRead "$rigWs" "$rigTarget" )" refused
rigAssert "the first line opens as it did, with the path"                   "$( head -1 "$rigTmp/out" | cut -c1-$(( ${#rigTarget} + 48 )) )" "ERROR: path not in the allowed access-root set: $rigTarget"
rigAssert "the refusal lists the folders the run holds as roots"            "$( rigHas "$rigTmp/out" "The folders this run holds as roots: " )" yes
rigAssert "they include the run's own input and output folders"             "$( rigHas "$rigTmp/out" "$rigSandbox/input, $rigSandbox/output" )" yes
rigAssert "and no root that lies away from the path, as the skillset does"    "$( rigHas "$rigTmp/out" "$rigSkills" )" no
rigAssert "the refusal id and the ask that widens the roots are kept"       "$( rigHas "$rigTmp/out" 'REFUSAL-ID: refusal-' ):$( rigHas "$rigTmp/out" 'RequestPermission refusal_id=refusal-' )" yes:yes
rigAssert "Grep and Glob outside the roots say it too"                      "$( rigGrep "$rigWs" "$rigWs/OUT" ):$( rigHas "$rigTmp/out" 'The folders this run holds as roots: ' ):$( rigGlob "$rigWs" "$rigWs/OUT" ):$( rigHas "$rigTmp/out" 'The folders this run holds as roots: ' )" refused:yes:refused:yes
rigAssert "the whole spawned store is not a root"                           "$( rigGlob "$rigWs" "$rigWs/.local/agents/spawned" )" refused

echo "-- a run reads the output of a run its own member started, and nothing else of it --"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigStarted="cccccccc-1111-4222-8333-dddddddddddd"
rigForeign="eeeeeeee-1111-4222-8333-ffffffffffff"
mkdir -p "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops" "$rigWs/.local/agents/spawned/$rigForeign/output/magic-devops"
printf -- '---\nspawn-id: %s\nsession-id: %s\nparent-member: magic-tester\n---\n' "$rigStarted" "$rigStarted" | rigOwnerWs="$rigWs" rigOwnerSpawnPut "$rigStarted" || rigRefuse "the record of the started run could not be written"
printf -- '---\nspawn-id: %s\nsession-id: %s\nparent-member: magic-architect\n---\n' "$rigForeign" "$rigForeign" | rigOwnerWs="$rigWs" rigOwnerSpawnPut "$rigForeign" || rigRefuse "the record of the foreign run could not be written"
printf 'rig-seed reported\n' > "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops/CHECK.md"
printf 'rig-seed foreign\n' > "$rigWs/.local/agents/spawned/$rigForeign/output/magic-devops/CHECK.md"
rigAssert "Read, Glob and Grep of the started run's output pass"            "$( rigRead "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops/CHECK.md" ):$( rigGlob "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/output" ):$( rigGrep "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/output" )" passed:passed:passed
rigAssert "its record, outside its output, is refused"                      "$( rigRead "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/$rigStarted.spawn.md" )" refused
rigAssert "the output of a run another member started is refused"           "$( rigRead "$rigWs" "$rigWs/.local/agents/spawned/$rigForeign/output/magic-devops/CHECK.md" )" refused
rigAssert "the started run's output is not writable"                        "$( rigWrite "$rigWs" "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops/new.txt" ):$( [ -e "$rigWs/.local/agents/spawned/$rigStarted/output/magic-devops/new.txt" ] && printf yes || printf no )" refused:no

echo "-- the write gate is the one it was --"
rigAssert "a Write outside the write roots is refused"                      "$( rigWrite "$rigWs" "$rigWs/OUT/new.txt" )" refused
rigAssert "it names the write-root set and writes nothing"                  "$( rigHas "$rigTmp/out" 'ERROR: path not in the allowed write-root set' ):$( [ -e "$rigWs/OUT/new.txt" ] && printf yes || printf no )" yes:no
rigAssert "the run's own input folder is not writable"                      "$( rigWrite "$rigWs" "$rigSandbox/input/$rigRunId/new.txt" )" refused
rigAssert "a Write into the run's own output folder passes"                 "$( rigWrite "$rigWs" "$rigSandbox/output/magic-tester/new.txt" ):$( [ -f "$rigSandbox/output/magic-tester/new.txt" ] && printf yes || printf no )" passed:yes

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ OWN RUN FOLDER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	exit 1
fi
printf 'HARNESS_OWN_RUN_FOLDER: OK (%d assertions, offline)\n' "$rigPassCount"
