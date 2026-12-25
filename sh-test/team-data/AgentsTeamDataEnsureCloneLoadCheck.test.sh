#!/usr/bin/env bash
## Behavioural check on what a call parses of the team-data clone step (code-craft "Each call runs only its own path"): a call of a store that holds content
## parses neither the clone step nor the commit include, and a call of a store with none parses the clone step's own file and still not the commit include.
## Held, run and not read: the call is traced with bash -x, and every `+ . <file>` line is a file the call parsed. The clone itself is held by AgentsTeamDataRemoteCheck.
## Red recipe: before the clone step stood in its own file, the call of the empty store parsed AgentsTools.TeamDataCommit.decl.include (46,670 bytes), which reads as a breach here.
## Offline: two traced calls, one awk pass each, nothing outside the rig's own workspaces is read or written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"

rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigEntry="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
[ -f "$rigEntry" ] || { echo "⛔ ERROR: AgentsTeamDataEnsureCloneLoadCheck: no front door at $rigEntry -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsTeamDataEnsureCloneLoadCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

## The classifier: the files the call sourced, once each, and how many of the named ones it did and did not parse.
rigClassify(){ ## trace file, absent names, present names
	LC_ALL=C awk -v budgetBytes=99999999 -v capBytes=99999999 -v absentText="$2" -v presentText="$3" -f "$rigPackage/sh-test/harness/AgentsTraceSourceClassify.awk" "$1"
}
rigField(){ ## the classifier's line, the field's name -- its value
	printf '%s\n' "$1" | LC_ALL=C tr ' ' '\n' | LC_ALL=C sed -n "s/^$2=//p" | sed -n 1p
}

## One traced call of the ask path in a workspace of its own, whose store holds content or does not.
rigCall(){ ## store name, held yes|no
	local callStore="$rigTmp/$1"
	mkdir -p "$callStore/.local/agents" "$callStore/home" || return 1
	[ "$2" != yes ] || { mkdir -p "$callStore/.local/agents/team-data-root/board" && printf 'x\n' > "$callStore/.local/agents/team-data-root/board/held.md" ; } || return 1
	( cd "$callStore" && env -i HOME="$callStore/home" PATH="$PATH" MMDAPP="$callStore" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="${MDLT_OPTION:-}" MYXROOT="${MYXROOT:-}" \
		bash -x "$rigEntry" --intern-op-pending-reply-collect ) > /dev/null 2> "$callStore/trace" || :
}
rigCall held yes
rigCall empty no
rigCommit="AgentsTools.TeamDataCommit.decl.include"
rigClone="AgentsTools.TeamDataEnsureClone.decl.include"
rigSaidHeld="$( rigClassify "$rigTmp/held/trace" "$rigCommit $rigClone" "" )" || rigSaidHeld="the classifier did not run"
rigSaidEmpty="$( rigClassify "$rigTmp/empty/trace" "$rigCommit" "$rigClone" )" || rigSaidEmpty="the classifier did not run"
echo "  -- store with content: $rigSaidHeld"
echo "  -- store with none:    $rigSaidEmpty"

## THE INSTRUMENT: a trace naming the commit include reads as parsed, and one naming the clone file alone reads as clean.
printf '++ . %s\n' "$rigPackage/sh-lib/team-data/$rigCommit" > "$rigTmp/trace.breach"
printf '++ . %s\n' "$rigPackage/sh-lib/team-data/$rigClone" > "$rigTmp/trace.clean"
rigSaidBreach="$( rigClassify "$rigTmp/trace.breach" "$rigCommit" "" )" || rigSaidBreach="the classifier did not run"
rigSaidClean="$( rigClassify "$rigTmp/trace.clean" "$rigCommit" "$rigClone" )" || rigSaidClean="the classifier did not run"

rigPasses=0 rigFails=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAssert "the call of a store with content reached the clone step" "$( grep -q 'agentsContextStoreHeld=yes' "$rigTmp/held/trace" && echo yes || echo no )" "yes"
rigAssert "the call of a store with content parses neither the clone file nor the commit include" "$( rigField "$rigSaidHeld" parsed-what-it-should-not )" "0"
rigAssert "the call of a store with content asks for no clone" "$( grep -c 'AgentsToolsTeamDataEnsureClone' "$rigTmp/held/trace" )" "0"
rigAssert "the call of a store with none asks for the clone" "$( grep -q '^[+]* AgentsToolsTeamDataEnsureClone ' "$rigTmp/empty/trace" && echo yes || echo no )" "yes"
rigAssert "the call of a store with none parses the clone file" "$( rigField "$rigSaidEmpty" parsed-what-it-must )" "1"
rigAssert "the call of a store with none does not parse the commit include" "$( rigField "$rigSaidEmpty" parsed-what-it-should-not )" "0"
rigAssert "control: a trace naming the commit include reads as parsed" "$( rigField "$rigSaidBreach" parsed-what-it-should-not )" "1"
rigAssert "control: a trace naming the clone file alone reads as clean" "$( rigField "$rigSaidClean" parsed-what-it-should-not )/$( rigField "$rigSaidClean" parsed-what-it-must )" "0/1"

if [ "$rigFails" -ne 0 ] ; then echo "⛔ ENSURE-CLONE LOAD CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1 ; fi
echo "ENSURE_CLONE_LOAD: OK ($rigPasses assertions, offline, two traced calls)"
