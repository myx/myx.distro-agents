#!/usr/bin/env bash
## AgentsRigModelCallCheck -- the rig side of the model proxy, run, not read: a rig client’s `http` frame is answered as `head`, `chunk` and `end` frames, over a stand-in `ssh` and `curl`.
## Held: the request is made as the provider row says, with the rig’s own credential; one usage row is kept; a refusal is a `denied` frame with the provider not asked; a streaming POST gets the usage option once.
## Offline; only the rig’s own trees are written.
set -u
## Brace expansion splits the JSON a call carries inside "$( … )", on bash 3.2.
set +B
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] && [ -f "$rigTools" ] || rigRefuse "the tool is not at the origin this workspace resolves"
PATH=/usr/bin:/bin command -v ssh-keygen > /dev/null || rigRefuse "this machine has no ssh-keygen"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigModelCallCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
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
printf 'ANTHROPIC_API_KEY=sk-rig-secret\n' >> "$rigTmp/rig/ws/.local/.agents/magic-team.agent.env"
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
rigAs rig team-rig bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd dan "contact:rig:model-proxy/ws/anthropic/**:human-owner:20261223T000000Z" "model-proxy/ws/anthropic/**"'
[ "$rigRc" = 0 ] || rigRefuse "the grant of dan could not be written: $( cat "$rigTmp/err" )"
## the rig’s stand-in curl: it records what it was asked and answers a server-sent stream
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
printf 'HTTP/1.1 200 OK\r\ncontent-type: text/event-stream\r\n\r\n' > "$hdr"
if [ -f "$RIG_TMP/answer" ] ; then cat "$RIG_TMP/answer" ; else printf 'event: message_start\ndata: {"type":"message_start","message":{"usage":{"input_tokens":25,"output_tokens":1}}}\n\nevent: message_delta\ndata: {"type":"message_delta","usage":{"output_tokens":15}}\n\n' ; fi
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
rigField(){ printf '%s' "$1" | LC_ALL=C awk -v jsonPath="$2" -v optionalFlag=1 -f "$rigHere/harness/AgentsHarnessJsonField.awk" || : ; }
rigRaw(){ ## client side, frame text -- the link run with the frame sent as it stands, every frame the rig answers with, one a line, in frames.out; ends at `end` or `denied`
	local rawSide="$1" ; printf '%s' "$2" > "$rigTmp/frame.txt" ; rigAs "$rawSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include"
		RawHandler(){ local rawLine ; printf "%s\n" "$( cat "$RIG_TMP/frame.txt" )" >&3 ; while IFS= read -r -t 20 -u 4 rawLine ; do printf "%s\n" "$rawLine" ; case "$rawLine" in "{\"frameOp\":\"end\""*|"{\"frameOp\":\"denied\""*) break ;; esac ; done ; printf "{\"frameOp\":\"bye\"}\n" >&3 ; }
		AgentsToolsRigLinkOpen rig.example RawHandler "$RIG_TMP/carrier.sh"'
	cp "$rigTmp/out" "$rigTmp/frames.out"
}
rigRawTwo(){ ## client side, first frame text, second frame text -- both frames on one link, so the rig answers them in one shell; every frame it answers with, in frames.out
	local rawSide="$1" ; printf '%s' "$2" > "$rigTmp/frame.txt" ; printf '%s' "$3" > "$rigTmp/frame2.txt" ; rigAs "$rawSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include"
		RawHandler(){ local rawLine rawName ; for rawName in frame frame2 ; do printf "%s\n" "$( cat "$RIG_TMP/$rawName.txt" )" >&3 ; while IFS= read -r -t 20 -u 4 rawLine ; do printf "%s\n" "$rawLine" ; case "$rawLine" in "{\"frameOp\":\"end\""*|"{\"frameOp\":\"denied\""*) break ;; esac ; done ; done ; printf "{\"frameOp\":\"bye\"}\n" >&3 ; }
		AgentsToolsRigLinkOpen rig.example RawHandler "$RIG_TMP/carrier.sh"'
	cp "$rigTmp/out" "$rigTmp/frames.out"
}
rigFrame(){ ## provider, method, path, body, the header lines... -- the text of an `http` frame
	local frProv="$1" frMeth="$2" frPath="$3" frBody="$4" frHeads="" frH ; shift 4
	for frH in "$@" ; do frHeads="$frHeads${frHeads:+,}\"$frH\"" ; done
	printf '{"frameOp":"http","providerName":"%s","httpMethod":"%s","requestPath":"%s","headerLines":[%s],"bodyText":"%s"}' "$frProv" "$frMeth" "$frPath" "$frHeads" "$frBody"
}
rigCalls(){ [ -f "$rigTmp/curl.calls" ] && awk 'END { print NR ; }' "$rigTmp/curl.calls" || echo 0 ; }
rigBodyText='{\"model\":\"m\",\"stream\":true}'

