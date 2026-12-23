#!/usr/bin/env bash
## Behavioural check on the local listener of the model proxy, run rather than read: `DistroAgentsTools.fn.sh --rig-model-proxy [--port <n>]` listens on the loopback only, and a harness points the base URL of its model
## provider at it (`http://127.0.0.1:<port>/<provider>`). Each request goes through the link to the rig, which makes it with its own credential, and the answer streams back as it comes. The proxy knows no model: it carries
## an HTTP request, so a harness of any provider the rig lists can use it. The credential a harness puts in its own header is the token of the listener, kept in `.local/agents/rig-client/proxy.token`, and it never leaves
## the machine. Over a stand-in `ssh` that runs the rig’s helper and a stand-in `curl` that stays in the rig; no network but the loopback. Held:
##   1. the listener says the port it holds and where its token is, and the token file is for its owner alone
##   2. a request with the token reaches the provider through the rig: the status, the headers and the body come back as the provider gave them, and the rig’s credential, not the token, is the one the provider sees
##   3. refused with nothing asked of the rig: no token or a wrong one (401), a Host header that is not the loopback (403), a method that is neither GET nor POST (405), a path with no provider (404)
##   4. refused by the rig and said as HTTP: a provider the rig does not list is 403, with the code in the body
##   5. the listener ends when it is told to, and takes nothing with it that it left running
## Offline; only the rig’s own trees are written.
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
trap '[ -z "$rigListenPid" ] || { kill "$rigListenPid" 2> /dev/null || : ; wait "$rigListenPid" 2> /dev/null || : ; } ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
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
hdr="" cfg=""
while [ $# -gt 0 ] ; do
	case "$1" in
		-D) hdr="$2" ; shift 2 ;;
		-K) cfg="$2" ; shift 2 ;;
		*) shift ;;
	esac
done
[ -z "$cfg" ] || cat "$cfg" > "$RIG_TMP/curl.config"
printf 'HTTP/1.1 200 OK\r\ncontent-type: text/event-stream\r\nx-request-id: abc\r\n\r\n' > "$hdr"
printf 'event: message_start\ndata: {"type":"message_start","message":{"usage":{"input_tokens":25,"output_tokens":1}}}\n\nevent: message_delta\ndata: {"type":"message_delta","usage":{"output_tokens":15}}\n\n'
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
rigAssert "the token file is for its owner alone" "$( ls -l "$rigToken" 2> /dev/null | awk '{ print substr( $1, 1, 10 ) }' )" "-rw-------"
rigKey="$( cat "$rigToken" 2> /dev/null )"
rigBase="http://127.0.0.1:$rigPort"

echo "-- 2. a request with the token --"
"$rigCurl" -sS -N -D "$rigTmp/h2" -H "x-api-key: $rigKey" -H 'content-type: application/json' -H 'anthropic-version: 2023-06-01' -X POST --data-binary '{"model":"m","stream":true}' "$rigBase/anthropic/v1/messages" > "$rigTmp/b2" 2> "$rigTmp/e2"
rigAssert "the status, the content type and the body are the provider’s, byte for byte" "$( head -1 "$rigTmp/h2" | awk '{ print $2 }' ) $( tr -d '\r' < "$rigTmp/h2" | grep -c -i -x 'content-type: text/event-stream' ) $( cmp -s "$rigTmp/b2" "$rigTmp/canned" && echo same || echo different )" "200 1 same"
rigAssert "the provider saw the rig’s credential and none of the listener’s token" "$( grep -c -x 'header = "x-api-key: sk-rig-secret"' "$rigTmp/curl.config" ) $( grep -c "$rigKey" "$rigTmp/curl.argv" "$rigTmp/curl.config" | awk -F: '{ n += $2 } END { print n }' )" "1 0"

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

echo "-- 5. the end --"
kill "$rigListenPid" 2> /dev/null ; wait "$rigListenPid" 2> /dev/null ; rigListenPid=""
rigAssert "nothing is left that was started under the workspace of the client" "$( ps -ax -o command= | grep -F "$rigTmp/client-boss" | grep -v -F grep | awk 'END { print NR }' )" "0"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
