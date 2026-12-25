#!/usr/bin/env bash
## AgentsRigStreamRevokeCheck -- a running stream of a rig client ends where it may no longer go on, run, not read: the multiplexer checks each running `http` request again, every MDAT_RIG_STREAM_CHECK_SECONDS.
## Held: a contact whose tier is lowered below the gate has its running stream ended with `denied` and `tier`; a client that is revoked has its running stream ended with `denied` and `revoked`; both within a few seconds, not at the end of the stream.
## Over a stand-in `ssh` and `curl`; no network. Offline; only the rig’s own trees are written.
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
rigTmp="$( rigTempDir AgentsRigStreamRevokeCheck )" || exit 1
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
printf 'event: message_start\ndata: {"type":"message_start","message":{"usage":{"input_tokens":25,"output_tokens":1}}}\n\n'
[ ! -f "$RIG_TMP/curl.delay" ] || sleep "$( cat "$RIG_TMP/curl.delay" )"
printf 'event: message_delta\ndata: {"type":"message_delta","usage":{"output_tokens":15}}\n\n'
RIG_CURL
chmod +x "$rigTmp/rbin/curl"
printf 'event: message_start\ndata: {"type":"message_start","message":{"usage":{"input_tokens":25,"output_tokens":1}}}\n\nevent: message_delta\ndata: {"type":"message_delta","usage":{"output_tokens":15}}\n\n' > "$rigTmp/canned"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x MDAT_RIG_STREAM_CHECK_SECONDS=1 RIG_TMP="$rigTmp" HOME="$rigTmp/rig/home" PATH="$rigTmp/rbin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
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
rigFrame(){ ## provider, method, path, body, the header lines... -- the text of an `http` frame
	local frProv="$1" frMeth="$2" frPath="$3" frBody="$4" frHeads="" frH ; shift 4
	for frH in "$@" ; do frHeads="$frHeads${frHeads:+,}\"$frH\"" ; done
	printf '{"frameOp":"http","providerName":"%s","httpMethod":"%s","requestPath":"%s","headerLines":[%s],"bodyText":"%s"}' "$frProv" "$frMeth" "$frPath" "$frHeads" "$frBody"
}
rigCalls(){ [ -f "$rigTmp/curl.calls" ] && awk 'END { print NR ; }' "$rigTmp/curl.calls" || echo 0 ; }
rigBodyText='{\"model\":\"m\",\"stream\":true}'

rigMux(){ ## client side, frame lines... -- every frame sent at once on one link with multiplexMode, every frame the rig answers with in frames.out, until each of the requests has a closing frame
	local muxSide="$1" ; shift
	printf '%s\n' "$@" > "$rigTmp/frame.txt" ; printf '%s' "$#" > "$rigTmp/frame.count"
	rigAs "$muxSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include"
		agentsRigLinkMultiplex=1
		MuxHandler(){ local muxLine muxEnded=0 muxWant ; muxWant="$( cat "$RIG_TMP/frame.count" )" ; cat "$RIG_TMP/frame.txt" >&3
			while [ "$muxEnded" -lt "$muxWant" ] && IFS= read -r -t 20 -u 4 muxLine ; do printf "%s\n" "$muxLine" ; case "$muxLine" in "{\"frameOp\":\"end\""*|"{\"frameOp\":\"result\""*|"{\"frameOp\":\"denied\""*) muxEnded=$(( muxEnded + 1 )) ;; esac ; done ; printf "{\"frameOp\":\"bye\"}\n" >&3 ; }
		AgentsToolsRigLinkOpen rig.example MuxHandler "$RIG_TMP/carrier.sh"'
	cp "$rigTmp/out" "$rigTmp/frames.out"
}
rigFrameAt(){ ## request id, frame op -- the line number in frames.out of the first frame of that request with that op
	awk -v wantId="$1" -v wantOp="$2" 'index( $0, "\"requestId\":\"" wantId "\"" ) > 0 && index( $0, "\"frameOp\":\"" wantOp "\"" ) > 0 { print NR ; exit ; }' "$rigTmp/frames.out"
}
rigOnRig(){ ## words... -- one call as the rig’s own owner console
	( cd "$rigTmp/rig/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/rig/home" PATH="$rigPath" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" RIG_TMP="$rigTmp" bash "$@" ) > /dev/null 2>&1
}
rigStreamEnds(){ ## change words... -- a stream of 8 seconds; the change is made on the rig after 2; the last frame, and the seconds the call took
	local endStart=$SECONDS
	( sleep 2 ; "$@" ) &
	rigMux client-boss "$( rigFrame anthropic POST /v1/messages "$rigBodyText" 'content-type: application/json' | sed 's/^{/{"requestId":"S",/' )"
	wait
	printf '%s %s' "$( rigField "$( tail -1 "$rigTmp/frames.out" )" refuseCode )" "$(( SECONDS - endStart < 7 ? 1 : 0 ))"
}
rigUsageRows(){ ## the rows of boss in the usage of the rig, and the input tokens of the last
	awk -F'\t' 'END { print NR " in=" $9 ; }' "$rigTmp/rig/ws/.local/agents/rig-usage/boss.tsv" 2> /dev/null
}
echo 8 > "$rigTmp/curl.delay"

echo "-- 1. the tier is lowered during a stream --"
rigAssert "the stream ends with denied and tier, long before its end" "$( rigStreamEnds rigOnRig "$rigTool" --collect-contact --id boss --name Boss --email boss@example.org --tier tier-client --reached-by keeper-x )" "tier 1"
rigAssert "the tokens the stream had reported are in the usage rows" "$( rigUsageRows )" "1 in=25"

echo "-- 2. the client is revoked during a stream --"
rigOnRig "$rigTool" --collect-contact --id boss --name Boss --email boss@example.org --tier tier-owner --reached-by keeper-x
rigAssert "the stream ends with denied and revoked, long before its end" "$( rigStreamEnds rigOnRig "$rigTool" --revoke-rig-client boss-laptop )" "revoked 1"
rigAssert "and the tokens of that stream are kept as well" "$( rigUsageRows )" "2 in=25"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
