#!/usr/bin/env bash
## Behavioural check on the two project keys of the board-item contracts: `mdsc-select-projects` (a simple list of project ids, the same as the project selector with `--select-on` for each) and
## `mdsc-project-selector` (one project selector of the distro). Both are optional on every board-item kind, and the one validator (`--intern-doc-validate`) holds the list to its form.
## Held: each board-item contract names both keys and the form `project-ids`; a document that carries them validates as its kind; a list with a space inside an id is refused; a document
## without them still validates; the earlier key `project` is named by no contract.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBoardItemProjectKeyCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigDocsDir="$rigTmp/docs" rigContracts="$rigOrigin/myx/myx.distro-agents/skillset/magic-team/magic-team/contracts"
mkdir -p "$rigWs/.local/agents" "$rigTmp/home" "$rigDocsDir"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRun(){ ## kind, file -- returns its status
	( cd "$rigWs" && env -i HOME="$rigTmp/home" USER=rigacct PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" \
		bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-doc-validate "$1" "$2" ) > "$rigTmp/said.out" 2> "$rigTmp/said.err" < /dev/null
}
rigDoc(){ ## file name, kind, the lines to put after owner (may be none)
	local docName="$1" docKind="$2" ; shift 2
	printf '%s\n' '---' "document-contract: board-item.$docKind" "type: $docKind" 'from: keeper-rig' 'date: 2026-10-01 10:00 +0300' 'owner: keeper-rig' "$@" '---' "# A matter" '' 'The text.' > "$rigDocsDir/$docName"
}

echo "-- every board-item contract names both keys and the form of the list, and none names the earlier key project --"
rigKinds=0 rigListed=0 rigSelector=0 rigForm=0 rigOld=0
for rigContract in "$rigContracts"/board-item.*.contract.format.md ; do
	rigKinds=$(( rigKinds + 1 ))
	grep -q -F -- '| `mdsc-select-projects` | optional | member | `project-ids` |' "$rigContract" && rigListed=$(( rigListed + 1 ))
	grep -q -F -- '| `mdsc-project-selector` | optional | member | `text` |' "$rigContract" && rigSelector=$(( rigSelector + 1 ))
	grep -q -F -- '- `project-ids` — ' "$rigContract" && rigForm=$(( rigForm + 1 ))
	grep -q -F -- '| `project` |' "$rigContract" && rigOld=$(( rigOld + 1 ))
done
rigAssert "every board-item contract names mdsc-select-projects as project-ids" "$rigListed" "$rigKinds"
rigAssert "every board-item contract names mdsc-project-selector as text" "$rigSelector" "$rigKinds"
rigAssert "every board-item contract describes the form project-ids" "$rigForm" "$rigKinds"
rigAssert "no board-item contract names the earlier key project" "$rigOld" 0

echo "-- the validator holds the list to its form, takes the selector as text, and takes a document without either --"
rigDoc task-20261001T1000Z-a.md task 'mdsc-select-projects: myx/myx.distro-agents,ndm/cloud.all/setup.common-captive-checker'
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-a.md" ; rigAssert "a task with a list of two project ids validates" "$?" 0
rigDoc task-20261001T1000Z-b.md task 'mdsc-select-projects: myx/my project'
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-b.md" ; rigAssert "a task with a space inside an id is refused" "$?" 1
rigDoc task-20261001T1000Z-c.md task 'mdsc-project-selector: --select-projects myx.distro-agents --filter-and-cut magic-team'
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-c.md" ; rigAssert "a task with a project selector validates" "$?" 0
rigDoc task-20261001T1000Z-d.md task
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-d.md" ; rigAssert "a task with neither key validates" "$?" 0
rigDoc warning-20261001T1000Z-e.md warning 'mdsc-select-projects: myx/myx.distro-agents' 'mdsc-project-selector: --select-projects myx.distro-agents'
rigRun board-item.warning "$rigDocsDir/warning-20261001T1000Z-e.md" ; rigAssert "a warning with both keys validates (another kind)" "$?" 0
rigDoc task-20261001T1000Z-f.md task 'mdsc-select-projects: myx/a,,myx/b'
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-f.md" ; rigAssert "a list with an empty entry is refused" "$?" 1

printf '%s PASS, %s FAIL\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" -eq 0 ]
