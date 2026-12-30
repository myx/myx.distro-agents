#!/usr/bin/env bash
## Behavioural check that a function body of sh-lib/lazy hands its status to a caller that asks yes or no. Its stub sources the file, and bash 3.2 keeps
## `set -e` on inside a sourced file even below `if`, `!` and `||`, so a closing call left bare ends the whole run at the first "no". Held:
##   1. THE FAULT IS REAL: a planted body with a bare closing call ends the run on bash 3.2, and one closed by `|| return` does not
##   2. THE SEARCH CAN FAIL: it reports the planted body, and is quiet on a closed one and on a body that turns the abort off itself
##   3. THE TREE IS CLEAN: every body that can return a failure closes its call with `|| return`
##   4. A real body answers no, then yes, and the run goes on
## Offline; only the rig's own tree is written.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsLazyBodyStatusCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigBare(){ ## folder -- the name of each body that can return a failure and closes with a bare call
	awk '
		FNR == 1 { if ( canFail && isBare ) print bodyName ; bodyName = FILENAME ; sub( /.*\//, "", bodyName ) ; sub( /\.include$/, "", bodyName ) ; canFail = isBare = 0 ; }
		/return ([1-9]|"?\$)/ && !/set \+e ; return/ { canFail = 1 ; }
		NF { isBare = $0 == bodyName " \"$@\"" ; }
		END { if ( canFail && isBare ) print bodyName ; }
	' "$1"/*.include
}
rigAsk(){ ## folder, function, the argument it refuses, the argument it takes -- what a `set -e` run says of both
	agentsLib="$rigPackage/sh-lib" bash -c '
		set -e
		eval "$2(){ . \"$1/$2.include\" ; }"
		! "$2" s-one "$3" || printf "wrong "
		printf "no "
		if "$2" s-one "$4" ; then printf "yes" ; fi
	' rig "$1" "$2" "$3" "$4" || :
}
mkdir -p "$rigTmp/bad" "$rigTmp/good"
printf '%s\n' 'plantedBody(){' '	[ "$2" = take ] || return 1' '}' 'plantedBody "$@"' > "$rigTmp/bad/plantedBody.include"
printf '%s\n' 'plantedBody(){' '	[ "$2" = take ] || return 1' '}' 'plantedBody "$@" || return' > "$rigTmp/good/plantedBody.include"
printf '%s\n' 'plantedOwn(){' '	[ "$2" = take ] || { set +e ; return 1 ; }' '}' 'plantedOwn "$@"' > "$rigTmp/good/plantedOwn.include"

echo "-- 1. the fault is real --"
case "$BASH_VERSION" in
	3.2.*) rigAssert "a bare closing call ends the run at the first no" "$( rigAsk "$rigTmp/bad" plantedBody drop take )" "" ;;
esac
rigAssert "a call closed by || return hands the no and the yes to the caller" "$( rigAsk "$rigTmp/good" plantedBody drop take )" "no yes"

echo "-- 2. the search can fail --"
rigAssert "the planted body is reported" "$( rigBare "$rigTmp/bad" )" plantedBody
rigAssert "a closed body, and one that turns the abort off itself, are not" "$( rigBare "$rigTmp/good" )" ""

echo "-- 3. the tree is clean --"
ls "$rigPackage"/sh-lib/lazy/*.include > /dev/null 2>&1 || rigRefuse "no body was found in sh-lib/lazy"
rigAssert "every body that can return a failure closes its call with || return" "$( rigBare "$rigPackage/sh-lib/lazy" )" ""

echo "-- 4. a real body --"
rigAssert "a session store question answers no, then yes, and the run goes on" \
	"$( MMDAPP="$rigTmp/ws" rigAsk "$rigPackage/sh-lib/lazy" AgentsToolsSessionStoreSessionKeptChangeIs "$rigTmp/other" "$rigTmp/ws/.local/agents/sessions/s-one/changes/one" )" "no yes"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ LAZY BODY STATUS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'LAZY_BODY_STATUS: OK (%d assertions, offline)\n' "$rigPass"
