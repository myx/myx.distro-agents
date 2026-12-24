#!/usr/bin/env bash
## Behavioural check on the product key of the board-item contracts: `item-products` (a simple list of product ids, for an item whose product no source project carries, such as a management-level product with no
## project). It is optional on every board-item kind, and the one validator (`--intern-doc-validate`) holds the list to its form `product-ids`. Sibling of AgentsBoardItemProjectKeyCheck.
## Held: each board-item contract names the key and the form `product-ids`; a document that carries it validates as its kind; a list with a space inside an id, an empty entry or an id with a capital or a slash is
## refused; a document without it still validates.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBoardItemProductKeyCheck )" || exit 1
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

echo "-- every board-item contract names the key and the form of the list --"
rigKinds=0 rigListed=0 rigForm=0
for rigContract in "$rigContracts"/board-item.*.contract.format.md ; do
	rigKinds=$(( rigKinds + 1 ))
	grep -q -F -- '| `item-products` | optional | member | `product-ids` |' "$rigContract" && rigListed=$(( rigListed + 1 ))
	grep -q -F -- '- `product-ids` — ' "$rigContract" && rigForm=$(( rigForm + 1 ))
done
rigAssert "every board-item contract names item-products as product-ids" "$rigListed" "$rigKinds"
rigAssert "every board-item contract describes the form product-ids" "$rigForm" "$rigKinds"

echo "-- the validator holds the list to its form, and takes a document without it --"
rigDoc task-20261001T1000Z-a.md task 'item-products: camunda,ndls'
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-a.md" ; rigAssert "a task with a list of two product ids validates" "$?" 0
rigDoc task-20261001T1000Z-b.md task 'item-products: camunda,my product'
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-b.md" ; rigAssert "a task with a space inside an id is refused" "$?" 1
rigDoc task-20261001T1000Z-c.md task 'item-products: camunda,,ndls'
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-c.md" ; rigAssert "a list with an empty entry is refused" "$?" 1
rigDoc task-20261001T1000Z-d.md task 'item-products: Camunda'
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-d.md" ; rigAssert "an id with a capital is refused" "$?" 1
rigDoc task-20261001T1000Z-e.md task 'item-products: myx/ndls'
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-e.md" ; rigAssert "an id with a slash (a project id) is refused" "$?" 1
rigDoc task-20261001T1000Z-f.md task
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-f.md" ; rigAssert "a task without the key validates" "$?" 0
rigDoc warning-20261001T1000Z-g.md warning 'item-products: ndls'
rigRun board-item.warning "$rigDocsDir/warning-20261001T1000Z-g.md" ; rigAssert "a warning with the key validates (another kind)" "$?" 0

printf '%s PASS, %s FAIL\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" -eq 0 ]
