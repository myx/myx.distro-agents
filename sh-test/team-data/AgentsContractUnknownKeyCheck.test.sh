#!/usr/bin/env bash
## Behavioural check on the unknown contract key rule: a board-item.task document naming a key its
## contract does not name is refused, and the same document without it passes. Offline: rig files only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigTool="$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the validator is not at the origin this workspace resolves: $rigTool"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigWork="$( rigTempDir AgentsContractUnknownKeyCheck )" || exit 1
rigWork="$( cd "$rigWork" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigWork"' EXIT
mkdir -p "$rigWork/home" "$rigWork/ws/.local/agents" "$rigWork/docs" || exit 1
cp -R "$rigOrigin/myx/myx.distro-agents/skillset/magic-team" "$rigWork/skills" || rigRefuse "the contracts could not be copied"
rigDocs="$rigWork/docs" rigWs="$rigWork/ws" rigHome="$rigWork/home" rigSkills="$rigWork/skills"

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRun(){ ## document path -- rc into $rigWork/rc, rows into $rigWork/rows
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
		MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigSkills" \
		bash "$rigTool" --intern-doc-validate board-item.task "$1" ) > "$rigWork/rows" 2> "$rigWork/err"
	printf '%s' "$?" > "$rigWork/rc"
}

printf -- '---\ndocument-contract: board-item.task\ntype: task\nfrom: keeper-rig\ndate: 2026-10-01 10:00 +0300\nowner: keeper-rig\n---\n\n# Task: a matter\n\nText.\n' > "$rigDocs/task-20261001T1000Z-ok.md"
rigRun "$rigDocs/task-20261001T1000Z-ok.md"
rigAssert "a task that names only its contract's keys passes" "$( cat "$rigWork/rc" ):$( grep -c . "$rigWork/rows" || : )" "0:0"

printf -- '---\ndocument-contract: board-item.task\ntype: task\nfrom: keeper-rig\ndate: 2026-10-01 10:00 +0300\nowner: keeper-rig\nown-note: looked\n---\n\n# Task: a matter\n\nText.\n' > "$rigDocs/task-20261001T1001Z-unknown.md"
rigRun "$rigDocs/task-20261001T1001Z-unknown.md"
rigAssert "a task naming a key the contract does not name is refused" "$( cat "$rigWork/rc" )" "1"
rigAssert "and the row names the rule" "$( grep -c 'contract-unknown-key' "$rigWork/rows" || : )" "1"
rigAssert "and the key it names" "$( grep -c 'own-note' "$rigWork/rows" || : )" "1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ CONTRACT UNKNOWN KEY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'CONTRACT_UNKNOWN_KEY: OK (%d assertions, offline)\n' "$rigPassCount"
