#!/usr/bin/env bash
## AgentsRigModelProxyCheck -- `--rig-model-proxy [--port <n>]`, run, not read: the local listener on the loopback, over a stand-in `ssh` and `curl`.
## Held: it says its port and keeps a token file for its owner alone; a request with the token reaches the provider and comes back byte for byte; any other is refused with nothing asked of the rig; a cut stream is left unfinished; the listener ends clean.
## Offline; only the rig’s own trees and the loopback are used.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] && [ -f "$rigTools" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigKeygen="$( PATH=/usr/bin:/bin command -v ssh-keygen )" || rigRefuse "this machine has no ssh-keygen"
rigPython="$( command -v python3 )" || rigRefuse "this machine has no python3"
rigCurl="$( command -v curl )" || rigRefuse "this machine has no curl"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigModelProxyCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigListenPid=""
trap 'rigHoldersEnd "$rigTmp" ; [ -z "$rigListenPid" ] || { kill "$rigListenPid" 2> /dev/null || : ; wait "$rigListenPid" 2> /dev/null || : ; } ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
rigSide(){ ## side, [url] -- a workspace of that name: its tree, the owner’s console account, the URL where one is given, and a member the rig can name
	mkdir -p "$rigTmp/$1/ws/.local/.agents" "$rigTmp/$1/ws/.local/agents" "$rigTmp/$1/ws/.local/temp" "$rigTmp/$1/home" "$rigTmp/$1/data"
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n%s' "$rigAcct" "${2:+MDAT_RIG_URL=$2
}" > "$rigTmp/$1/ws/.local/.agents/magic-team.agent.env"
	mkdir -p "$rigTmp/$1/ws/.local/agents/members/keeper-x"
	printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/SKILL.md"
	printf 'rig\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
}
rigPath="$rigTmp/bin:${rigPython%/*}:/usr/bin:/bin:/usr/sbin:/sbin" rigIn=""
rigEnv(){ ## side, mode -- the clean environment of a call of that side, one word a line, for env
	printf '%s\n' "MDAT_WORKSPACE_MODE=$2" "HOME=$rigTmp/$1/home" "PATH=$rigPath" "MMDAPP=$rigTmp/$1/ws" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDLT_OPTION=--run-from-path $MDLT_ORIGIN" "MDAT_DATA_ROOT=$rigTmp/$1/data" "RIG_TMP=$rigTmp"
}
rigAs(){ ## side, mode, words... -- one call as a clean child of that side, on the PATH rigPath: stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigSide rig
printf 'ANTHROPIC_API_KEY=sk-rig-secret\n' >> "$rigTmp/rig/ws/.local/.agents/magic-team.agent.env"
rigSide client-boss "ssh://rig-client@rig.example"
rigAs client-boss rig-client bash "$rigTools" --manager-keys-generate rig-client
[ "$rigRc" = 0 ] || rigRefuse "the key of the client could not be made: $( cat "$rigTmp/err" )"
rigAs rig team-rig bash "$rigTool" --collect-contact --id boss --name Boss --email boss@example.org --tier tier-owner --reached-by keeper-x
rigIn="$rigTmp/client-boss/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact boss --workspace "Laptop"
[ "$rigRc" = 0 ] || rigRefuse "the key of the client could not be registered: $( cat "$rigTmp/err" )"
rigIn=""
mkdir -p "$rigTmp/rbin" "$rigTmp/bin"
cat > "$rigTmp/rbin/curl" <<'RIG_CURL'
#!/usr/bin/env bash
printf 'called\n' >> "$RIG_TMP/curl.calls"
printf '%s\n' "$@" > "$RIG_TMP/curl.argv"
hdr="" cfg="" data=""
while [ $# -gt 0 ] ; do
	case "$1" in
		-D) hdr="$2" ; shift 2 ;;
		-K) cfg="$2" ; shift 2 ;;
		--data-binary) data="$2" ; shift 2 ;;
		*) shift ;;
	esac
