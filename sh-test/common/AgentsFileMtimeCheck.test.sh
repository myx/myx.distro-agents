#!/usr/bin/env bash
## Behavioural check of AgentsToolsFileMtimeInto (AgentsTools.FileMtime.include), the one mtime reading of the package. Held:
##   1. a file's mtime is its epoch
##   2. an absent file leaves the variable empty and returns 1
## Offline: a file under its own temp folder.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsFileMtimeCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigLib="$( LC_ALL=C grep -l '^AgentsToolsFileMtimeInto()' "$rigPkg"/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigLib" ] || { echo "⛔ ERROR: no include of the package defines AgentsToolsFileMtimeInto -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigLib" || exit 1
## 2020-01-02 03:04:05 UTC, the one epoch every row expects.
rigFile="$rigTmp/dated.md"
: > "$rigFile" && TZ=UTC touch -t 202001020304.05 "$rigFile" || exit 1
rigRead(){ ## path -- the value the function gives and its status
	( readGot="unset" ; AgentsToolsFileMtimeInto readGot "$1" && printf '%s 0' "$readGot" || printf '%s %s' "$readGot" "$?" )
}

echo "-- 1. a file --"
rigAssert "a file's mtime is its epoch" "$( rigRead "$rigFile" )" "1577934245 0"

echo "-- 2. no value, never a wrong one --"
rigAssert "an absent file: empty, 1" "$( rigRead "$rigTmp/absent.md" )" " 1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ FILE MTIME CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'FILE_MTIME: OK (%d assertions, offline)\n' "$rigPass"
