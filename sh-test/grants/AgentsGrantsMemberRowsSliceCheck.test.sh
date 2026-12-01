#!/usr/bin/env bash
## Behavioural check on one member's rows of the grants index (AgentsToolsGrantsMemberRows, sh-lib/grants/AgentsTools.Grants.include),
## read on every grant read of a call outside the roots. The index writer keeps a slice a member (`grants.index.by-member/<member>`), and
## the rows are read from it while the index has not moved since it was cut, as AgentsToolsGrantsSessionCheck reads it. Held:
##   1. THE INSTRUMENT. A reader shim records the file it is handed: the whole index is seen when the rows are read from it.
##   2. A FRESH SLICE IS READ, never the whole index, and the rows are exactly the member's rows of the index.
##   3. A SLICE OLDER THAN THE INDEX IS NOT READ: the index is, and the rows are the same.
##   4. A MEMBER WITH NO SLICE: the index is read, and the rows are the same.
##   5. THE WRITER cuts the rows for every member into a slice of their own (`.all`), in the index's order, beside the members' slices.
##   6. THE CEILING PLACE (AgentsToolsGrantsCeilingPlace) reads that slice while it is fresh, never the whole index, with the same answer.
## Offline, on a rig index; the index's own freshness is stubbed, so only the rows' read is measured.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigInclude="$( LC_ALL=C grep -l -E '^AgentsToolsGrantsMemberRows\(\)[{]' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include 2> /dev/null )"
case "$rigInclude" in ''|*$'\n'*) rigRefuse "AgentsToolsGrantsMemberRows is defined in no one include of sh-lib/*/: ${rigInclude:-none}" ;; esac
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsGrantsMemberRowsSliceCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$rigInclude" || rigRefuse "the grants include does not load"
type AgentsToolsGrantsMemberRows > /dev/null 2>&1 || rigRefuse "AgentsToolsGrantsMemberRows is not in $rigInclude"
rigIndex="$rigTmp/grants.index"
## The index freshness is the generator's own question: here the rig's index is the current one.
AgentsToolsGrantsIndexEnsure(){ agentsGrantsIndexFile="$rigIndex" ; agentsGrantsIndexText="" ; return 0 ; }
mkdir -p "$rigTmp/bin" "$rigIndex.by-member" || rigRefuse "the rig folders could not be made"
rigRealCat="$( command -v cat )" || rigRefuse "no cat on PATH"
printf '#!/bin/sh\nfor rigArg in "$@" ; do printf "%%s\\n" "$rigArg" >> "%s/cat.log" ; done\nexec %s "$@"\n' "$rigTmp" "$rigRealCat" > "$rigTmp/bin/cat" && chmod +x "$rigTmp/bin/cat" || rigRefuse "the reader shim could not be written"
PATH="$rigTmp/bin:$PATH"
## Two members and a row for every member, in the index's own shape: `who verb glob pattern from`.
for rigN in $( seq 1 40 ) ; do
	printf 'rig-alpha\tread\t/rig/a/%s/**\t/rig/a/%s/*\tstanding\n' "$rigN" "$rigN"
	printf 'rig-beta\twrite\t/rig/b/%s/**\t/rig/b/%s/*\tstanding\n' "$rigN" "$rigN"
done > "$rigIndex"
printf '*\tread\t/rig/all/**\t/rig/all/*\tstanding\n' >> "$rigIndex"
printf '*\tceiling\t/rig/ro/**\t/rig/ro/*\tread-only\trig-ro-place\n' >> "$rigIndex"
printf 'rig-alpha\ttool\tWebFetch\t*\tfloor\n' >> "$rigIndex"
LC_ALL=C awk -F'\t' '$1 == "rig-alpha" || $1 == "*"' "$rigIndex" > "$rigIndex.by-member/rig-alpha"
rigWant="$( LC_ALL=C awk -F'\t' '$1 == "rig-alpha" { print $2 "\t" $3 "\t" $4 "\t" $5 ; }' "$rigIndex" )"
rigWantBeta="$( LC_ALL=C awk -F'\t' '$1 == "rig-beta" { print $2 "\t" $3 "\t" $4 "\t" $5 ; }' "$rigIndex" )"
rigStamp(){ ## epoch -- a touch -t stamp
	date -r "$1" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$1" +%Y%m%d%H%M.%S
}

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigHanded(){ ## the files the reader shim was handed, one a line
	if [ -s "$rigTmp/cat.log" ] ; then LC_ALL=C sort -u "$rigTmp/cat.log" | LC_ALL=C sed "s#^$rigTmp/##" | LC_ALL=C tr '\n' ' ' ; else printf 'nothing' ; fi
}