done
[ -z "$cfg" ] || cat "$cfg" > "$RIG_TMP/curl.config"
[ -z "$data" ] || cat "${data#@}" > "$RIG_TMP/curl.body"
printf 'HTTP/1.1 200 OK\r\ncontent-type: text/event-stream\r\nx-request-id: abc\r\n\r\n' > "$hdr"
[ ! -f "$RIG_TMP/curl.big" ] || { cat "$RIG_TMP/curl.big" ; exit 0 ; }
printf 'event: message_start\ndata: {"type":"message_start","message":{"usage":{"input_tokens":25,"output_tokens":1}}}\n\nevent: message_delta\ndata: {"type":"message_delta","usage":{"output_tokens":15}}\n\n'
[ ! -f "$RIG_TMP/curl.fail" ] || exit 18
RIG_CURL
chmod +x "$rigTmp/rbin/curl"
printf 'event: message_start\ndata: {"type":"message_start","message":{"usage":{"input_tokens":25,"output_tokens":1}}}\n\nevent: message_delta\ndata: {"type":"message_delta","usage":{"output_tokens":15}}\n\n' > "$rigTmp/canned"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x RIG_TMP="$rigTmp" HOME="$rigTmp/rig/home" PATH="$rigTmp/rbin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
printf '#!/usr/bin/env bash\nexec bash "%s/carrier.sh"\n' "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigCalls(){ [ -f "$rigTmp/curl.calls" ] && awk 'END { print NR ; }' "$rigTmp/curl.calls" || echo 0 ; }

echo "-- 1. the listener --"
( cd "$rigTmp/client-boss/ws" && exec env -i MDAT_WORKSPACE_MODE=rig-client HOME="$rigTmp/client-boss/home" PATH="$rigPath" MMDAPP="$rigTmp/client-boss/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/client-boss/data" RIG_TMP="$rigTmp" bash "$rigTools" --rig-model-proxy --port 0 ) > "$rigTmp/proxy.out" 2> "$rigTmp/proxy.err" < /dev/null &
rigListenPid=$!
rigPort=""
for rigWait in $(seq 1 40) ; do
	rigPort="$( awk '/^LISTENING / { print $2 ; exit ; }' "$rigTmp/proxy.out" 2> /dev/null )"
	[ -z "$rigPort" ] || break
	kill -0 "$rigListenPid" 2> /dev/null || break
	sleep 0.25
done
rigToken="$rigTmp/client-boss/ws/.local/agents/rig-client/proxy.token"
rigPortOk(){ case "$rigPort" in ''|*[!0-9]*) echo none ;; *) echo port ;; esac ; }
rigAssert "the listener says the port it holds, and a token file that stands" "$( rigPortOk ) $( [ -s "$rigToken" ] && echo token )" "port token"
rigAssert "the token file is for its owner alone" "$( ls -l "$rigToken" 2> /dev/null | awk '{ print substr( $1, 1, 10 ) ; }' )" "-rw-------"
rigKey="$( cat "$rigToken" 2> /dev/null )"
rigBase="http://127.0.0.1:$rigPort"

echo "-- 2. a request with the token --"
"$rigCurl" -sS -N -D "$rigTmp/h2" -H "x-api-key: $rigKey" -H 'content-type: application/json' -H 'anthropic-version: 2023-06-01' -X POST --data-binary '{"model":"m","stream":true}' "$rigBase/anthropic/v1/messages" > "$rigTmp/b2" 2> "$rigTmp/e2"
rigAssert "the status, the content type and the body are the provider’s, byte for byte" "$( head -1 "$rigTmp/h2" | awk '{ print $2 ; }' ) $( tr -d '\r' < "$rigTmp/h2" | grep -c -i -x 'content-type: text/event-stream' ) $( cmp -s "$rigTmp/b2" "$rigTmp/canned" && echo same || echo different )" "200 1 same"
rigAssert "the provider saw the rig’s credential and none of the listener’s token" "$( grep -c -x 'header = "x-api-key: sk-rig-secret"' "$rigTmp/curl.config" ) $( grep -c "$rigKey" "$rigTmp/curl.argv" "$rigTmp/curl.config" | awk -F: '{ hitCount += $2 ; } END { print hitCount ; }' )" "1 0"

