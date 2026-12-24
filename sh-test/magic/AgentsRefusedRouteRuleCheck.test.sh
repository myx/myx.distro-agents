#!/usr/bin/env bash
## Check that the team files state the refused-call route: a refusal holds until its grant lands,
## and own state goes through its own tool. One grep per sentence, with a both-ways control.
## Offline: reads the two team files in RIG_SKILLSET; writes nothing.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigSkill="${RIG_SKILLSET:-${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/skillset/magic-team/magic-team}"
rigBasic="$rigSkill/magic-team.basic.md"
rigArmed="$rigSkill/magic-team.armed.md"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigBasic" ] || rigRefuse "the team basic file is not where the check resolves it: $rigBasic"
[ -f "$rigArmed" ] || rigRefuse "the team armed file is not where the check resolves it: $rigArmed"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCount(){ ## file, statement
	grep -c -F -- "$2" "$1" || :
}

echo "-- 1. control: both files are read, and a line known to be in each is found --"
rigAssert "the basic file carries its refused-act rule" "$( rigCount "$rigBasic" 'A refused act stays refused by every route' )" 1
rigAssert "the armed file carries its CheckList rule" "$( rigCount "$rigArmed" 'work queue is its `CheckList`' )" 1

echo "-- 2. the tightened rule and the own-state rule stand in the team files --"
rigAssert "basic: the refusal holds until a grant lands" "$( rigCount "$rigBasic" 'A refused act stays refused by every route until a grant lands' )" 1
rigAssert "basic: own state goes through its own tool, never a state file" "$( rigCount "$rigBasic" 'A member reads and writes its own state through its own tool, never through a state file' )" 1
rigAssert "armed: never reach the same thing by another route" "$( rigCount "$rigArmed" 'never reach the same thing by another tool, command or route' )" 1
rigAssert "armed: a refused path, state file or own-state file holds until its grant" "$( rigCount "$rigArmed" 'A refused read or write of a path, a state file or an own-state file stays refused' )" 1
rigAssert "armed: the CheckList is read and written only through its tool" "$( rigCount "$rigArmed" 'read and written only through the `CheckList` tool.' )" 1

echo "-- 3. control: the sentence is found where written, absent where absent --"
rigPresent='A refused act stays refused by every route until a grant lands'
rigAbsent='no such sentence here'
rigAssert "control: the refused-act sentence is found where written" "$( grep -c -F -- 'A refused act stays refused by every route until a grant lands' <<< "$rigPresent" || : )" 1
rigAssert "control: the refused-act sentence is absent where absent" "$( grep -c -F -- 'A refused act stays refused by every route until a grant lands' <<< "$rigAbsent" || : )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	printf 'RESULT: FAIL (%s passed, %s failed)\n' "$rigPassCount" "$rigFailCount" ; exit 1
fi
printf 'RESULT: PASS (%s assertions)\n' "$rigPassCount"
