#!/usr/bin/env bash
## Behavioural check on the variables shell callers pass to the package's awk program files. An awk file whose variables were renamed breaks every caller that
## still passes the old names, silently: awk reads an unset variable as empty, so a routine start read no key at all. One scanner (AgentsAwkCallerVarsScan.awk)
## reads every shell file of the package, taken by a glob and never a typed list. Held:
##   1. THE SCANNER CAN FAIL: a constructed caller that passes a name its awk file never mentions is reported, once, naming the variable
##   2. A VARIABLE THE FILE DOES READ, and an awk builtin, are not reported
##   3. A COMMAND THAT NAMES ITS PROGRAM BY A VARIABLE IS LEFT ALONE, since its text is not known
##   4. THE TREE IS CLEAN: no shell file of sh-lib, sh-scripts or sh-test passes a variable that none of its awk program files mentions
## Offline; only the rig's own tree is written.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigScan="$rigPackage/sh-test/AgentsAwkCallerVarsScan.awk"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigScan" ] || rigRefuse "the scanner is not at $rigScan"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsAwkCallerVarsCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
## The map of awk files by name, from a glob of the package.
for rigFile in "$rigPackage"/sh-lib/*.awk "$rigPackage"/sh-lib/*/*.awk "$rigPackage"/sh-test/*.awk "$rigPackage"/sh-test/*/*.awk ; do
	[ -f "$rigFile" ] && printf '%s\t%s\n' "${rigFile##*/}" "$rigFile"
done > "$rigTmp/map.tsv"
[ -s "$rigTmp/map.tsv" ] || rigRefuse "the package holds no awk file by that glob"
rigKnown="$( head -n 1 "$rigTmp/map.tsv" | cut -f 1 )"
rigScanOne(){ ## file
	MAPFILE="$rigTmp/map.tsv" LC_ALL=C awk -f "$rigScan" "$1" 2> /dev/null
}

echo "-- 1. the scanner can fail --"
printf '%s\n' "x=\"\$( awk -v wrongOne=1 \\" "	-f \"/p/$rigKnown\" input )\"" > "$rigTmp/bad.sh"
rigAssert "a name the awk file never mentions is reported, once" "$( rigScanOne "$rigTmp/bad.sh" | grep -c -- '-v wrongOne ' )" "1"

echo "-- 2. a name the file reads, and a builtin --"
rigRead="$( grep -o -E '[A-Za-z][A-Za-z0-9]{3,}' "$( head -n 1 "$rigTmp/map.tsv" | cut -f 2 )" | head -n 1 )"
printf '%s\n' "awk -v $rigRead=1 -v OFS=x -f \"/p/$rigKnown\" input" > "$rigTmp/good.sh"
rigAssert "nothing is reported" "$( rigScanOne "$rigTmp/good.sh" | wc -l | tr -d ' ' )" "0"

echo "-- 3. a program named by a variable --"
printf '%s\n' 'awk -v wrongTwo=1 -f "$rigProgram" input' > "$rigTmp/var.sh"
rigAssert "the command is left alone" "$( rigScanOne "$rigTmp/var.sh" | wc -l | tr -d ' ' )" "0"

echo "-- 4. the tree is clean --"
rigPopulation=()
for rigFile in "$rigPackage"/sh-lib/*.include "$rigPackage"/sh-lib/*/*.include "$rigPackage"/sh-scripts/*.sh "$rigPackage"/sh-test/*.sh "$rigPackage"/sh-test/*/*.sh ; do
	[ -f "$rigFile" ] && rigPopulation+=( "$rigFile" )
done
rigAssert "the population is read, not none" "$( [ "${#rigPopulation[@]}" -gt 100 ] && printf many || printf few )" many
rigFound=""
for rigFile in "${rigPopulation[@]}" ; do
	rigFound="$rigFound$( rigScanOne "$rigFile" )"$'\n'
done
rigFound="$( printf '%s' "$rigFound" | sed '/^$/d' )"
rigAssert "no caller passes a variable its awk files never mention$( [ -z "$rigFound" ] || printf '\n%s' "$rigFound" )" "$( printf '%s' "$rigFound" | grep -c . || : )" "0"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ AWK CALLER VARS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'AWK_CALLER_VARS: OK (%d assertions, offline)\n' "$rigPass"