echo "-- 2b. a body of 5 MB --"
awk 'BEGIN { printf "{\"model\":\"m\",\"pad\":\"" ; for ( padAt = 0 ; padAt < 500000 ; padAt++ ) printf "abcdefghij" ; printf "\"}" ; }' > "$rigTmp/b5"
rigBigStart=$SECONDS
"$rigCurl" -sS -o /dev/null -H "x-api-key: $rigKey" -X POST --data-binary "@$rigTmp/b5" "$rigBase/anthropic/v1/messages"
rigAssert "a body of 5 MB reaches the provider byte for byte, in under 6 seconds" "$( cmp -s "$rigTmp/b5" "$rigTmp/curl.body" && echo same ) $(( SECONDS - rigBigStart < 6 ))" "same 1"

echo "-- 2c. an answer of 7 MB --"
awk 'BEGIN { for ( eventAt = 0 ; eventAt < 62500 ; eventAt++ ) printf "event: content_block_delta\ndata: {\"type\":\"content_block_delta\",\"delta\":{\"text\":\"abcdefghijklmnopqrstuvwxyz\"}}\n\n" ; }' > "$rigTmp/curl.big"
rigBigStart=$SECONDS
"$rigCurl" -sS -N -o "$rigTmp/b2c" -H "x-api-key: $rigKey" -X POST --data-binary '{"model":"m","stream":true}' "$rigBase/anthropic/v1/messages"
rigBigSeconds=$(( SECONDS - rigBigStart ))
rigAssert "an answer of 7 MB comes back byte for byte, in under 20 seconds (5 measured)" "$( cmp -s "$rigTmp/b2c" "$rigTmp/curl.big" && echo same ) $(( rigBigSeconds < 20 ))" "same 1"
rm -f "$rigTmp/curl.big"

echo "-- 3. refused with nothing asked of the rig --"
rigBefore="$( rigCalls )"
rigStatus(){ "$rigCurl" -sS -o "$rigTmp/b3" -w '%{http_code}' "$@" 2> /dev/null ; }
rigAssert "no token: 401" "$( rigStatus -X POST --data-binary '{}' "$rigBase/anthropic/v1/messages" )" "401"
rigAssert "a wrong token: 401" "$( rigStatus -H 'x-api-key: nope' -X POST --data-binary '{}' "$rigBase/anthropic/v1/messages" )" "401"
rigAssert "a Host header that is not the loopback: 403" "$( rigStatus -H "x-api-key: $rigKey" -H 'Host: evil.example' -X POST --data-binary '{}' "$rigBase/anthropic/v1/messages" )" "403"
rigAssert "a method that is neither GET nor POST: 405" "$( rigStatus -H "x-api-key: $rigKey" -X DELETE "$rigBase/anthropic/v1/messages" )" "405"
rigAssert "a path with no provider: 404" "$( rigStatus -H "x-api-key: $rigKey" -X POST --data-binary '{}' "$rigBase/" )" "404"
rigAssert "the rig was asked by none of them" "$( rigCalls )" "$rigBefore"

echo "-- 4. refused by the rig, said as HTTP --"
rigAssert "a provider the rig does not list: 403, with the code in the body" "$( rigStatus -H "x-api-key: $rigKey" -X POST --data-binary '{}' "$rigBase/nosuch/v1/messages" ) $( [ "$( grep -c 'not-listed' "$rigTmp/b3" )" -ge 1 ] && echo found )" "403 found"

echo "-- 4b. a provider that breaks the stream --"
: > "$rigTmp/curl.fail"
"$rigCurl" -sS -N -D "$rigTmp/h4" -H "x-api-key: $rigKey" -X POST --data-binary '{}' "$rigBase/anthropic/v1/messages" > "$rigTmp/b4" 2> "$rigTmp/e4" ; rigBroken=$?
rm -f "$rigTmp/curl.fail"
rigAssert "a stream cut short is not given as whole: the harness sees an error, not a clean end" "$( [ "$rigBroken" -ne 0 ] && echo broken || echo clean )" "broken"

echo "-- 5. the end --"
kill "$rigListenPid" 2> /dev/null ; wait "$rigListenPid" 2> /dev/null ; rigListenPid=""
rigAs client-boss rig-client bash "$rigTools" --rig-link stop
rigAssert "nothing is left that was started under the workspace of the client" "$( ps -ax -o command= | grep -F "$rigTmp/client-boss" | grep -v -F grep | awk 'END { print NR ; }' )" "0"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
