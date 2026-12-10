#!/usr/bin/env bash
## Check on the instrument AgentsShellLocaleScan.sh, which lists the breaches of shell.md's locale and range rules (`utf8-is-the-baseline`,
## `locale-pin-only-where-it-decides`, `one-case-range-needs-care`, `no-raw-high-bytes-in-patterns`). Held:
##   1. THE INSTRUMENT. On the made cases of check-fixtures/shell-locale-scan.cases.txt the scan names each shape it must find, by class and line,
##      and passes over each shape it must not: a pin a range depends on, a pin on sort and tr, a declared LC_ALL, a comment, a plain range.
##   2. THE TREE IS READ. A scan of the package reads its files, or this check refuses to report. The classes it found are printed, not judged.
## Offline: it writes nothing but its own rig.
set -u

rigHere="$( cd "${BASH_SOURCE%/*}" && pwd -P )"
rigPkg="$( cd "$rigHere/../.." && pwd -P )"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set, so this rig has no place to live}"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsShellLocaleScanCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}

echo "-- 1. the scan names each made shape by class and line, and passes over the others --"
mkdir -p "$rigTmp/rig/sh-lib/cases" || exit 1
cp "$rigPkg/sh-test/check-fixtures/shell-locale-scan.cases.txt" "$rigTmp/rig/sh-lib/cases/cases.include" || exit 1
bash "$rigHere/AgentsShellLocaleScan.sh" "$rigTmp/rig" > "$rigTmp/rows.txt" 2> "$rigTmp/rows.err" ; rigRc=$?
rigAssert "the scan ends 0 and says nothing on stderr" "$rigRc:$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/rows.err" )" "0:0"
rigAssert "a pin on cksum and on wc -l is noise" "$( LC_ALL=C awk -F'\t' '$1 == "locale-noise" { sub( /.*:/, "", $2 ) ; printf "%s ", $2 ; }' "$rigTmp/rows.txt" )" "1 19 "
rigAssert "a pin on an ASCII awk, a fixed-string grep and a many-line ASCII awk is named" "$( LC_ALL=C awk -F'\t' '$1 == "locale-ascii-pattern" { sub( /.*:/, "", $2 ) ; printf "%s ", $2 ; }' "$rigTmp/rows.txt" )" "2 5 13 "
rigAssert "both cases spelled out is a spelled range" "$( LC_ALL=C awk -F'\t' '$1 == "spelled-range" { sub( /.*:/, "", $2 ) ; printf "%s ", $2 ; }' "$rigTmp/rows.txt" )" "9 "
rigAssert "one case spelled out is its own class" "$( LC_ALL=C awk -F'\t' '$1 == "spelled-one-case" { sub( /.*:/, "", $2 ) ; printf "%s ", $2 ; }' "$rigTmp/rows.txt" )" "10 "
rigAssert "a raw high byte in a bracket is named" "$( LC_ALL=C awk -F'\t' '$1 == "raw-high-byte" { sub( /.*:/, "", $2 ) ; printf "%s ", $2 ; }' "$rigTmp/rows.txt" )" "12 "
rigAssert "nothing else is a row: a range pin, -i, sort, tr, a declared LC_ALL, a comment, a plain range, a many-line awk with a range" "$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/rows.txt" )" "8"
rigAssert "the summary counts the pins the locale does change" "$( bash "$rigHere/AgentsShellLocaleScan.sh" "$rigTmp/rig" --summary | LC_ALL=C awk '$2 == "=pin-needed" { print $3 ; }' )" "5"
bash "$rigHere/AgentsShellLocaleScan.sh" "$rigTmp/none" > /dev/null 2> "$rigTmp/none.err" ; rigRc=$?
rigAssert "a tree that is not there is an error, never an empty result" "$rigRc:$( LC_ALL=C grep -c 'no tree at' "$rigTmp/none.err" )" "1:1"

echo "-- 2. the package tree is read --"
bash "$rigHere/AgentsShellLocaleScan.sh" "$rigPkg" --summary > "$rigTmp/tree.txt" 2> "$rigTmp/tree.err" ; rigRc=$?
rigFiles="$( LC_ALL=C awk '$2 == "=file" { print $3 ; }' "$rigTmp/tree.txt" )"
[ "$rigRc" = 0 ] && [ "${rigFiles:-0}" -gt 0 ] || { echo "⛔ ERROR: the scan read no file of $rigPkg (rc $rigRc) -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "the scan of the package ends 0, having read its files" "$rigRc" "0"
LC_ALL=C awk '$2 !~ /^=/ { print "  found: " $2 " " $3 ; }' "$rigTmp/tree.txt"

[ "$rigFails" = 0 ] || { echo "⛔ SHELL LOCALE SCAN CHECK FAILED: $rigFails assertion(s)" >&2 ; exit 1 ; }
echo "SHELL_LOCALE_SCAN: OK ($rigPasses assertions, offline)"
