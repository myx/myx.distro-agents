#!/usr/bin/env bash
## Behavioural check on what the model proxy costs, run rather than read: every request through the rig is one row of the usage of its contact, `DistroAgentsContacts.fn.sh --rig-client-usage [--contact <id>] [--day <YYYY-MM-DD>]`
## adds the rows up, and a daily cap of tokens for a contact (the setting MDAT_RIG_MODEL_DAILY_TOKENS of the team, 0 or none for no cap) refuses the next request once the day’s tokens have reached it. Over a stand-in
## `ssh` that runs the rig’s helper and a stand-in `curl` that stays in the rig; no network. Held:
##   1. two requests of one client are one row of the sum: its requests, and its input and output tokens as the provider said them; the rows are by contact, client, provider and day
##   2. a contact’s own request through another contact’s name is not possible: the sum of one contact holds none of another’s, and `--contact` narrows to one
##   3. with a cap, a request while the day’s tokens are under it is made, and the one after they reach it is refused with `limit`, the provider not asked
##   4. only the human-owner reads the usage of the rig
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
rigTmp="$( rigTempDir AgentsRigModelUsageCheck )" || exit 1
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
rigPath="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" rigIn="" rigAgent=""
rigAs(){ ## side, mode, words... -- one call as a clean child of that side, on the PATH rigPath, as the member rigAgent where one is set: stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" ${rigAgent:+MDAT_SPAWN_AGENT="$rigAgent"} HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigSide rig
printf 'ANTHROPIC_API_KEY=sk-rig-secret\n' >> "$rigTmp/rig/ws/.local/.agents/magic-team.agent.env"
for rigClient in boss chief ; do rigSide "client-$rigClient" "ssh://rig-client@rig.example" ; done
for rigClient in boss chief ; do
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
	rigAs rig team-rig bash "$rigTool" --collect-contact --id "$rigClient" --name "Person $rigClient" --email "$rigClient@example.org" --tier tier-owner --reached-by keeper-x
	rigIn="$rigTmp/client-$rigClient/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact "$rigClient" --workspace "Laptop"
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be registered: $( cat "$rigTmp/err" )"
	rigIn=""
done
mkdir -p "$rigTmp/rbin" "$rigTmp/bin"
cat > "$rigTmp/rbin/curl" <<'RIG_CURL'
#!/usr/bin/env bash
printf 'called\n' >> "$RIG_TMP/curl.calls"
hdr=""
while [ $# -gt 0 ] ; do
	case "$1" in
		-D) hdr="$2" ; shift 2 ;;
		*) shift ;;
	esac
done
printf 'HTTP/1.1 200 OK\r\ncontent-type: text/event-stream\r\n\r\n' > "$hdr"
printf 'data: {"type":"message_start","message":{"usage":{"input_tokens":25,"output_tokens":1}}}\n\ndata: {"type":"message_delta","usage":{"output_tokens":15}}\n\n'
RIG_CURL
chmod +x "$rigTmp/rbin/curl"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x RIG_TMP="$rigTmp" HOME="$rigTmp/rig/home" PATH="$rigTmp/rbin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
printf '#!/usr/bin/env bash\nexec bash "%s/carrier.sh"\n' "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
printf '{"model":"m","stream":true}' > "$rigTmp/body.json"
printf 'content-type: application/json\n' > "$rigTmp/headers.txt"
rigAsk(){ ## client -- one request through the proxy as that client
	rigAs "client-$1" rig-client bash "$rigTools" --rig-model-call anthropic POST /v1/messages --header-file "$rigTmp/headers.txt" --body-file "$rigTmp/body.json"
}
rigCalls(){ [ -f "$rigTmp/curl.calls" ] && awk 'END { print NR ; }' "$rigTmp/curl.calls" || echo 0 ; }
rigDay="$( date -u +%Y-%m-%d )"

echo "-- 1. the sum --"
rigAsk boss ; rigAsk boss ; rigAsk chief
rigAs rig team-rig bash "$rigTool" --rig-client-usage
rigAssert "one row for boss: the client, the provider, the day, two requests, and the tokens added up" "$rigRc $( awk -F'\t' '$2 == "boss" { print $1 " " $3 " " $4 " " $5 " " $6 " " $7 " " $8 }' "$rigTmp/out" )" "0 usage boss-laptop anthropic $rigDay 2 50 30"
rigAssert "one row for chief, and none other" "$( awk -F'\t' '$2 == "chief" { print $6 " " $7 " " $8 }' "$rigTmp/out" ) $( awk 'END { print NR }' "$rigTmp/out" )" "1 25 15 2"

echo "-- 2. narrowed to one contact and one day --"
rigAs rig team-rig bash "$rigTool" --rig-client-usage --contact chief
rigAssert "only chief" "$rigRc $( awk -F'\t' '{ print $2 }' "$rigTmp/out" | sort -u | tr '\n' ' ' )" "0 chief "
rigAs rig team-rig bash "$rigTool" --rig-client-usage --day 2001-01-01
rigAssert "a day with no request: no row, and 0" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"

echo "-- 3. the daily cap --"
printf 'MDAT_RIG_MODEL_DAILY_TOKENS=50\n' >> "$rigTmp/rig/ws/.local/.agents/magic-team.agent.env"
rigBefore="$( rigCalls )"
rigAsk chief
rigAssert "chief has used 40 of 50: the request is made" "$rigRc $(( $( rigCalls ) - rigBefore ))" "0 1"
rigAsk chief
rigAssert "chief has used 80 of 50: refused with limit, the provider not asked, and a sentence" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" ) $(( $( rigCalls ) - rigBefore )) $( grep -c 'daily limit' "$rigTmp/err" )" "125 REFUSED limit 50 1 1"
rigAsk boss
rigAssert "boss has used 80 as well, so boss is refused too: the cap is for each contact" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED limit 50"

echo "-- 4. the owner alone --"
rigAgent=keeper-x rigAs rig team-rig bash "$rigTool" --rig-client-usage
rigAssert "a member’s session is refused, and nothing is printed" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "1 0"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
