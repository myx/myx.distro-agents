#!/usr/bin/env bash
## AgentsRigLinkHolderCheck -- the resident holder of the link of a rig client, run, not read: `--rig-link start|stop|status` holds one carrier and one key proof, and the requests of the workspace go over it.
## Held: two requests are two answers and one `ssh` start; after the carrier is killed, the holder connects again and proves again; a key the rig does not know ends the holder with `refused`; `stop` ends it and leaves no pipe.
## Over a stand-in `ssh` that runs the rig’s helper; no network. Offline; only the rig’s own trees are written.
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
rigTmp="$( rigTempDir AgentsRigLinkHolderCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigHoldersEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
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
mkdir -p "$rigTmp/rbin" "$rigTmp/bin"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x RIG_TMP="$rigTmp" HOME="$rigTmp/rig/home" PATH="$rigTmp/rbin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
printf '#!/usr/bin/env bash\nprintf "called\\n" >> "%s/ssh.calls"\nexec bash "%s/carrier.sh"\n' "$rigTmp" "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigField(){ printf '%s' "$1" | LC_ALL=C awk -v jsonPath="$2" -v optionalFlag=1 -f "$rigHere/harness/AgentsHarnessJsonField.awk" || : ; }
rigRaw(){ ## client side, frame text -- the link run with the frame sent as it stands, every frame the rig answers with, one a line, in frames.out; ends at `end` or `denied`
	local rawSide="$1" ; printf '%s' "$2" > "$rigTmp/frame.txt" ; rigAs "$rawSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include"
		RawHandler(){ local rawLine ; printf "%s\n" "$( cat "$RIG_TMP/frame.txt" )" >&3 ; while IFS= read -r -t 20 -u 4 rawLine ; do printf "%s\n" "$rawLine" ; case "$rawLine" in "{\"frameOp\":\"end\""*|"{\"frameOp\":\"denied\""*) break ;; esac ; done ; printf "{\"frameOp\":\"bye\"}\n" >&3 ; }
		AgentsToolsRigLinkOpen rig.example RawHandler "$RIG_TMP/carrier.sh"'
	cp "$rigTmp/out" "$rigTmp/frames.out"
}
rigCalls(){ [ -f "$rigTmp/ssh.calls" ] && awk 'END { print NR ; }' "$rigTmp/ssh.calls" || echo 0 ; }
rigLinkState(){ ## side -- the state line of the holder of that side
	rigAs "$1" rig-client bash "$rigTools" --rig-link status ; cat "$rigTmp/out"
}
rigAsk(){ ## side -- one mailbox read through the holder: the closing frame
	rigAs "$1" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include"
		AskHandler(){ local askLine ; printf "%s\n" "{\"frameOp\":\"mail\",\"mailAction\":\"list\",\"messageId\":\"\"}" >&3 ; while IFS= read -r -t 20 -u 4 askLine ; do printf "%s\n" "$askLine" ; case "$askLine" in "{\"frameOp\":\"result\""*|"{\"frameOp\":\"denied\""*) break ;; esac ; done ; printf "{\"frameOp\":\"bye\"}\n" >&3 ; }
		askWords=() ; AgentsToolsRigLinkUrlWordsInto askWords ; AgentsToolsRigLinkChannel AskHandler "${askWords[@]}"'
	tail -1 "$rigTmp/out"
}

echo "-- 1. start, and requests over one carrier --"
rigAs client-boss rig-client bash "$rigTools" --rig-link start
rigAssert "start ends 0, and the state is connected" "$rigRc $( rigLinkState client-boss | awk '{ print $1 ; }' )" "0 connected"
rigAssert "one ssh start so far" "$( rigCalls )" "1"
rigFirst="$( rigAsk client-boss )" ; rigSecond="$( rigAsk client-boss )"
rigAssert "two requests are two answers, each with a requestId" "$( rigField "$rigFirst" frameOp ) $( rigField "$rigSecond" frameOp ) $( [ "$( rigField "$rigFirst" requestId )" != "$( rigField "$rigSecond" requestId )" ] && echo different )" "result result different"
rigAssert "and still one ssh start, so one key proof" "$( rigCalls )" "1"

echo "-- 2. the carrier is killed --"
rigCarrierPid="$( rigLinkState client-boss | awk '{ print $3 ; }' )"
pkill -P "$rigCarrierPid" 2> /dev/null || : ; kill "$rigCarrierPid" 2> /dev/null || :
for rigWait in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 ; do
	[ "$( rigLinkState client-boss | awk '{ print $1 ":" $3 ; }' )" != "connected:$rigCarrierPid" ] && [ "$( rigLinkState client-boss | awk '{ print $1 ; }' )" = "connected" ] && break
	sleep 0.5
done
rigAssert "the holder connected again, with a carrier of its own" "$( rigLinkState client-boss | awk '{ print $1 ; }' ) $( [ "$( rigLinkState client-boss | awk '{ print $3 ; }' )" != "$rigCarrierPid" ] && echo new )" "connected new"
rigAssert "it proved again: two ssh starts" "$( rigCalls )" "2"
rigAssert "a request is answered over the new carrier" "$( rigField "$( rigAsk client-boss )" frameOp )" "result"

echo "-- 3. stop --"
rigAs client-boss rig-client bash "$rigTools" --rig-link stop
rigAssert "stop ends 0, the state is stopped, and no pipe is left" "$rigRc $( rigLinkState client-boss ) $( [ -e "$rigTmp/client-boss/ws/.local/agents/rig-client/link/control" ] && echo pipe || echo none )" "0 stopped none"

echo "-- 4. a key the rig does not know --"
rigSide client-ghost "ssh://rig-client@rig.example"
rigAs client-ghost rig-client bash "$rigTools" --manager-keys-generate rig-client
rigAs client-ghost rig-client bash "$rigTools" --rig-link start
rigAssert "start ends 1 with REFUSED refused, and no holder runs" "$rigRc $( grep -c 'REFUSED refused' "$rigTmp/out" ) $( rigLinkState client-ghost )" "1 1 stopped"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
