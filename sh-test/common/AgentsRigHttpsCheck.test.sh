#!/usr/bin/env bash
## AgentsRigHttpsCheck -- the HTTPS carrier of the rig link, run, not read: the rig’s service (`--intern-rig-https`) and the client’s carrier command, over the loopback, where the carrier is a POST of frames and a long poll for the answer.
## Held: a path that is none is 404; a handle the rig does not know is 410; a poll with nothing to say ends at its wait with 204 and not before; the link of the clients over it works as over `ssh`: a repeated request id gets the
## stored answer, a message of a million characters goes through, the flow lane and the resident holder work with an http:// URL on the loopback; a URL that is none, or in clear text off the loopback, is refused, and an https:// URL
## gives carrier words ending in its host.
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
rigTmp="$( rigTempDir AgentsRigHttpsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'kill "$rigServicePid" 2> /dev/null ; rigHoldersEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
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
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-https --listen 127.0.0.1:0 --rig-name 127.0.0.1 ) > "$rigTmp/service.out" 2> "$rigTmp/service.err" &
rigServicePid=$!
rigPort=""
for rigTry in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 ; do
	rigPort="$( sed -n 's/^LISTENING //p' "$rigTmp/service.out" 2> /dev/null )"
	[ -z "$rigPort" ] || break
	sleep 0.5
done
[ -n "$rigPort" ] || rigRefuse "the service did not listen: $( cat "$rigTmp/service.err" )"
rigUrl="http://127.0.0.1:$rigPort/rig/exchange"
printf '#!/usr/bin/env bash\nexec python3 "%s/myx/myx.distro-agents/sh-lib/rig/AgentsRigHttpsCarrier.py" --url "%s"\n' "$MDLT_ORIGIN" "$rigUrl" > "$rigTmp/carrier.sh"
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

echo "-- 1. the requests --"
rigPost(){ ## curl words... -- one POST to the service; the status in rigStatusCode, the headers in rigHeaders
	rigStatusCode="$( curl -sS -o "$rigTmp/post.out" -D "$rigTmp/post.headers" -w '%{http_code}' -X POST "$@" 2> /dev/null )" || rigStatusCode="none"
}
rigPost --data-binary '{"frameOp":"hello"}' "http://127.0.0.1:$rigPort/elsewhere"
rigAssert "another path: 404" "$rigStatusCode" "404"
rigPost -H 'X-Rig-Handle: 00000000000000000000000000000000' -H 'X-Rig-Poll: 1' -H 'X-Rig-Wait: 1' "http://127.0.0.1:$rigPort/rig/exchange"
rigAssert "a handle the rig does not know: 410" "$rigStatusCode" "410"
rigPost --data-binary '{"frameOp":"hello","protocolVersion":1,"keyFingerprint":"SHA256:none","multiplexMode":1}' "http://127.0.0.1:$rigPort/rig/exchange"
rigHandle="$( tr -d '\r' < "$rigTmp/post.headers" | sed -n 's/^[Xx]-[Rr]ig-[Hh]andle: //p' )"
rigAssert "a first post opens a link, answers 204 with its handle" "$rigStatusCode $( printf %s "$rigHandle" | awk '{ print length ; }' )" "204 32"
rigBegan="$SECONDS"
rigPost -H "X-Rig-Handle: $rigHandle" -H 'X-Rig-Poll: 1' -H 'X-Rig-Wait: 5' "http://127.0.0.1:$rigPort/rig/exchange"
rigAssert "a poll gets the frame the rig has: the challenge, at once" "$rigStatusCode $( grep -c '"frameOp":"challenge"' "$rigTmp/post.out" ) $(( SECONDS - rigBegan < 3 ))" "200 1 1"
rigBegan="$( date +%s )"
rigPost -H "X-Rig-Handle: $rigHandle" -H 'X-Rig-Poll: 1' -H 'X-Rig-Wait: 2' "http://127.0.0.1:$rigPort/rig/exchange"
rigAssert "a poll with nothing to say ends at its wait with 204, and not before" "$rigStatusCode $(( $( date +%s ) - rigBegan >= 2 ? 1 : 0 ))" "204 1"
rigPost -H "X-Rig-Handle: $rigHandle" -H 'X-Rig-Close: 1' "http://127.0.0.1:$rigPort/rig/exchange"
rigPost -H "X-Rig-Handle: $rigHandle" -H 'X-Rig-Poll: 1' -H 'X-Rig-Wait: 1' "http://127.0.0.1:$rigPort/rig/exchange"
rigAssert "a link that was closed is gone: 410" "$rigStatusCode" "410"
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
rigAssert "a message of the client reaches the rig through the holder over http://" "$rigRc $( sed -n 2p "$rigTmp/rig/ws/.local/agents/rig-flow/boss-laptop/in/0000000001" 2> /dev/null )" "0 over the web"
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
rigAssert "an https:// URL: words ending in its host" "$( rigWords https://rig.example.org:8443/rig/exchange | cut -c1-25 )" "rig.example.org rc=0 "
rigAssert "http:// off the loopback: refused" "$( rigWords http://rig.example.org/rig/exchange | grep -c 'clear text' )" "1"
rigAssert "a host that could pass for an option: refused" "$( rigWords 'https://-oProxyCommand=x/rig' | grep -c 'does not start with a hyphen' )" "1"
rigAssert "an account in front of the host: refused" "$( rigWords 'https://user@rig.example/rig' | grep -c 'no more' )" "1"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
