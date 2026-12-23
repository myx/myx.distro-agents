#!/usr/bin/env bash
## Behavioural check on the lookup from a CDCI project to its products, run rather than read, over a small workspace of three projects: a project belongs to a product by `Declares: magic-team:product:<id>` in its own
## `project.inf`, and the rig reads that through the distro door (`AgentsToolsDistroDoor`), nothing kept. Held:
##   1. the rows `<project id> <product id>` of the workspace: the id is read whole, up to the next colon, so a token with more after the id gives the id, and `rmm20` is no `rmm2`; a token with `--` in front
##      (an opt-out) gives no row; a declare of another family gives none; each row once
##   2. the products of one project: its ids by name, none for a project that declares none (rc 0), and none for a name that is no project
##   3. a workspace the door cannot read gives a failure, not an empty answer: an unreadable project is not a project in no product
## Offline; only the check’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigProductLookupCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/temp" "$rigWs/source/myx/proj.one" "$rigWs/source/myx/proj.two" "$rigWs/source/myx/proj.three" "$rigTmp/home"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: \\\n\tmagic-team:product:rmm2 \\\n\tmagic-team:product:alpha:extra \\\n\tmagic-team:product:rmm2 \\\n\tmagic-team:team-member:skillset/x:*\n' > "$rigWs/source/myx/proj.one/project.inf"
printf 'Name: myx/proj.two\nDeclares: \\\n\tmagic-team:product:rmm20 \\\n\t--magic-team:product:rmm2\n' > "$rigWs/source/myx/proj.two/project.inf"
printf 'Name: myx/proj.three\nKeywords: nothing\n' > "$rigWs/source/myx/proj.three/project.inf"
rigRun(){ ## workspace, function and words... -- one call of the lookup as a clean child; stdout in out, stderr in err
	local runWs="$1" ; shift
	( cd "$rigTmp" && env -i HOME="$rigTmp/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MMDAPP="$rigWs" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigProducts.decl.include" && "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}

echo "-- 1. the rows of the workspace --"
rigRun "$rigWs" AgentsToolsRigProductRows "$rigWs"
rigAssert "each project with the ids it declares, the id whole, once, in order, and nothing for an opt-out or another family" "$rigRc $( tr '\n' ',' < "$rigTmp/out" )" "0 myx/proj.one alpha,myx/proj.one rmm2,myx/proj.two rmm20,"

echo "-- 2. the products of one project --"
rigRun "$rigWs" AgentsToolsRigProductsOf "$rigWs" myx/proj.one
rigAssert "a project that declares two: both ids" "$rigRc $( tr '\n' ',' < "$rigTmp/out" )" "0 alpha,rmm2,"
rigRun "$rigWs" AgentsToolsRigProductsOf "$rigWs" myx/proj.two
rigAssert "rmm20 is a product of its own and gives no rmm2" "$rigRc $( tr '\n' ',' < "$rigTmp/out" )" "0 rmm20,"
rigRun "$rigWs" AgentsToolsRigProductsOf "$rigWs" myx/proj.three
rigAssert "a project that declares none: nothing, and 0" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"
rigRun "$rigWs" AgentsToolsRigProductsOf "$rigWs" myx/no.such
rigAssert "a name that is no project: nothing, and 0" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"

echo "-- 3. a workspace the door cannot read --"
rigRun "$rigTmp/nothing-here" AgentsToolsRigProductRows "$rigTmp/nothing-here"
rigAssert "a failure, and no row" "$( [ "$rigRc" != 0 ] && echo failed ) $( wc -c < "$rigTmp/out" | tr -d ' ' )" "failed 0"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
