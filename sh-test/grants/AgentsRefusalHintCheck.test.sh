#!/usr/bin/env bash
## Check that the refusal hint names the ask, the way to the grant and the closed route, counted once each.
## Offline: reads the grants declaration; writes nothing.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigGrants="${RIG_GRANTS:-$rigPackage/sh-lib/grants/AgentsTools.PermissionPosts.decl.include}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigGrants" ] || rigRefuse "the grants declaration is not where the check resolves it: $rigGrants"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCount(){ ## file, phrase -- the count of lines that carry it
	awk -v wantText="$2" '{ if ( index( $0, wantText ) ) { countHit++ ; } ; } END { print countHit + 0 ; }' "$1"
}

echo "-- 1. control: the declaration is read, and its refusal lead is found --"
rigAssert "the declaration carries its refusal lead" "$( rigCount "$rigGrants" 'This is a refusal, not a verdict' )" 1

echo "-- 2. the refusal hint tells a member the way to the call is its grant --"
rigAssert "the declaration carries the way-to-the-grant sentence" "$( rigCount "$rigGrants" 'The way to this call is its grant' )" 1

echo "-- 3. the refusal hint forbids another route to the refused call --"
rigAssert "the declaration carries the no-other-route sentence" "$( rigCount "$rigGrants" 'A refused call stays refused until its grant lands, and the same thing is never reached by another tool or route.' )" 1

echo "-- 4. control: the count is none where absent --"
rigAssert "control: a phrase the declaration does not carry counts none" "$( rigCount "$rigGrants" 'no such phrase stands in this declaration' )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	printf 'RESULT: FAIL (%s passed, %s failed)\n' "$rigPassCount" "$rigFailCount" ; exit 1
fi
printf 'RESULT: PASS (%s assertions)\n' "$rigPassCount"