echo "-- 1. the owner’s request --"
rigRaw client-boss "$( rigFrame anthropic POST /v1/messages "$rigBodyText" 'content-type: application/json' 'accept: text/event-stream' 'x-api-key: CLIENT-SECRET' 'anthropic-version: 2023-06-01' 'x-evil: 1' )"
rigHead="$( grep -m 1 '"frameOp":"head"' "$rigTmp/frames.out" )"
rigEnd="$( grep -m 1 '"frameOp":"end"' "$rigTmp/frames.out" )"
rigAssert "the head says 200 and the content type; the end says 0" "$( rigField "$rigHead" httpStatus ) $( rigField "$rigHead" headerText | grep -c -i 'content-type: text/event-stream' ) $( rigField "$rigEnd" returnCode )" "200 1 0"
rigJoined=""
while IFS= read -r rigLine ; do
	case "$rigLine" in '{"frameOp":"chunk"'*) rigPiece="$( printf '%s' "$rigLine" | LC_ALL=C awk -v jsonPath=chunkData -v sentinelFlag=1 -f "$rigHere/harness/AgentsHarnessJsonField.awk" )" ; rigJoined="$rigJoined${rigPiece%X}" ;; esac
done < "$rigTmp/frames.out"
rigAssert "the chunks join to the body of the provider" "$( [ "${rigJoined}X" = "$( cat "$rigTmp/canned"; printf X )" ] && echo same || echo different ) $( printf '%s' "$rigJoined" | grep -c 'input_tokens' )" "same 1"
rigAssert "the URL, the method and the body as sent" "$( grep -c -x 'https://api.anthropic.com/v1/messages' "$rigTmp/curl.argv" ) $( grep -c -x 'POST' "$rigTmp/curl.argv" ) $( cat "$rigTmp/curl.body" )" "1 1 {\"model\":\"m\",\"stream\":true}"
rigAssert "the headers the row allows go, and no other" "$( grep -c -i -x 'content-type: application/json' "$rigTmp/curl.argv" ) $( grep -c -i -x 'anthropic-version: 2023-06-01' "$rigTmp/curl.argv" ) $( grep -c -i 'x-evil' "$rigTmp/curl.argv" )" "1 1 0"
rigAssert "the client’s own credential is dropped, and the rig’s own is on no command line" "$( grep -c 'CLIENT-SECRET' "$rigTmp/curl.argv" "$rigTmp/curl.config" | awk -F: '{ hitCount += $2 ; } END { print hitCount ; }' ) $( grep -c 'sk-rig-secret' "$rigTmp/curl.argv" )" "0 0"
rigAssert "the rig’s credential is put in through the config file, in the form of the row" "$( grep -c -x 'header = "x-api-key: sk-rig-secret"' "$rigTmp/curl.config" )" "1"

echo "-- 2. the usage row --"
rigUsage="$rigTmp/rig/ws/.local/agents/rig-usage/boss.tsv"
rigAssert "one row: the client, the provider, the method, the path, the status, and the tokens the provider said" "$( awk -F'\t' 'END { print NR " " $2 " " $3 " " $4 " " $5 " " $6 " in=" $9 " out=" $10 ; }' "$rigUsage" 2> /dev/null )" "1 boss-laptop anthropic POST /v1/messages 200 in=25 out=15"

