#!/usr/bin/env bash
## Behavioural check on AgentDispatcherTools --spawn-run option order.
## --spawn-settings-workspace <name> before --routine <selector> must reach the same spawn-session call as after it.
## A call with no --routine still refuses, names --routine and creates nothing.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigInclude="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.CoordinatorSpawn.decl.include"
[ -f "$rigInclude" ] || { echo "⛔ ERROR: the coordinator spawn include is missing at $rigInclude" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnRunOrderCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigHolds(){ case "$1" in *"$2"*) printf yes ;; *) printf no ;; esac ; }
rigOptionValue(){ ## args file, option with a following value
	LC_ALL=C awk -v wanted="$2" 'previous == wanted { print ; exit } { previous = $0 }' "$1"
}
rigRoot="$rigTmp/root"
mkdir -p "$rigRoot/.local/agents/spawned" "$rigRoot/.local/agents/sessions"
rigBefore="$( find "$rigRoot/.local" -type f | LC_ALL=C sort )"
rigRunSpawn(){ ## case-name, arguments to AgentsToolsCoordinatorSpawn --spawn-run
	local rigCase="$1" ; shift
	(
		export MMDAPP="$rigRoot"
		unset MDAT_MMDAPP_IMPLIED MDAT_SPAWN_AGENT MDAT_SPAWN_SESSION_ID
		. "$rigInclude" || exit 90
		DistroAgentsDispatcher(){
			printf '%s\n' "$@" > "$rigTmp/$rigCase.args"
			printf 'SPAWN-SESSION\n'
		}
		AgentsToolsCoordinatorSpawn --spawn-run "$@"
	) > "$rigTmp/$rigCase.out" 2> "$rigTmp/$rigCase.err"
	printf '%s\n' "$?" > "$rigTmp/$rigCase.rc"
}

echo "-- --spawn-settings-workspace resolves the session form before or after --routine --"
rigRunSpawn before --spawn-settings-workspace ws-payer --routine rig.order
rigRunSpawn after --routine rig.order --spawn-settings-workspace ws-payer
rigAssert "the payer before --routine reaches --spawn-session" "$( cat "$rigTmp/before.rc" )" "0"
rigAssert "the payer after --routine reaches --spawn-session" "$( cat "$rigTmp/after.rc" )" "0"
rigAssert "both orders return the same result" "$( cat "$rigTmp/before.out" )" "$( cat "$rigTmp/after.out" )"
rigAssert "both orders pass the same arguments to --spawn-session" \
	"$( LC_ALL=C sort "$rigTmp/before.args" 2> /dev/null )" "$( LC_ALL=C sort "$rigTmp/after.args" 2> /dev/null )"
rigAssert "both orders pass the same paying workspace" \
	"$( rigOptionValue "$rigTmp/before.args" --spawn-settings-workspace ):$( rigOptionValue "$rigTmp/after.args" --spawn-settings-workspace )" "ws-payer:ws-payer"
rigAssert "both orders pass the same routine selector" \
	"$( rigOptionValue "$rigTmp/before.args" --routine ):$( rigOptionValue "$rigTmp/after.args" --routine )" "rig.order:rig.order"

echo "-- a call with no --routine still refuses and creates nothing --"
rigRunSpawn missing --spawn-settings-workspace ws-payer
rigAssert "the missing routine is refused" "$( cat "$rigTmp/missing.rc" )" "1"
rigAssert "the refusal names --routine" "$( rigHolds "$( cat "$rigTmp/missing.err" )" 'give --routine <selector>' )" "yes"
rigAssert "the missing-routine call reaches no --spawn-session" "$( [ -f "$rigTmp/missing.args" ] && printf called || printf none )" "none"
rigAssert "the missing-routine call creates nothing" "$( find "$rigRoot/.local" -type f | LC_ALL=C sort )" "$rigBefore"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SPAWN RUN ORDER CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'SPAWN_RUN_ORDER: OK (%d assertions, offline)\n' "$rigPass"
