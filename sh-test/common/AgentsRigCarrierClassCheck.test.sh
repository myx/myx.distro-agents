#!/usr/bin/env bash
## Behavioural check on the class of the carrier a rig client works through, run rather than read, in a rig. The rig treats every carrier alike after the key proof: no right depends on the carrier. A carrier that
## sends its traffic in clear text, `http://` or `ws://` on the loopback (which is how a forwarded port looks), is only labelled so, where a person reads: the link status and the configuration check. Held:
##   1. `AgentsToolsRigLinkCarrierClass <url>` names `encrypted` for https, wss and ssh, `local` for local, `clear-text` for http and ws on the loopback, and nothing, rc 1, for any other URL, clear text off loopback included
##   2. `--rig-link status` says what it said, and for a clear-text carrier adds one line on standard error that says so; for the other carriers it adds none
##   3. the class is read by the two places that show it and by no place that decides: no file of the grants, contacts, session, board, spawn or questions code names it
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigFn="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigFn" ] || rigRefuse "the tool is not at the origin this workspace resolves"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigCarrierClassCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigClass(){ ## url -- its class, or `none`
	( . "$rigPackage/sh-lib/rig/AgentsTools.RigLink.decl.include" && AgentsToolsRigLinkCarrierClass "$1" ) 2> /dev/null || printf 'none'
}

echo "-- 1. the class of a URL --"
for rigPair in 'https://rig.example.org/rig/exchange=encrypted' 'wss://rig.example.org:8443/rig/link=encrypted' 'ssh://rig-client@rig.example.org:24022=encrypted' 'local://util.repository-mel=local' \
	'http://127.0.0.1:8080/rig/exchange=clear-text' 'http://localhost=clear-text' 'ws://127.0.0.1:8081/rig/link=clear-text' 'ws://localhost:8081=clear-text' \
	'http://rig.example.org/rig=none' 'ws://rig.example.org/rig/link=none' 'http://127.0.0.1.evil.example/rig=none' 'ftp://rig.example.org=none' 'rig.example.org=none' '=none' ; do
	rigAssert "the class of '${rigPair%=*}'" "$( rigClass "${rigPair%=*}" )" "${rigPair##*=}"
done

echo "-- 2. the link status --"
rigWorkspace(){ ## name, the URL
	rigDir="$rigTmp/$1"
	mkdir -p "$rigDir/ws/.local/.agents" "$rigDir/data" "$rigDir/home"
	printf 'MDAT_RIG_URL=%s\n' "$2" > "$rigDir/ws/.local/.agents/magic-team.agent.env"
}
rigStatus(){ ## -- stdout in out, stderr in err
	env -i MDAT_WORKSPACE_MODE=rig-client HOME="$rigDir/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigDir/ws" MDAT_DATA_ROOT="$rigDir/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; cd "$MMDAPP" && bash "$RIG_FN" --rig-link status' < /dev/null > "$rigTmp/out" 2> "$rigTmp/err"
	rigRc=$?
}
rigWorkspace loop 'http://127.0.0.1:8080/rig/exchange'
rigStatus
rigAssert "a loopback http carrier: the state word as before, one warning line on standard error that says clear text" "$rigRc:$( cat "$rigTmp/out" ):$( grep -c 'clear text' "$rigTmp/err" ):$( grep -c 'WARNING' "$rigTmp/err" )" "0:stopped:1:1"
rigWorkspace wsloop 'ws://localhost:8081/rig/link'
rigStatus
rigAssert "a loopback ws carrier: the same" "$rigRc:$( cat "$rigTmp/out" ):$( grep -c 'clear text' "$rigTmp/err" )" "0:stopped:1"
for rigSafe in https://rig.example.org/rig/exchange wss://rig.example.org/rig/link ssh://rig-client@rig.example.org local://util.repository-mel ; do
	rigWorkspace safe "$rigSafe"
	rigStatus
	rigAssert "${rigSafe%%:*}: the state word, and no warning on standard error" "$rigRc:$( cat "$rigTmp/out" ):$( grep -c 'WARNING' "$rigTmp/err" || : )" "0:stopped:0"
done

echo "-- 3. no right depends on the class --"
rigUsers="$( cd "$rigPackage" && grep -rl 'AgentsToolsRigLinkCarrierClass' sh-lib sh-scripts 2> /dev/null | LC_ALL=C sort | tr '\n' ' ' )"
rigAssert "only the definition and the two places that show it name the class" "$rigUsers" "sh-lib/magic/AgentsTools.OpConfigCheck.exec.include sh-lib/rig/AgentsTools.RigLink.decl.include "
rigAssert "no file of the grants, contacts, session, board, spawn or questions code names it" "$( cd "$rigPackage" && grep -rl 'AgentsToolsRigLinkCarrierClass\|clear-text' sh-lib/grants sh-lib/contacts sh-lib/session sh-lib/board sh-lib/spawn sh-lib/questions 2> /dev/null | wc -l | tr -d ' ' )" "0"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
