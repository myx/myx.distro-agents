#!/usr/bin/env bash
## Behavioural check of AgentsToolsFileMtimeInto (AgentsTools.FileMtime.include), the one mtime reading of the package. Held:
##   1. under a GNU stat, with OSTYPE linux-gnu, a file's mtime is its epoch
##   2. with this host's real stat and its own OSTYPE, the same epoch
##   3. an absent file, and a form the stat does not take, leave the variable empty and return 1
## Control: the old `stat -f %m || stat -c %Y` retry, under the same GNU stat, captures no number.
## Red before the change: every site read through that retry, which on Linux captures the file-system block before the epoch.
## Offline: a file and a stand-in GNU stat of this check alone, under its own temp folder.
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
. "$rigPkg/sh-lib/common/AgentsTools.FileMtime.include" || exit 1
mkdir -p "$rigTmp/bin" || exit 1
## 2020-01-02 03:04:05 UTC, the one epoch every row expects.
rigFile="$rigTmp/dated.md"
: > "$rigFile" && TZ=UTC touch -t 202001020304.05 "$rigFile" || exit 1
## GNU stat as Linux has it: -f is file-system mode, so '%m' is one more path, and -c %Y gives the epoch of the rig file.
cat > "$rigTmp/bin/stat" <<'FAKE'
#!/bin/sh
fakeRc=0
case "$1" in
	-f)
		shift
		for fakeOperand in "$@" ; do
			if [ -e "$fakeOperand" ] ; then
				printf '  File: "%s"\n    ID: 2c3a6f1e00000000 Namelen: 255     Type: ext2/ext3\nBlock size: 4096       Fundamental block size: 4096\nBlocks: Total: 1  Free: 1  Available: 1\nInodes: Total: 1  Free: 1\n' "$fakeOperand"
			else
				printf "stat: cannot read file system information for '%s': No such file or directory\n" "$fakeOperand" >&2 ; fakeRc=1
			fi
		done
		;;
	-c)
		[ "$2" = %Y ] || exit 1
		shift 2
		for fakeOperand in "$@" ; do
			if [ -e "$fakeOperand" ] ; then printf '%s\n' 1577934245 ; else printf "stat: cannot stat '%s': No such file or directory\n" "$fakeOperand" >&2 ; fakeRc=1 ; fi
		done
		;;
	*) exit 1 ;;
esac
exit "$fakeRc"
FAKE
chmod +x "$rigTmp/bin/stat" || exit 1
rigGnu="$rigTmp/bin:$PATH"
rigRead(){ ## OSTYPE, PATH, path -- the value the function gives and its status
	( OSTYPE="$1" ; PATH="$2" ; hash -r ; readGot="unset"
	AgentsToolsFileMtimeInto readGot "$3" && printf '%s 0' "$readGot" || printf '%s %s' "$readGot" "$?" )
}
rigOldChain(){ ## PATH, path -- the old retry, as AgentsTools.CleanupSweep.include read an entry
	( PATH="$1" ; hash -r ; sweepPath="$2"
	sweepMtime="$( stat -f %m "$sweepPath" 2> /dev/null || stat -c %Y "$sweepPath" 2> /dev/null )" || sweepMtime=""
	case "$sweepMtime" in ''|*[!0123456789]*) printf 'no number: %s' "$sweepMtime" ;; *) printf 'number' ;; esac )
}

echo "-- control: the stand-in is a GNU stat --"
rigAssert "the old retry under it captures the file-system block, no number" "$( rigOldChain "$rigGnu" "$rigFile" | LC_ALL=C sed -n '1s/:.*//p' )" "no number"

echo "-- 1. Linux --"
rigAssert "OSTYPE linux-gnu under a GNU stat gives the epoch" "$( rigRead linux-gnu "$rigGnu" "$rigFile" )" "1577934245 0"

echo "-- 2. this host --"
rigAssert "this host's OSTYPE ($OSTYPE) with its real stat gives the epoch" "$( rigRead "$OSTYPE" "$PATH" "$rigFile" )" "1577934245 0"

echo "-- 3. no value, never a wrong one --"
rigAssert "an absent file under a GNU stat: empty, 1" "$( rigRead linux-gnu "$rigGnu" "$rigTmp/absent.md" )" " 1"
rigAssert "an absent file with the real stat: empty, 1" "$( rigRead "$OSTYPE" "$PATH" "$rigTmp/absent.md" )" " 1"
rigAssert "the BSD form under a GNU stat: empty, 1, no file-system block" "$( rigRead darwin25 "$rigGnu" "$rigFile" )" " 1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ FILE MTIME CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'FILE_MTIME: OK (%d assertions, offline)\n' "$rigPass"
