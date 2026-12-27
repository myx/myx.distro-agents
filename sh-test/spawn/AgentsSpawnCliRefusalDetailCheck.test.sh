#!/usr/bin/env bash
## Behavioural check on the spawn CLI resolver's detail: a missing preset leaves its original error in the
## detail file and returns its own status; an actually unset tier still reports the no-tier case.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnCliRefusalDetailCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigNoTier="$rigTmp/notier"
rigDetail="$rigTmp/detail"
mkdir -p "$rigWs/.local/.agents" "$rigNoTier/.local/.agents" || exit 1
printf 'SPAWN_TIER_NORMAL=missing-preset\n' > "$rigWs/.local/.agents/magic-team.agent.env" || exit 1
rigPass=0 rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigResolve(){ ## workspace, spawn preset, spawn settings workspace -- "cli<TAB>status<TAB>detail-size"
	rigOut=""
	: > "$rigDetail"
	rigOut="$( cd "$1" && env -i HOME="$rigTmp" PATH="$PATH" MMDAPP="$1" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp" MDAT_SPAWN_PRESET="$2" \
		MDAT_SPAWN_SETTINGS_WORKSPACE="$3" D18_DETAIL="$rigDetail" bash -c '
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.ReviewFlowReviewCliSetting.decl.include" || exit 9
			rigResolved="$( AgentsToolsReviewFlowReviewCliResolved "" "$D18_DETAIL" )" ; rigStatus=$?
			printf "%s\t%s\t%s" "$rigResolved" "$rigStatus" "$( [ -s "$D18_DETAIL" ] && wc -c < "$D18_DETAIL" | tr -d " " || printf 0 )"
		' )"
	printf '%s' "$rigOut"
}

echo "-- a tier naming a missing preset keeps its original error as detail --"
rigGot="$( rigResolve "$rigWs" "" "$rigWs" )"
rigAssert "the resolver returns none with status 2" "$( printf '%s' "$rigGot" | cut -f1-2 )" "none"$'\t'"2"
rigAssert "the detail names the missing preset" "$( grep -c 'missing-preset' "$rigDetail" )" 1
rigAssert "the detail names the paying workspace" "$( grep -c -F "$rigWs" "$rigDetail" )" 1

echo "-- a workspace with no tier still reports the no-tier detail --"
rigGot="$( rigResolve "$rigWs" "" "$rigNoTier" )"
rigAssert "the resolver returns none with status 1" "$( printf '%s' "$rigGot" | cut -f1-2 )" "none"$'\t'"1"
rigAssert "the detail says no tier is set" "$( grep -c 'no tier is set' "$rigDetail" )" 1

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SPAWN CLI REFUSAL DETAIL CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'SPAWN_CLI_REFUSAL_DETAIL: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
