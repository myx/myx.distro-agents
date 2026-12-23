#!/usr/bin/env bash
## Behavioural check on the channel id `rig:<client-id>`, the one a document that a rig client wrote carries in `communication-channel-id`, beside `slack:` and `email:`. The client id is a contact id and the slug of a
## workspace label (`ada-laptop-2`), and a session id may follow (`rig:<client-id>:<session-id>`). Held: every contract that names the form `channel-id` says the new value; the one validator (`--intern-doc-validate`)
## takes the two forms and refuses an empty client id, a blank, a capital letter and a third part.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigChannelIdCheck )" || exit 1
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
rigDoc(){ ## file name, the channel id value
	printf '%s\n' '---' 'document-contract: board-item.task' 'type: task' 'from: keeper-rig' 'date: 2026-10-01 10:00 +0300' 'owner: keeper-rig' "communication-channel-id: $2" '---' '# A matter' '' 'The text.' > "$rigDocsDir/$1"
}

echo "-- every contract that names the form says the rig value --"
rigNamed=0 rigSaying=0
for rigContract in "$rigContracts"/*.contract.format.md ; do
	grep -q -F -- '- `channel-id` — ' "$rigContract" || continue
	rigNamed=$(( rigNamed + 1 ))
	grep -q -F -- '`rig:<client-id>`' "$rigContract" && rigSaying=$(( rigSaying + 1 ))
done
rigAssert "each of the contracts that define channel-id names rig:<client-id> (13 of them)" "$rigSaying of $rigNamed" "13 of 13"

echo "-- the validator --"
rigDoc task-20261001T1000Z-a.md "rig:ada-laptop-2"
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-a.md" ; rigAssert "rig:<client-id> validates" "$?" 0
rigDoc task-20261001T1000Z-b.md "rig:ada-laptop-2:20261223T000000Z-abc"
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-b.md" ; rigAssert "rig:<client-id>:<session-id> validates" "$?" 0
rigDoc task-20261001T1000Z-c.md "rig:"
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-c.md" ; rigAssert "an empty client id is refused" "$?" 1
rigDoc task-20261001T1000Z-d.md "rig:ada laptop"
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-d.md" ; rigAssert "a blank in the client id is refused" "$?" 1
rigDoc task-20261001T1000Z-e.md "rig:Ada-Laptop"
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-e.md" ; rigAssert "a capital letter in the client id is refused" "$?" 1
rigDoc task-20261001T1000Z-f.md "rig:ada-laptop:s1:extra"
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-f.md" ; rigAssert "a third part is refused" "$?" 1
rigDoc task-20261001T1000Z-g.md "slack:C0BJ49W7ZCM:1798058534.132749"
rigRun board-item.task "$rigDocsDir/task-20261001T1000Z-g.md" ; rigAssert "a slack id still validates" "$?" 0

printf '%s PASS, %s FAIL\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" -eq 0 ]
