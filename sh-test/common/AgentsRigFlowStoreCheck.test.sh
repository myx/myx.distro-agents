#!/usr/bin/env bash
## AgentsRigFlowStoreCheck -- the flow lane of the rig for one client, run, not read: numbered messages both ways, cursors, a wait for news, and retention.
## Held: a message of the client is stored once in its number and in order (a repeat is skipped, a gap refused); the rig’s messages are followed from the client’s cursor, in order, with the rig’s cursor on the client lane
## in the closing frame; a follow waits for a new message up to its wait and no longer; one client never sees another’s lane; an entry older than the flow time goes, the newest never does, and a cursor older than what is kept is `cursor-expired`.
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
rigTmp="$( rigTempDir AgentsRigFlowStoreCheck )" || exit 1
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
		AgentsToolsRigLinkOpen rig.example RawHandler "$RIG_TMP/carrier.sh"'
	cp "$rigTmp/out" "$rigTmp/frames.out"
}
rigLastFrame(){ tail -1 "$rigTmp/frames.out" ; }
rigFlowDir="$rigTmp/rig/ws/.local/agents/rig-flow"
rigAppend(){ ## client, kind, body -- one message of the rig for the client, appended on the rig; its own output files, so a delayed one runs beside a link call
	( cd "$rigTmp/rig/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/rig/home" PATH="$rigPath" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlow.decl.include" && AgentsToolsRigFlowAppend "$MMDAPP/.local/agents/rig-flow/$1/out" "$2" <<< "$3"' rig "$1" "$2" "$3" ) > /dev/null 2>> "$rigTmp/append.err"
}
rigSend(){ ## client side, number, kind, body text (JSON string inside) -- one `flowSend`, its last frame in rigLast
	rigRaw "$1" "{\"frameOp\":\"flowSend\",\"requestId\":\"S$rigSeq\",\"sequenceNumber\":$2,\"messageKind\":\"$3\",\"messageBody\":\"$4\"}"
	rigSeq=$(( rigSeq + 1 )) ; rigLast="$( rigLastFrame )"
}
rigFollow(){ ## client side, cursor, wait seconds -- one `flowFollow`; its frames in frames.out
	rigRaw "$1" "{\"frameOp\":\"flowFollow\",\"requestId\":\"F$rigSeq\",\"acknowledgedNumber\":$2,\"waitSeconds\":$3}"
	rigSeq=$(( rigSeq + 1 )) ; rigLast="$( rigLastFrame )"
}
rigSeq=1 rigLast=""

echo "-- 1. a client sends in order --"
rigSend client-boss 1 answer 'first'
rigAssert "number 1 is stored and acknowledged" "$( rigField "$rigLast" frameOp ) $( rigField "$rigLast" acknowledgedNumber ) $( head -n 1 "$rigFlowDir/boss-laptop/in/0000000001" 2> /dev/null )" "end 1 answer"
rigSend client-boss 1 answer 'other words'
rigAssert "a repeated number is acknowledged and nothing changes" "$( rigField "$rigLast" acknowledgedNumber ) $( sed -n 2p "$rigFlowDir/boss-laptop/in/0000000001" 2> /dev/null )" "1 first"
rigSend client-boss 3 state 'too far'
rigAssert "a gap is refused with the rig’s cursor, and nothing is stored" "$( rigField "$rigLast" refuseCode ) $( rigField "$rigLast" refuseDetail ) $( find "$rigFlowDir/boss-laptop/in" -type f | awk 'END { print NR ; }' )" "flow-gap 1 1"
rigSend client-boss 2 state 'a \"quoted\"\nsecond line, ä'
rigAssert "number 2 follows; the body keeps its line, quotes and letters" "$( rigField "$rigLast" acknowledgedNumber ) $( sed -n 3p "$rigFlowDir/boss-laptop/in/0000000002" 2> /dev/null )" "2 second line, ä"
rigAssert "the first line of the body keeps its quotes" "$( sed -n 2p "$rigFlowDir/boss-laptop/in/0000000002" 2> /dev/null )" 'a "quoted"'

echo "-- 2. what is not a message --"
rigSend client-boss 3 offer 'a client does not offer'
rigAssert "a kind a client may not send: not-listed" "$( rigField "$rigLast" refuseCode )" "not-listed"
rigSend client-boss 0 state 'zero'
rigAssert "number 0: not-listed" "$( rigField "$rigLast" refuseCode )" "not-listed"
rigSend client-boss x state 'text'
rigAssert "a number that is no number: not-listed" "$( rigField "$rigLast" refuseCode ) $( find "$rigFlowDir/boss-laptop/in" -type f | awk 'END { print NR ; }' )" "not-listed 2"

echo "-- 3. the client follows the rig --"
rigAppend boss-laptop offer $'first brief\nsecond "line"'
rigAppend boss-laptop grant 'g'
rigAppend boss-laptop stop 's'
rigFollow client-boss 0 0
rigAssert "three messages in order, then the end with the rig’s cursor on the client lane" "$( while IFS= read -r rigLine ; do printf '%s,%s,%s;' "$( rigField "$rigLine" frameOp )" "$( rigField "$rigLine" sequenceNumber )" "$( rigField "$rigLine" messageKind )" ; done < "$rigTmp/frames.out" ) $( rigField "$rigLast" acknowledgedNumber )" "flowMessage,1,offer;flowMessage,2,grant;flowMessage,3,stop;end,,; 2"
rigAssert "the body of the first has its line break and its quotes" "$( rigField "$( sed -n 1p "$rigTmp/frames.out" )" messageBody )" $'first brief\nsecond "line"'
rigAssert "every frame carries the request id" "$( grep -c '"requestId":"F' "$rigTmp/frames.out" )" "4"
rigFollow client-boss 2 0
rigAssert "from cursor 2 only the third" "$( awk 'END { print NR ; }' "$rigTmp/frames.out" ) $( rigField "$( sed -n 1p "$rigTmp/frames.out" )" sequenceNumber )" "2 3"
rigFollow client-boss 3 0
rigAssert "from cursor 3 only the end" "$( awk 'END { print NR ; }' "$rigTmp/frames.out" ) $( rigField "$rigLast" frameOp )" "1 end"
rigFollow client-ada 0 0
rigAssert "another client sees nothing of that lane" "$( awk 'END { print NR ; }' "$rigTmp/frames.out" ) $( rigField "$rigLast" frameOp )" "1 end"

echo "-- 4. a follow waits --"
rigBegan="$( date +%s )"
rigFollow client-boss 3 2
rigAssert "with nothing new it waits for its wait and ends" "$( rigField "$rigLast" frameOp ) $(( $( date +%s ) - rigBegan >= 2 ? 1 : 0 ))" "end 1"
( sleep 1 ; rigAppend boss-laptop state 'late' ) &
rigBegan="$( date +%s )"
rigFollow client-boss 3 8
wait
rigAssert "a message that comes while it waits ends the wait early with that message" "$( rigField "$( sed -n 1p "$rigTmp/frames.out" )" sequenceNumber ) $(( $( date +%s ) - rigBegan < 6 ? 1 : 0 ))" "4 1"

echo "-- 5. retention --"
touch -t 202001010000 "$rigFlowDir/boss-laptop/out/0000000001" "$rigFlowDir/boss-laptop/out/0000000002"
rigFollow client-boss 0 0
rigAssert "a cursor older than what is kept: cursor-expired, naming the first kept" "$( rigField "$rigLast" refuseCode ) $( rigField "$rigLast" refuseDetail )" "cursor-expired 3"
rigFollow client-boss 2 0
rigAssert "a cursor at the edge still works, and the old entries are gone" "$( rigField "$( sed -n 1p "$rigTmp/frames.out" )" sequenceNumber ) $( find "$rigFlowDir/boss-laptop/out" -type f | awk 'END { print NR ; }' )" "3 2"
touch -t 202001010000 "$rigFlowDir/boss-laptop/out/0000000003" "$rigFlowDir/boss-laptop/out/0000000004"
rigFollow client-boss 3 0
rigAssert "the newest entry is kept however old, so numbering goes on" "$( rigField "$( sed -n 1p "$rigTmp/frames.out" )" sequenceNumber ) $( find "$rigFlowDir/boss-laptop/out" -type f | awk 'END { print NR ; }' )" "4 1"
touch -t 202001010000 "$rigFlowDir/boss-laptop/in/0000000001" "$rigFlowDir/boss-laptop/in/0000000002"
rigFollow client-boss 4 0
rigAssert "the lane of the client’s messages is kept the same way: the newest stays" "$( ls "$rigFlowDir/boss-laptop/in" )" "0000000002"
rigAppend boss-laptop state 'five'
rigAssert "the next number is 5" "$( ls "$rigFlowDir/boss-laptop/out" | tail -n 1 )" "0000000005"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
