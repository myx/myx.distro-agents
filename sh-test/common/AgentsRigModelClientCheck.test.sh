#!/usr/bin/env bash
## Behavioural check on the client of the model proxy, run rather than read: `DistroAgentsTools.fn.sh --rig-model-call <provider> <method> <path> [--header-file <file>] [--body-file <file>]` sends one HTTP request for a model
## provider through the link, as a rig client, and gives the answer as it streams: a head (`STATUS <code>`, then a line `H <header>` for each header), an empty line, and then the raw body. Over a stand-in `ssh`
## that runs the rig’s helper and a stand-in `curl` that stays in the rig; no network. Held:
##   1. the owner’s request: the head says 200 and the content type, the body is the provider’s own, byte for byte, and the call ends 0
##   2. the headers and the body of the call are those of the files, and the rig’s credential is the only one the provider gets
##   3. refused as every call of the link is, with 125, the code on standard error and a sentence that says what to do: a contact below the owner (`tier`), a provider that is not listed (`not-listed`)
##   4. a workspace that is no rig client says so and asks nothing; a call with no provider, a method that is no word, or a file that is not there is refused before the link is made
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
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigModelClientCheck )" || exit 1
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
for rigClient in boss ada ; do rigSide "client-$rigClient" "ssh://rig-client@rig.example" ; done
rigSide plain
for rigClient in boss ada ; do
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
done
rigAs rig team-rig bash "$rigTool" --collect-contact --id boss --name Boss --email boss@example.org --tier tier-owner --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-admin --reached-by keeper-x
for rigClient in boss ada ; do
	rigIn="$rigTmp/client-$rigClient/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact "$rigClient" --workspace "Laptop"
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be registered: $( cat "$rigTmp/err" )"
done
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
printf 'content-type: application/json\naccept: text/event-stream\nx-api-key: CLIENT-SECRET\nanthropic-version: 2023-06-01\n' > "$rigTmp/headers.txt"
printf '{"model":"m","stream":true}' > "$rigTmp/body.json"
rigCalls(){ [ -f "$rigTmp/curl.calls" ] && awk 'END { print NR ; }' "$rigTmp/curl.calls" || echo 0 ; }

echo "-- 1. the owner’s request --"
rigAs client-boss rig-client bash "$rigTools" --rig-model-call anthropic POST /v1/messages --header-file "$rigTmp/headers.txt" --body-file "$rigTmp/body.json"
rigAssert "the call ends 0, and the head says 200 and the content type" "$rigRc $( sed -n 1p "$rigTmp/out" ) $( grep -c -x 'H content-type: text/event-stream' "$rigTmp/out" )" "0 STATUS 200 1"
rigAssert "the body, after the empty line of the head, is the provider’s own, byte for byte" "$( awk 'body { print ; } /^$/ && !body { body = 1 ; }' "$rigTmp/out" | cmp -s - "$rigTmp/canned" && echo same || echo different )" "same"
rigAssert "the hop headers are not in the head, and an ordinary one is" "$( grep -c -i -E '^H (transfer-encoding|connection|content-length):' "$rigTmp/out" ) $( grep -c -x 'H x-request-id: abc' "$rigTmp/out" )" "0 1"

echo "-- 2. what the provider got --"
rigAssert "the body of the file, the headers of the file the row allows, and not the client’s own credential" "$( cat "$rigTmp/curl.body" ) $( grep -c -i -x 'anthropic-version: 2023-06-01' "$rigTmp/curl.argv" ) $( grep -c 'CLIENT-SECRET' "$rigTmp/curl.argv" )" '{"model":"m","stream":true} 1 0'
rigAssert "the rig’s own credential, through the config file" "$( grep -c -x 'header = "x-api-key: sk-rig-secret"' "$rigTmp/curl.config" )" "1"

echo "-- 3. refused --"
rigBefore="$( rigCalls )"
rigAs client-ada rig-client bash "$rigTools" --rig-model-call anthropic POST /v1/messages --header-file "$rigTmp/headers.txt" --body-file "$rigTmp/body.json"
rigAssert "a contact at tier-admin: 125, the code with the provider and the minimum, and a sentence" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" ) $( grep -c 'your tier on the team rig is too low' "$rigTmp/err" )" "125 REFUSED tier anthropic tier-owner 1"
rigAs client-boss rig-client bash "$rigTools" --rig-model-call nosuch POST /v1/messages --header-file "$rigTmp/headers.txt" --body-file "$rigTmp/body.json"
rigAssert "a provider that is not listed: 125 and not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigAssert "the provider was asked by neither" "$( rigCalls )" "$rigBefore"

echo "-- 4. what is refused before the link --"
rigAs plain just-agents bash "$rigTools" --rig-model-call anthropic POST /v1/messages
rigAssert "a workspace that is no rig client: says so, ends 1" "$rigRc $( grep -c -i 'rig-client' "$rigTmp/err" )" "1 1"
rigAs client-boss rig-client bash "$rigTools" --rig-model-call
rigAssert "no provider: syntax, ends 1" "$rigRc $( grep -c -i 'syntax' "$rigTmp/err" )" "1 1"
rigAs client-boss rig-client bash "$rigTools" --rig-model-call anthropic 'PO ST' /v1/messages
rigAssert "a method that is no word: ends 1" "$rigRc" "1"
rigAs client-boss rig-client bash "$rigTools" --rig-model-call anthropic POST /v1/messages --body-file "$rigTmp/no-such-file"
rigAssert "a file that is not there: ends 1, and the provider was not asked more" "$rigRc $( rigCalls )" "1 $rigBefore"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
