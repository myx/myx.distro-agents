#!/usr/bin/env bash
## AgentsRigFlowResumeCheck -- the client’s end of the flow lane (`--rig-flow`), run, not read: messages kept before they are sent, sent in order, held until the rig holds them, and the rig’s messages kept before the cursor moves.
## Held: with the link down nothing is lost and a later round sends all in order; a message the rig already holds is acknowledged without a second effect; a gap the rig names is filled by sending again from its number; a rig message
## whose cursor did not move is taken again without a second entry; a rig that dropped old messages moves the cursor to what it keeps and says what was lost; a kind that is no kind is refused at `say`.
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
rigTmp="$( rigTempDir AgentsRigFlowResumeCheck )" || exit 1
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
rigFlowDir="$rigTmp/rig/ws/.local/agents/rig-flow/boss-laptop" rigOwn="$rigTmp/client-boss/ws/.local/agents/rig-client/flow"
rigAppend(){ ## kind, body -- one message of the rig for the client boss
	( cd "$rigTmp/rig/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/rig/home" PATH="$rigPath" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlow.decl.include" && AgentsToolsRigFlowAppend "$MMDAPP/.local/agents/rig-flow/boss-laptop/out" "$1" <<< "$2"' rig "$1" "$2" ) > /dev/null 2>&1
}
rigFlow(){ ## words... -- `--rig-flow` of the client boss
	rigAs client-boss rig-client bash "$rigTools" --rig-flow "$@"
}
rigCount(){ ## folder -- the entries of a lane
	find "$1" -type f -name '[0-9]*' 2> /dev/null | awk 'END { print NR ; }'
}

echo "-- 1. messages kept while the link is down --"
rigIn="$rigTmp/body1.txt" ; printf 'one\n' > "$rigIn" ; rigFlow say answer ; rigIn="$rigTmp/body2.txt" ; printf 'two\nlines\n' > "$rigIn" ; rigFlow say state ; rigIn=""
rigAssert "two messages are kept at 1 and 2" "$( rigCount "$rigOwn/out" ) $( head -n 1 "$rigOwn/out/0000000002" )" "2 state"
mv "$rigTmp/bin/ssh" "$rigTmp/bin/ssh.off" ; printf '#!/usr/bin/env bash\necho "ssh: connect to host rig.example: Connection refused" >&2\nexit 255\n' > "$rigTmp/bin/ssh" ; chmod +x "$rigTmp/bin/ssh"
rigFlow pump
rigAssert "with the rig unreachable the round fails and nothing is lost" "$( [ "$rigRc" != 0 ] && echo failed ) $( rigCount "$rigOwn/out" ) $( rigFlow status ; cat "$rigTmp/out" )" "failed 2 FLOW out-unsent 2 out-acked 0 in-cursor 0 lost-ranges 0"
mv "$rigTmp/bin/ssh.off" "$rigTmp/bin/ssh"

echo "-- 2. the link is back --"
rigFlow pump
rigAssert "the rig holds both, in order, and the client has them still until its next round" "$rigRc $( rigCount "$rigFlowDir/in" ) $( sed -n 3p "$rigFlowDir/in/0000000002" ) $( rigCount "$rigOwn/out" )" "0 2 lines 2"
rigFlow status
rigAssert "the client knows the rig holds 2" "$( cat "$rigTmp/out" )" "FLOW out-unsent 0 out-acked 2 in-cursor 0 lost-ranges 0"

echo "-- 3. the rig holds what the client did not learn it holds --"
rigIn="$rigTmp/body3.txt" ; printf 'three\n' > "$rigIn" ; rigFlow say answer ; rigIn=""
printf '0\n' > "$rigOwn/out.acked"
rigFlow pump
rigAssert "numbers the rig holds are acknowledged and nothing is written twice" "$rigRc $( rigCount "$rigFlowDir/in" ) $( cat "$rigOwn/out.acked" ) $( sed -n 2p "$rigFlowDir/in/0000000001" )" "0 3 3 one"

echo "-- 4. the rig is behind the client --"
for rigWord in four five ; do rigIn="$rigTmp/body.txt" ; printf '%s\n' "$rigWord" > "$rigIn" ; rigFlow say handback ; done ; rigIn=""
rm -f "$rigFlowDir/in/0000000003" ; printf '2\n' > "$rigFlowDir/in.cursor"
rigFlow pump
rigAssert "the rig names its number, the client sends again from there, and the rig holds 5" "$rigRc $( cat "$rigFlowDir/in.cursor" ) $( cat "$rigOwn/out.acked" ) $( rigCount "$rigFlowDir/in" )" "0 5 5 5"
rigIn="$rigTmp/body.txt" ; printf 'six\n' > "$rigIn" ; rigFlow say state ; rigIn=""
printf '0\n' > "$rigFlowDir/in.cursor"
rigFlow pump
rigAssert "a rig that is behind what the client still holds: refused, said, and nothing is dropped" "$rigRc $( grep -c 'REFUSED flow-gap' "$rigTmp/err" ) $( rigCount "$rigOwn/out" )" "125 1 2"
printf '5\n' > "$rigFlowDir/in.cursor"
rigFlow pump
rigAssert "with the rig’s cursor back, the held ones are acknowledged and the new one goes" "$rigRc $( cat "$rigFlowDir/in.cursor" ) $( cat "$rigOwn/out.acked" )" "0 6 6"

echo "-- 5. the rig’s messages --"
rigAppend offer $'brief line\nsecond "line"'
rigAppend grant 'g'
rigFlow pump
rigAssert "taken in order, kept before the cursor moves" "$rigRc $( rigCount "$rigOwn/in" ) $( cat "$rigOwn/in.cursor" ) $( head -n 1 "$rigOwn/in/0000000002" )" "0 2 2 grant"
rigAssert "the body keeps its line break and its quotes" "$( sed -n 3p "$rigOwn/in/0000000001" )" 'second "line"'
printf '1\n' > "$rigOwn/in.cursor"
rigFlow pump
rigAssert "a cursor that did not move: the same message again, one entry, the cursor on" "$rigRc $( rigCount "$rigOwn/in" ) $( cat "$rigOwn/in.cursor" )" "0 2 2"
rigAppend stop 's'
rigFlow pump --wait 3
rigAssert "a round that waits takes the next message" "$( cat "$rigOwn/in.cursor" )" "3"

echo "-- 6. the rig no longer holds what the cursor needs --"
rigAppend offer 'four'
rigAppend offer 'five'
touch -t 202001010000 "$rigFlowDir/out/0000000001" "$rigFlowDir/out/0000000002" "$rigFlowDir/out/0000000003" "$rigFlowDir/out/0000000004"
printf '1\n' > "$rigOwn/in.cursor"
rigFlow pump
rigAssert "the cursor moves to just before what the rig keeps, and the loss is said" "$rigRc $( cat "$rigOwn/in.cursor" ) $( grep -c 'no longer holds its messages 2 to 4' "$rigTmp/err" ) $( rigCount "$rigOwn/in" )" "0 4 1 3"
rigFlow pump
rigAssert "the next round takes the kept one" "$( cat "$rigOwn/in.cursor" ) $( sed -n 1p "$rigOwn/lost.log" | grep -c 'messages 2 to 4' )" "5 1"
rigFlow status
rigAssert "the status counts the lost range" "$( cat "$rigTmp/out" )" "FLOW out-unsent 0 out-acked 6 in-cursor 5 lost-ranges 1"

echo "-- 7. a kind that is no kind --"
rigBefore="$( ls "$rigOwn/out" )"
rigIn="$rigTmp/body.txt" ; printf 'x\n' > "$rigIn" ; rigFlow say offer ; rigIn=""
rigAssert "refused at say, nothing kept" "$rigRc $( ls "$rigOwn/out" )" "1 $rigBefore"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
