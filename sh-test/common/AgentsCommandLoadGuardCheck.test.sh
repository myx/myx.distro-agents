#!/usr/bin/env bash
## Behavioural check that no load guard asks `type` about a command. A console launcher of the same name sits on PATH and satisfies `type`, so the file that defines
## the function is never loaded and the launcher runs in its place. A guard on a command (the name of a .fn.sh file) uses `declare -F`; a guard on a function of a
## decl.include keeps `type`, since no file on PATH carries its name. The command names are every .fn.sh of the family, taken by a find. Held:
##   1. THE SEARCH CAN FAIL: a planted fixture's `type` guards on a command are reported, one row each
##   2. A `declare -F` guard, a `type` guard on a decl.include function and a comment are not reported
##   3. THE TREE IS CLEAN: no shell file of sh-lib, sh-scripts or sh-test holds such a guard
## Offline; only the rig's own tree is written.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCommandLoadGuardCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigNames="$( find "$MDLT_ORIGIN"/myx/myx.distro-* "$MDLT_ORIGIN/myx/myx.common" -name '*.fn.sh' | sed 's|.*/||;s|\.fn\.sh$||' | grep -x '[A-Za-z0-9._-]*' | sort -u | tr '\n' '|' )"
case "|$rigNames" in
	*'|DistroAgentsTools|'*) : ;;
	*) rigRefuse "the command names were not read from $MDLT_ORIGIN/myx" ;;
esac
rigType="type([[:space:]]+-[A-Za-z]+)*[[:space:]]+\"?(${rigNames%|})\"?"
rigGuard="(^|[;&|({[:space:]])$rigType[[:space:]][^|;]*\\|\\|[[:space:]]*(\\.[[:space:]]|source[[:space:]]|\\{)|(^|[;&|({[:space:]])(if|!)[[:space:]]+(![[:space:]]+)?$rigType([^A-Za-z0-9_.-]|\$)"
rigRows(){ ## folder... -- one `<path>:<line>:<text>` row for each guard on a command
	grep -rnE --include='*.sh' --include='*.include' -- "$rigGuard" "$@" | grep -v -E '^[^:]*:[0-9]+:[[:space:]]*#'
}

echo "-- 1. the search can fail --"
mkdir -p "$rigTmp/bad" "$rigTmp/good"
printf 'type %s > /dev/null 2>&1 || . "$1"\n\t{ type %s >/dev/null 2>&1 || { . "$1" ; } ; }\nif ! type %s > /dev/null 2>&1 ; then . "$1" ; fi\n' \
	DistroAgentsTools DistroAgentsItems DistroSourceTools > "$rigTmp/bad/planted.include"
rigAssert "each planted guard is reported" "$( rigRows "$rigTmp/bad" | grep -c . )" 3

echo "-- 2. what is not reported --"
printf 'declare -F %s > /dev/null 2>&1 || . "$1"\ntype %s > /dev/null 2>&1 || . "$1"\n## type %s > /dev/null 2>&1 || . "$1"\n' \
	DistroAgentsTools AgentsToolsActingMember DistroAgentsTools > "$rigTmp/good/quiet.include"
rigAssert "nothing is reported" "$( rigRows "$rigTmp/good" )" ""

echo "-- 3. the tree is clean --"
rigFound="$( rigRows "$rigPackage/sh-lib" "$rigPackage/sh-scripts" "$rigPackage/sh-test" )"
rigAssert "no load guard asks type about a command$( [ -z "$rigFound" ] || printf '\n%s' "${rigFound//$rigPackage\//}" )" "$( printf '%s' "$rigFound" | grep -c . )" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ COMMAND LOAD GUARD CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'COMMAND_LOAD_GUARD: OK (%d assertions, offline)\n' "$rigPass"
