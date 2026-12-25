#!/usr/bin/env bash
## AgentsRigWebSocketCheck -- the WebSocket carrier of the rig link, run, not read: the rig’s service (`--intern-rig-websocket`) and the client’s carrier command, over the loopback.
## Held: a request that is no upgrade is refused (426), one for another path is 404; a frame a client sent unmasked ends the connection; a message sent in pieces is joined and answered; a ping is answered; the link of the
## clients over it works as over `ssh`: a repeated request id gets the stored answer, a 1 MB body goes through, the flow lane and the resident holder work with a ws:// URL; a URL off the loopback in clear text, and one that
## could pass for an option or an account, are refused, and a wss:// URL gives carrier words ending in its host.
## Offline; only the rig’s own trees are written, and the service is ended with the check.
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
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigWebSocketCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'kill "$rigServicePid" "${rigService2Pid:-}" 2> /dev/null ; rigHoldersEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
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
rigPath="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" rigIn=""
rigAs(){ ## side, mode, words... -- one call as a clean child of that side, on the PATH rigPath: stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigSide rig
for rigClient in boss ada dan ; do rigSide "client-$rigClient" "ssh://rig-client@rig.example" ; done
for rigClient in boss ada dan ; do
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
done
rigAs rig team-rig bash "$rigTool" --collect-contact --id boss --name Boss --email boss@example.org --tier tier-owner --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-admin --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id dan --name Dan --email dan@example.org --tier tier-admin --reached-by keeper-x
for rigClient in boss ada dan ; do
	rigIn="$rigTmp/client-$rigClient/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact "$rigClient" --workspace "Laptop"
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be registered: $( cat "$rigTmp/err" )"
done
rigIn=""
mkdir -p "$rigTmp/rbin" "$rigTmp/bin"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x RIG_TMP="$rigTmp" HOME="$rigTmp/rig/home" PATH="$rigTmp/rbin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
printf '#!/usr/bin/env bash\nexec bash "%s/carrier.sh"\n' "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigField(){ printf '%s' "$1" | LC_ALL=C awk -v jsonPath="$2" -v optionalFlag=1 -f "$rigHere/harness/AgentsHarnessJsonField.awk" || : ; }
rigRaw(){ ## client side, frame text -- the link run with the frame sent as it stands, every frame the rig answers with, one a line, in frames.out; ends at `end` or `denied`
	local rawSide="$1" ; printf '%s' "$2" > "$rigTmp/frame.txt" ; rigAs "$rawSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include"
		RawHandler(){ local rawLine ; printf "%s\n" "$( cat "$RIG_TMP/frame.txt" )" >&3 ; while IFS= read -r -t 20 -u 4 rawLine ; do printf "%s\n" "$rawLine" ; case "$rawLine" in "{\"frameOp\":\"end\""*|"{\"frameOp\":\"result\""*|"{\"frameOp\":\"denied\""*) break ;; esac ; done ; printf "{\"frameOp\":\"bye\"}\n" >&3 ; }
		AgentsToolsRigLinkOpen 127.0.0.1 RawHandler "$RIG_TMP/carrier.sh"'
	cp "$rigTmp/out" "$rigTmp/frames.out"
}
rigLastFrame(){ tail -1 "$rigTmp/frames.out" ; }
rigServicePid=""
( cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x RIG_TMP="$rigTmp" HOME="$rigTmp/rig/home" PATH="$rigTmp/rbin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-websocket --listen 127.0.0.1:0 --rig-name 127.0.0.1 ) > "$rigTmp/service.out" 2> "$rigTmp/service.err" &
rigServicePid=$!
rigPort=""
for rigTry in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 ; do
	rigPort="$( sed -n 's/^LISTENING //p' "$rigTmp/service.out" 2> /dev/null )"
	[ -z "$rigPort" ] || break
	sleep 0.5
done
[ -n "$rigPort" ] || rigRefuse "the service did not listen: $( cat "$rigTmp/service.err" )"
rigUrl="ws://127.0.0.1:$rigPort/rig/link"
printf '#!/usr/bin/env bash\nexec python3 "%s/myx/myx.distro-agents/sh-lib/rig/AgentsRigWebSocketCarrier.py" --url "%s"\n' "$MDLT_ORIGIN" "$rigUrl" > "$rigTmp/carrier.sh"
for rigClient in boss ada dan ; do
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_RIG_URL=%s\n' "$rigAcct" "$rigUrl" > "$rigTmp/client-$rigClient/ws/.local/.agents/magic-team.agent.env"
done
rigPostFrame(){ ## id, item name -- the text of a `post` frame, with the id when one is given
	printf '{"frameOp":"post",%s"postKind":"inquiry","toMember":"keeper-x","itemName":"%s","itemTitle":"Matter %s","bodyText":"%s"}' "${1:+\"requestId\":\"$1\",}" "$2" "$2" "${3:-a body}"
}
rigFound(){ ## fragment -- the inquiries of the rig’s data whose name holds it
	find "$rigTmp/rig/data" -type f -name "inquiry-*$1*.md" 2> /dev/null | awk 'END { print NR ; }'
}
rigLastFrame(){ tail -1 "$rigTmp/frames.out" ; }
rigFlow(){ rigAs client-boss rig-client bash "$rigTools" --rig-flow "$@" ; }

echo "-- 1. the handshake and the frames --"
cat > "$rigTmp/wscheck.py" <<'WSC_PY'
import socket, sys, json, struct, os
sys.path.insert(0, sys.argv[1])
import AgentsRigWebSocket as WebSocketLib

port = int(sys.argv[2])

def rawGet(requestText, wantedPort=None):
    rawSocket = socket.create_connection(("127.0.0.1", wantedPort or port), timeout=10)
    rawSocket.sendall(requestText.encode("ascii"))
    return rawSocket.recv(200).decode("latin-1").split("\r\n")[0]

print("plain", rawGet("GET /rig/link HTTP/1.1\r\nHost: x\r\n\r\n"))
upgradeLines = "GET /rig/link HTTP/1.1\r\nHost: x\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: AAAAAAAAAAAAAAAAAAAAAA==\r\nSec-WebSocket-Version: 13\r\n"
print("origin", rawGet(upgradeLines + "Origin: https://evil.example\r\n\r\n"))
print("noorigin", rawGet(upgradeLines + "\r\n"))
print("origin-allowed", rawGet(upgradeLines + "Origin: https://pwa.example\r\n\r\n", int(sys.argv[3])))
print("path", rawGet("GET /elsewhere HTTP/1.1\r\nHost: x\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: AAAAAAAAAAAAAAAAAAAAAA==\r\nSec-WebSocket-Version: 13\r\n\r\n"))

## an unmasked frame to the server ends the connection
unmaskedConnection = WebSocketLib.connectClient("ws://127.0.0.1:%d/rig/link" % port)
unmaskedConnection.wrappedSocket.sendall(b"\x81\x05hello")
unmaskedConnection.wrappedSocket.settimeout(10)
try:
    unmaskedData = unmaskedConnection.wrappedSocket.recv(10)
    print("unmasked", "closed" if unmaskedData == b"" or unmaskedData[:1] == b"\x88" else repr(unmaskedData))
except OSError as readError:
    print("unmasked", "error")

## a hello in two pieces is joined: the answer is the challenge
pieceConnection = WebSocketLib.connectClient("ws://127.0.0.1:%d/rig/link" % port)
helloText = '{"frameOp":"hello","protocolVersion":1,"keyFingerprint":"SHA256:none","multiplexMode":1}'
firstPiece, secondPiece = helloText[:20].encode(), helloText[20:].encode()
maskKey = os.urandom(4)
pieceConnection.wrappedSocket.sendall(bytes([0x01, 0x80 | len(firstPiece)]) + maskKey + WebSocketLib.maskBytes(firstPiece, maskKey))
pieceConnection.sendPing()
maskKey = os.urandom(4)
pieceConnection.wrappedSocket.sendall(bytes([0x80, 0x80 | len(secondPiece)]) + maskKey + WebSocketLib.maskBytes(secondPiece, maskKey))
answerText = pieceConnection.receiveMessage()
print("pieces", json.loads(answerText)["frameOp"])
pieceConnection.close()
WSC_PY
( cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x RIG_TMP="$rigTmp" HOME="$rigTmp/rig/home" PATH="$rigTmp/rbin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-websocket --listen 127.0.0.1:0 --rig-name 127.0.0.1 --allow-origin https://pwa.example ) > "$rigTmp/service2.out" 2> "$rigTmp/service2.err" &
rigService2Pid=$!
rigPort2=""
for rigTry in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 ; do
	rigPort2="$( sed -n 's/^LISTENING //p' "$rigTmp/service2.out" 2> /dev/null )"
	[ -z "$rigPort2" ] || break
	sleep 0.5
done
[ -n "$rigPort2" ] || rigRefuse "the second service did not listen: $( cat "$rigTmp/service2.err" )"
python3 "$rigTmp/wscheck.py" "$rigHere/rig" "$rigPort" "$rigPort2" > "$rigTmp/wscheck.out" 2>&1
rigAssert "a request that carries an Origin (a browser’s) is refused with 403 unless the service names that origin" "$( sed -n 's/^origin //p' "$rigTmp/wscheck.out" | cut -d' ' -f2 ) $( sed -n 's/^origin-allowed //p' "$rigTmp/wscheck.out" | cut -d' ' -f2 )" "403 101"
rigAssert "one with no Origin, as a client of ours makes it, is upgraded as before" "$( sed -n 's/^noorigin //p' "$rigTmp/wscheck.out" | cut -d' ' -f2 )" "101"
rigAssert "a request with no upgrade: 426" "$( sed -n 's/^plain //p' "$rigTmp/wscheck.out" | cut -d' ' -f2 )" "426"
rigAssert "another path: 404" "$( sed -n 's/^path //p' "$rigTmp/wscheck.out" | cut -d' ' -f2 )" "404"
rigAssert "an unmasked frame to the service ends the connection" "$( sed -n 's/^unmasked //p' "$rigTmp/wscheck.out" )" "closed"
rigAssert "a message in two pieces is joined, and the answer is the challenge (a ping between is answered too)" "$( sed -n 's/^pieces //p' "$rigTmp/wscheck.out" )" "challenge"

echo "-- 2. the link over it --"
rigRaw client-boss "$( rigPostFrame L1 inquiry-20261006T0900Z-first.md )"
rigFirst="$( rigLastFrame )"
rigAssert "a frame with an id: its answer carries it, and the item is written once" "$( rigField "$rigFirst" requestId ) $( rigField "$rigFirst" frameOp ) $( rigFound first )" "L1 result 1"
rigRaw client-boss "$( rigPostFrame L1 inquiry-20261006T0910Z-second.md )"
rigAssert "the same id again: the stored answer, nothing written" "$( rigLastFrame ) $( rigFound second )" "$rigFirst 0"
rigBody="$( head -c 1000000 /dev/zero | LC_ALL=C tr '\0' 'x' )"
rigRaw client-ada "{\"frameOp\":\"flowSend\",\"requestId\":\"B1\",\"sequenceNumber\":1,\"messageKind\":\"answer\",\"messageBody\":\"$rigBody\"}"
rigAssert "a message of a million characters goes through, whole" "$( rigField "$( rigLastFrame )" frameOp ) $( wc -c < "$rigTmp/rig/ws/.local/agents/rig-flow/ada-laptop/in/0000000001" | tr -d ' ' )" "end 1000008"

echo "-- 3. the flow and the holder over it --"
rigIn="$rigTmp/say.txt" ; printf 'over the web\n' > "$rigIn" ; rigFlow say answer > /dev/null ; rigIn=""
rigFlow pump
rigAssert "a message of the client reaches the rig through the holder over ws://" "$rigRc $( sed -n 2p "$rigTmp/rig/ws/.local/agents/rig-flow/boss-laptop/in/0000000001" 2> /dev/null )" "0 over the web"
rigAs rig team-rig bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlow.decl.include" && AgentsToolsRigFlowAppend "$MMDAPP/.local/agents/rig-flow/boss-laptop/out" state <<< "from the rig"' > /dev/null
rigFlow pump
rigAssert "and a message of the rig reaches the client" "$( sed -n 2p "$rigTmp/client-boss/ws/.local/agents/rig-client/flow/in/0000000001" 2> /dev/null )" "from the rig"
rigAs client-boss rig-client bash "$rigTools" --rig-link status
rigAssert "the holder holds one connection through the carrier of the URL" "$( cut -d' ' -f1 "$rigTmp/out" )" "connected"

echo "-- 4. the URL --"
rigWords(){ ## url -- the carrier words of a URL, or the refusal
	rigAs client-boss rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" ; words=() ; AgentsToolsRigLinkCarrierInto words "$1" && printf "%s\n" "${words[@]}" | tail -n 1 ; echo "rc=$?"' rig "$1"
	tr '\n' ' ' < "$rigTmp/out" ; tr '\n' ' ' < "$rigTmp/err" | cut -c1-120
}
rigAssert "a wss:// URL: words ending in its host" "$( rigWords wss://rig.example.org:8443/rig/link | cut -c1-25 )" "rig.example.org rc=0 "
rigAssert "ws:// off the loopback: refused" "$( rigWords ws://rig.example.org/rig/link | grep -c 'clear text' )" "1"
rigAssert "a host that could pass for an option: refused" "$( rigWords 'wss://-oProxyCommand=x/rig' | grep -c 'does not start with a hyphen' )" "1"
rigAssert "an account in front of the host: refused" "$( rigWords 'wss://user@rig.example/rig' | grep -c 'no more' )" "1"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
