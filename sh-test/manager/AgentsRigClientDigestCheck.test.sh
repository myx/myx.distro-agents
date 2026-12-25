#!/usr/bin/env bash
## Behavioural check on what the configuration digest (`--manager-config-digest workspace`) says of a rig client, run rather than read, as the console runs it. In `rig-client` mode the workspace group `mode`
## carries the URL of the team rig (`MDAT_RIG_URL`, set or missing), the fingerprint of the key the workspace proves itself with (`rig-client-key`) and its public key line (`rig-client-public-key`, its blanks
## written `_` as every digest field has them), each followed by its label as the digest adds it. The console shows them and says to give the public key to the rig’s administrator. Held:
##   1. a rig client with no key and no URL: the three rows are `missing`
##   2. with a key made and a URL set: the URL row is `set` with the URL, the key row with the fingerprint `ssh-keygen` gives, and the public key row with the line of the public key file
##   3. in `just-agents` and `team-rig` mode no row is printed
##   4. the labels of the three rows are declared, and the text of the mode no longer says the remote rig client is not built
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTools" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigKeygen="$( PATH=/usr/bin:/bin command -v ssh-keygen )" || rigRefuse "this machine has no ssh-keygen"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigClientDigestCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/data"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
rigAs(){ ## mode, words... -- one call as a clean child of the workspace: stdout in out, stderr in err
	local asMode="$1" ; shift
	( cd "$rigTmp/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigRow(){ ## key -- the digest row of that key in the group mode, tab-separated words, or none
	awk -F'\t' -v keyName="$1" '$1 == "line" && $2 == "workspace" && $3 == "mode" && $4 == keyName { print ; exit ; }' "$rigTmp/out" | tr '\t' ' ' | grep . || echo none
}

echo "-- 1. no key, no URL --"
rigAs rig-client bash "$rigTools" --manager-config-digest workspace
rigAssert "the digest ends 0" "$rigRc" 0
rigAssert "the URL row is missing" "$( rigRow MDAT_RIG_URL )" "line workspace mode MDAT_RIG_URL missing - Team_Rig_URL"
rigAssert "the key row is missing" "$( rigRow rig-client-key )" "line workspace mode rig-client-key missing - Rig_Client_Key"
rigAssert "the public key row is missing" "$( rigRow rig-client-public-key )" "line workspace mode rig-client-public-key missing - Rig_Client_Public_Key"

echo "-- 2. a key and a URL --"
rigAs rig-client bash "$rigTools" --manager-keys-generate rig-client
[ "$rigRc" = 0 ] || rigRefuse "the key could not be made: $( cat "$rigTmp/err" )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_RIG_URL=ssh://rig-client@rig.example:24022\n' "$rigAcct" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
rigAs rig-client bash "$rigTools" --manager-config-digest workspace
rigPrint="$( ssh-keygen -l -f "$rigTmp/ws/.local/agents/rig-client/key.pub" | awk '{ print $2 ; exit ; }' )"
rigWords="$( awk 'NR == 1 { print ; exit ; }' "$rigTmp/ws/.local/agents/rig-client/key.pub" | tr ' ' '_' )"
rigAssert "the URL row is set, with the URL" "$( rigRow MDAT_RIG_URL )" "line workspace mode MDAT_RIG_URL set ssh://rig-client@rig.example:24022 Team_Rig_URL"
rigAssert "the key row is set: the fingerprint" "$( rigRow rig-client-key )" "line workspace mode rig-client-key set $rigPrint Rig_Client_Key"
rigAssert "the public key row is set: the public key line, its blanks as underscores" "$( rigRow rig-client-public-key )" "line workspace mode rig-client-public-key set $rigWords Rig_Client_Public_Key"

echo "-- 3. the other modes --"
for rigMode in just-agents team-rig ; do
	rigAs "$rigMode" bash "$rigTools" --manager-config-digest workspace
	rigAssert "$rigMode: neither row is printed" "$( rigRow MDAT_RIG_URL ) $( rigRow rig-client-key )" "none none"
done

echo "-- 4. the labels --"
rigLabels="$rigHere/manager/AgentsTools.ManagerSettings.decl.include"
rigAssert "the three rows have a label" "$( grep -c -E '^workspace\|mode\|(MDAT_RIG_URL\|Team Rig URL|rig-client-key\|Rig Client Key|rig-client-public-key\|Rig Client Public Key)\|configuration\|' "$rigLabels" )" "3"
rigAssert "the mode text no longer says the remote rig client is not built" "$( grep -c -F 'that is not built yet' "$rigLabels" )" "0"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