echo "-- 1. the instrument: the old shape of the read hands the reader the whole index --"
: > "$rigTmp/cat.log"
cat "$rigIndex" > /dev/null
rigAssert "the reader shim records the index it is handed" "$( rigHanded )" "grants.index "

rigNow="$( date +%s )"
touch -t "$( rigStamp $(( rigNow - 60 )) )" "$rigIndex"
touch -t "$( rigStamp $(( rigNow - 30 )) )" "$rigIndex.by-member/rig-alpha"
echo "-- 2. a fresh slice is read, never the whole index --"
: > "$rigTmp/cat.log"
rigGot="$( AgentsToolsGrantsMemberRows "$rigTmp" rig-alpha )"
rigAssert "the reader was handed the member's slice alone" "$( rigHanded )" "grants.index.by-member/rig-alpha "
rigAssert "the rows are exactly the member's rows of the index" "$rigGot" "$rigWant"

echo "-- 3. a slice older than the index is not read --"
touch -t "$( rigStamp $(( rigNow - 90 )) )" "$rigIndex.by-member/rig-alpha"
: > "$rigTmp/cat.log"
rigGot="$( AgentsToolsGrantsMemberRows "$rigTmp" rig-alpha )"
rigAssert "the reader was handed the index" "$( rigHanded )" "grants.index "
rigAssert "the rows are the same" "$rigGot" "$rigWant"

echo "-- 4. a member with no slice reads the index --"
: > "$rigTmp/cat.log"
rigGot="$( AgentsToolsGrantsMemberRows "$rigTmp" rig-beta )"
rigAssert "the reader was handed the index" "$( rigHanded )" "grants.index "
rigAssert "the rows are the member's rows of the index" "$rigGot" "$rigWantBeta"

echo "-- 5. the writer cuts the rows for every member into their own slice --"
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents/members" || rigRefuse "the rig workspace could not be made"
AgentsToolsSkillsetRootInto(){ printf -v "$1" '%s' "${2%/}/.local/agents/members" ; }
AgentsToolsGrantsIndexText(){ printf '# rig grants index\n' ; cat "$rigIndex" ; printf 'end\n' ; }
AgentsToolsGrantsIndexWrite "$rigWs" || rigRefuse "the index writer failed in the rig"
rigAssert "the slice of every member holds the rows for every member, in the index's order" "$( cat "$rigWs/.local/agents/grants.index.by-member/.all" 2> /dev/null )" "$( LC_ALL=C awk -F'\t' '$1 == "*"' "$rigIndex" )"
rigAssert "...and each member's slice still holds them" "$( LC_ALL=C awk -F'\t' '$1 == "*"' "$rigWs/.local/agents/grants.index.by-member/rig-beta" | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" "2"

echo "-- 6. the ceiling place reads the slice of every member while it is fresh --"
touch -t "$( rigStamp $(( rigNow - 60 )) )" "$rigIndex"
LC_ALL=C awk -F'\t' '$1 == "*"' "$rigIndex" > "$rigIndex.by-member/.all" && touch -t "$( rigStamp $(( rigNow - 30 )) )" "$rigIndex.by-member/.all" || rigRefuse "the slice could not be placed in the rig"
: > "$rigTmp/cat.log"
rigGot="$( AgentsToolsGrantsCeilingPlace "$rigTmp" /rig/ro/x )"
rigAssert "the reader was handed the slice of every member alone" "$( rigHanded )" "grants.index.by-member/.all "
rigAssert "the read-only place is named" "$rigGot" "rig-ro-place"
rigAssert "a path outside every ceiling may be written" "$( AgentsToolsGrantsCeilingPlace "$rigTmp" /rig/elsewhere/x > /dev/null && printf ro || printf writable )" "writable"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ GRANTS MEMBER ROWS SLICE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'GRANTS_MEMBER_ROWS_SLICE: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
