#!/usr/bin/env bash
## Behavioural check of the kept keys of the open records (AgentsToolsPendingKeys, sh-lib/questions/AgentsTools.PendingPaths.include), the
## lookup a Wait round makes of every post it reads. A shim first on PATH counts each stat, date, grep and awk it starts. Held:
##   1. CONTROL: `ids` names each record holding a wanted line, `has` answers 0 for a held line and 1 for none; the walk asks no stat or date.
##   2. A LOOK AT A STORE THAT DID NOT MOVE reads the kept list: one awk, and no stat, date or grep.
##   3. A RECORD ADDED moves the store, and the next look names it.
##   4. A RECORD THAT LANDS DURING A WALK is named by the next look: the list that walk kept is not trusted.
##   5. `has` over a list longer than a pipe holds, matched on its first row, reads its producer to the end: no write error.
##   6. `values` names each value a header field holds, once each; the same field in a body is no header.
## Red before the change: 1 and 2 count a stat a look, and 5 reports a write into a closed pipe.
## Offline: a rig workspace of this check alone; nothing is requested.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigLib="$( LC_ALL=C grep -l '^AgentsToolsPendingKeys()' "$rigPkg"/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigLib" ] || rigRefuse "no include of the package defines AgentsToolsPendingKeys"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPendingKeysWorkCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigStore="$rigTmp/ws/.local/agents/pending"
mkdir -p "$rigStore" "$rigTmp/ws/.local/temp" "$rigTmp/bin" || exit 1
## THE SHIM: each call is one line of `calls`, then the real tool runs. grep lands a record in the store after its walk where RIG_LAND names one.
for rigTool in stat date grep awk ; do
	rigReal="$( command -v "$rigTool" )" || rigRefuse "no $rigTool on PATH to hand the calls to"
	printf '#!/bin/sh\nprintf "%%s\\n" %s >> "%s/calls"\n' "$rigTool" "$rigTmp" > "$rigTmp/bin/$rigTool"
	if [ "$rigTool" = grep ] ; then
		printf '"%s" "$@" ; rigRc=$?\n[ -z "${RIG_LAND:-}" ] || { printf -- "---\\nquestion-ts: 1700000009.000009\\n---\\n" > "$RIG_LAND" ; sleep 1 ; }\nexit $rigRc\n' "$rigReal" >> "$rigTmp/bin/$rigTool"
	else
		printf 'exec "%s" "$@"\n' "$rigReal" >> "$rigTmp/bin/$rigTool"
	fi
	chmod +x "$rigTmp/bin/$rigTool"
done
rigRecord(){ ## id, question ts, thread ts
	printf -- '---\nstatus: reply-pending\nquestion-ts: %s\nthread-ts: %s\n---\n' "$2" "$3" > "$rigStore/$1.md"
}
rigLook(){ ## has|ids, line... -- its answer, then `rc=<rc>`; the calls it made are in calls, its stderr in look.err
	: > "$rigTmp/calls"
	( cd "$rigTmp/ws" && env PATH="$rigTmp/bin:$PATH" MMDAPP="$rigTmp/ws" bash -c 'trap "" PIPE
		. "$1" || exit 9
		shift ; AgentsToolsPendingKeys "$@" ; printf "rc=%s\n" "$?"' rig "$rigLib" "$@" ) 2> "$rigTmp/look.err" | LC_ALL=C tr '\n' ' '
}
rigCalls(){ LC_ALL=C awk '{ callCount[$1]++ ; } END { printf "stat=%d date=%d grep=%d awk=%d", callCount["stat"], callCount["date"], callCount["grep"], callCount["awk"] ; }' "$rigTmp/calls" ; }

echo "-- 1. control: ids and has answer from a walk, which asks no stat or date --"
rigRecord ask-a 1700000001.000001 1700000000.000001
rigRecord ask-b 1700000002.000002 1700000000.000001
touch -t 202001010000 "$rigStore"
rigAssert "ids of a thread names both its records" "$( rigLook ids 'thread-ts: 1700000000.000001' )" "ask-a ask-b rc=0 "
rigAssert "the walk asks no stat or date" "$( rigCalls | LC_ALL=C awk '{ print $1, $2 ; }' )" "stat=0 date=0"
rigAssert "has of a held line is 0" "$( rigLook has 'question-ts: 1700000002.000002' )" "rc=0 "
rigAssert "has of a line no record holds is 1" "$( rigLook has 'question-ts: 1700000099.000099' )" "rc=1 "

echo "-- 2. a look at a store that did not move reads the kept list --"
rigAssert "has of a held line is 0" "$( rigLook has 'question-ts: 1700000001.000001' )" "rc=0 "
rigAssert "one awk, and no stat, date or grep" "$( rigCalls )" "stat=0 date=0 grep=0 awk=1"

echo "-- 3. a record added is named by the next look --"
rigRecord ask-c 1700000003.000003 1700000000.000003
rigAssert "ids of its thread names it" "$( rigLook ids 'thread-ts: 1700000000.000003' )" "ask-c rc=0 "

echo "-- 4. a record that lands during a walk is named by the next look --"
rigRecord ask-d 1700000004.000004 1700000000.000004
## The store's own change is a second old, so the walk below is the only thing that can make its list untrustworthy.
sleep 1
rigAssert "the walk that the record lands in answers as it read" "$( RIG_LAND="$rigStore/ask-landed.md" rigLook has 'question-ts: 1700000004.000004' )" "rc=0 "
rigAssert "the next look names the landed record" "$( rigLook ids 'question-ts: 1700000009.000009' )" "ask-landed rc=0 "

echo "-- 5. has over a list longer than a pipe holds reads its producer to the end --"
rigAt=0
while [ "$rigAt" -lt 2000 ] ; do
	rigRecord "aaa-$(( 10000 + rigAt ))" "1700001000.$(( 100000 + rigAt ))" "1700002000.$(( 100000 + rigAt ))"
	rigAt=$(( rigAt + 1 ))
done
rigAssert "control: the records hold more than a pipe does" "$( [ "$( cat "$rigStore"/*.md | LC_ALL=C wc -c | LC_ALL=C tr -d ' ' )" -gt 131072 ] && echo longer )" longer
rigAssert "has of the first row's line is 0" "$( rigLook has 'question-ts: 1700001000.100000' )" "rc=0 "
rigAssert "and no write error is reported" "$( LC_ALL=C awk 'tolower( $0 ) ~ /write error|broken pipe/ { errorCount++ ; } END { print errorCount + 0 ; }' "$rigTmp/look.err" )" 0

echo "-- 6. values: each value of a header field, once each --"
printf -- '---\nstatus: reply-pending\nsession-id: rig-one\n---\n\nsession-id: rig-body\n' > "$rigStore/ask-v1.md"
printf -- '---\nstatus: reply-pending\nsession-id: rig-one\n---\n' > "$rigStore/ask-v2.md"
printf -- '---\nstatus: reply-pending\nsession-id: rig-two\n---\n' > "$rigStore/ask-v3.md"
rigAssert "the sessions of the open records, once each, and never a body line" "$( rigLook values 'session-id: ' )" "rig-one rig-two rc=0 "

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ PENDING KEYS WORK CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'PENDING_KEYS_WORK: OK (%d assertions, offline)\n' "$rigPass"
