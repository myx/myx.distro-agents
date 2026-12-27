#!/usr/bin/env bash
## AgentsRigPortalStartCheck -- the operation that starts the service of the rig portal (`--intern-rig-portal`), run, not read, over a scratch rig. Held: it serves the page and the API on the loopback only, offers a browser key
## always, a provider for each settings file and codes by e-mail where the coordinator has a mail account, keeps its state in a folder of the account alone, runs while the daemon of the team is disabled, and refuses a wrong start with the reason. Offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
for rigTool in python3 curl ; do command -v "$rigTool" > /dev/null || rigRefuse "this machine has no $rigTool" ; done
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalStartCheck )" || exit 1
rigServicePid=""
trap '[ -z "$rigServicePid" ] || kill "$rigServicePid" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}

mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents/rig-portal/providers" "$rigTmp/ws/.local/temp" "$rigTmp/home" "$rigTmp/data" "$rigTmp/page"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
: > "$rigTmp/ws/.local/agents/mdci-daemon-disabled.flag"
printf 'issuer: https://sso.example\n' > "$rigTmp/ws/.local/agents/rig-portal/providers/google.conf"
printf '<p>The Hub</p>\n' > "$rigTmp/page/index.html"
rigTool(){ ## words of the tool... -- run as a clean process of the rig, which exec leaves as the tool itself
	cd "$rigTmp/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" \
		bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" "$@"
}
rigRefusal(){ ## words of the operation... -- its exit status and the end of its last error line
	( rigTool --intern-rig-portal "$@" ) > /dev/null 2> "$rigTmp/refused.err" < /dev/null &
	local rigAsked=$! rigTurn=0
	while kill -0 "$rigAsked" 2> /dev/null && [ "$rigTurn" -lt 100 ] ; do sleep 0.1 ; rigTurn=$(( rigTurn + 1 )) ; done
	kill "$rigAsked" 2> /dev/null && { echo "it started" ; return 0 ; }
	wait "$rigAsked" ; echo "$? $( sed -n '$s/.*--intern-rig-portal: //p' "$rigTmp/refused.err" )"
}

rigAssert "a start with no name of the rig is refused" "$( rigRefusal --listen 127.0.0.1:0 )" "1 syntax is --listen <loopback host:port> --rig-name <name> --allow-origin <origin> [--path <path>] [--static-root <folder>]"
rigAssert "a public address is refused" "$( rigRefusal --listen 0.0.0.0:0 --rig-name rig.example --allow-origin https://rig.example )" "1 it listens on the loopback only, behind the web server of the host"
rigAssert "a page that is not there is refused" "$( rigRefusal --listen 127.0.0.1:0 --rig-name rig.example --allow-origin https://rig.example --static-root "$rigTmp/none" )" "1 there is no page in $rigTmp/none"

rigServe(){ ## starts the service, and sets rigServicePid and rigPort, which is empty where it did not start
	: > "$rigTmp/service.out"
	( rigTool --intern-rig-portal --listen 127.0.0.1:0 --rig-name rig.example --allow-origin https://rig.example --static-root "$rigTmp/page" ) > "$rigTmp/service.out" 2> "$rigTmp/service.err" < /dev/null &
	rigServicePid=$! rigTurn=0
	while [ ! -s "$rigTmp/service.out" ] && kill -0 "$rigServicePid" 2> /dev/null && [ "$rigTurn" -lt 300 ] ; do sleep 0.1 ; rigTurn=$(( rigTurn + 1 )) ; done
	rigPort="" ; read -r _ rigPort < "$rigTmp/service.out" || :
}
rigWays(){ ## the ways to sign in that the session of the last rigAsk is told of
	curl -s -b "$rigTmp/jar" -H "Origin: https://rig.example" -H "X-Portal-After: 0" -H "X-Portal-Wait: 10" "http://127.0.0.1:$rigPort/rig/portal" | sed -n 's/.*"providers":\(\[[^]]*\]\).*/\1/p'
}
( rigTool --agents-config-option magic-coordinator --upsert EMAIL_USER rig@rig.invalid ) > /dev/null 2>&1 || rigRefuse "the mail address of the coordinator was not written"
rigServe
[ -n "$rigPort" ] || { rigAssert "it starts while the daemon of the team is disabled" "$( tail -n 1 "$rigTmp/service.err" )" "LISTENING" ; echo "$rigPasses passed, $rigFails failed" ; exit 1 ; }
rigAssert "it starts while the daemon of the team is disabled" started started
rigAssert "the page is served" "$( curl -s "http://127.0.0.1:$rigPort/" )" "<p>The Hub</p>"
rigAsk(){ ## origin -- a guest asks for its session: the status, and the ways to sign in
	curl -s -o "$rigTmp/answer" -w '%{http_code}' -H "Origin: $1" -c "$rigTmp/jar" -d '{"serial":1,"frame":{"sequence":1,"command":"restore-session"}}' "http://127.0.0.1:$rigPort/rig/portal"
}
rigAssert "a page of another origin is refused" "$( rigAsk https://other.example )" 403
rigAssert "a page of the rig is taken" "$( rigAsk https://rig.example )" 200
rigAssert "a browser key and the provider of the settings are offered, and no codes from a mail account with no password" "$( rigWays )" '["google","key"]'
rigAssert "its state is for the account alone" "$( ls -ld "$rigTmp/ws/.local/agents/rig-portal/state" | cut -c1-10 )" "drwx------"
kill "$rigServicePid" ; wait "$rigServicePid" 2> /dev/null
( rigTool --agents-config-option magic-coordinator --upsert-from-stdin EMAIL_APP_PASSWORD ) > /dev/null 2>&1 <<< none || rigRefuse "the mail password of the coordinator was not written"
rigServe
rigAsk https://rig.example > /dev/null
rigAssert "codes by e-mail are offered where the coordinator has a mail account, with no setting of the portal" "$( rigWays )" '["email","google","key"]'
echo "$rigPasses passed, $rigFails failed"
[ "$rigFails" = 0 ]