echo "-- 3. refused --"
rigBefore="$( rigCalls )"
rigRaw client-ada "$( rigFrame anthropic POST /v1/messages "$rigBodyText" 'content-type: application/json' )"
rigAssert "a contact at tier-admin with no grant: tier, the provider and the minimum" "$( rigField "$( head -1 "$rigTmp/frames.out" )" refuseCode ) $( rigField "$( head -1 "$rigTmp/frames.out" )" refuseDetail )" "tier anthropic tier-owner"
rigRaw client-boss "$( rigFrame nosuch POST /v1/messages "$rigBodyText" 'content-type: application/json' )"
rigAssert "a provider that is not listed: not-listed" "$( rigField "$( head -1 "$rigTmp/frames.out" )" refuseCode )" "not-listed"
rigRaw client-boss "$( rigFrame anthropic POST /etc/passwd "$rigBodyText" 'content-type: application/json' )"
rigAssert "a path outside the prefix of the row: not-listed" "$( rigField "$( head -1 "$rigTmp/frames.out" )" refuseCode )" "not-listed"
rigRaw client-boss "$( rigFrame anthropic POST /v1/../../x "$rigBodyText" 'content-type: application/json' )"
rigAssert "a path that climbs: not-listed" "$( rigField "$( head -1 "$rigTmp/frames.out" )" refuseCode )" "not-listed"
rigRaw client-boss "$( rigFrame anthropic DELETE /v1/messages "" 'content-type: application/json' )"
rigAssert "a method that is not GET or POST: not-listed" "$( rigField "$( head -1 "$rigTmp/frames.out" )" refuseCode )" "not-listed"
rigRaw client-boss "$( rigFrame openai POST /v1/chat/completions "$rigBodyText" 'content-type: application/json' )"
rigAssert "a provider the rig holds no credential for: unavailable" "$( rigField "$( head -1 "$rigTmp/frames.out" )" refuseCode )" "unavailable"
rigAssert "the provider was asked by none of them" "$( rigCalls )" "$rigBefore"
rigRaw client-dan "$( rigFrame anthropic POST /v1/messages "$rigBodyText" 'content-type: application/json' )"
rigAssert "with a grant for the provider a contact at tier-admin is allowed: the end says 0, and the provider was asked once more" "$( rigField "$( grep -m 1 '"frameOp":"end"' "$rigTmp/frames.out" )" returnCode ) $(( $( rigCalls ) - rigBefore ))" "0 1"

echo "-- 4. a streaming request to a provider that reports tokens on request --"
printf 'OPENAI_API_KEY=sk-rig-openai\n' >> "$rigTmp/rig/ws/.local/.agents/magic-team.agent.env"
printf 'data: {"choices":[{"delta":{"itemContent":"hi"}}],"usage":null}\n\ndata: {"choices":[],"usage":{"prompt_tokens":7,"completion_tokens":9}}\n\ndata: [DONE]\n\n' > "$rigTmp/answer"
rigRaw client-boss "$( rigFrame openai POST /v1/chat/completions '{\"model\":\"m\",\"stream\":true}' 'content-type: application/json' )"
rigAssert "a streaming body with no stream_options goes on with include_usage, once" "$( grep -c -F '"stream_options":{"include_usage":true}' "$rigTmp/curl.body" ) $( grep -c -F 'stream_options' "$rigTmp/curl.body" )" "1 1"
rigAssert "the usage row of that request counts the tokens the stream reported" "$( awk -F'\t' '$3 == "openai" { print $9 " " $10 ; }' "$rigUsage" )" "7 9"
rigRaw client-boss "$( rigFrame openai POST /v1/chat/completions '{\"model\":\"m\",\"stream\":false}' 'content-type: application/json' )"
rigAssert "a body that does not stream is sent as it is" "$( cat "$rigTmp/curl.body" )" '{"model":"m","stream":false}'
rigRaw client-boss "$( rigFrame openai POST /v1/chat/completions '{\"model\":\"m\",\"stream\":true,\"stream_options\":{\"include_usage\":false}}' 'content-type: application/json' )"
rigAssert "a body that has its own stream_options is sent as it is" "$( cat "$rigTmp/curl.body" )" '{"model":"m","stream":true,"stream_options":{"include_usage":false}}'
rigRaw client-boss "$( rigFrame openai GET /v1/models '' )"
rigAssert "a request with no body is sent with none" "$( rigField "$( grep -m 1 '"frameOp":"end"' "$rigTmp/frames.out" )" returnCode )" "0"

echo "-- 5. two requests on one link: the second carries its own headers only --"
rigRawTwo client-boss "$( rigFrame openai POST /v1/chat/completions '{\"model\":\"m\"}' 'content-type: application/json' )" "$( rigFrame openai POST /v1/chat/completions '{\"model\":\"m\"}' 'content-type: application/x-rig-second' )"
rigAssert "the second request is answered, so both ran in the one shell" "$( grep -c '"frameOp":"end"' "$rigTmp/frames.out" )" 2
rigAssert "the provider was asked with the second request's header, and with none of the first request's" "$( grep -c -F 'content-type: application/json' "$rigTmp/curl.argv" ) $( grep -c -F 'content-type: application/x-rig-second' "$rigTmp/curl.argv" )" "0 1"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
