#!/usr/bin/env bash
## AgentsRigOfferStartCheck -- the agent a rig client starts for a grant of the rig, run, not read: one plain agent on the preset the client names, limited to the one place of the offer and to its seconds.
## Held: after a grant the client sends `state running`, the console gets the place as its only root and the offer’s seconds, the session folder has the tier `shared`, and the answer goes up as one `handback` that the rig logs as `ended`;
## a run that fails goes up as `state failed` with its code and the rig logs `failed`; a grant for an offer that was not accepted starts nothing.
## Over a stand-in `ssh` that runs the rig’s helper and a stand-in console on the client; no network, no model. Offline; only the rig’s own trees are written.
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
rigTmp="$( rigTempDir AgentsRigOfferStartCheck )" || exit 1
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
rigFlowDir="$rigTmp/rig/ws/.local/agents/rig-flow/boss-laptop" rigOwn="$rigTmp/client-boss/ws/.local/agents/rig-client/flow" rigClientWs="$rigTmp/client-boss/ws"
rigFlow(){ ## words... -- `--rig-flow` of the client boss
	rigAs client-boss rig-client bash "$rigTools" --rig-flow "$@"
}
rigOffer(){ ## seconds -- an offer to the client boss, its id in rigOfferId
	printf 'Do the work\nin two lines\n' > "$rigTmp/brief.txt"
	rigIn="$rigTmp/brief.txt" rigAs rig team-rig bash "$rigTool" --rig-client-offer --client boss-laptop --kind plain-agent --place .skillset-shared --seconds "$1" ; rigIn=""
	rigOfferId="$( sed -n 's/^RIG-OFFER: \([^ ]*\) .*/\1/p' "$rigTmp/out" )"
}
rigLogLast(){ ## offer id -- the last words of its log on the rig, without the time
	tail -n 1 "$rigFlowDir/offers/$1.log" 2> /dev/null | cut -d' ' -f2-
}
rigRounds(){ ## offer id, words -- rounds until the log of the offer ends in those words, up to 20
	local roundsLeft=20
	while [ "$( rigLogLast "$1" )" != "$2" ] && [ "$roundsLeft" -gt 0 ] ; do rigFlow pump > /dev/null ; sleep 0.5 ; roundsLeft=$(( roundsLeft - 1 )) ; done
}
rigStub(){ ## script text -- the stand-in console of the client
	printf '#!/bin/sh\n%s\n' "$1" > "$rigClientWs/DistroAgentsConsole.sh" ; chmod +x "$rigClientWs/DistroAgentsConsole.sh"
}
rigAs rig team-rig bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd boss "contact:rig:spawn/ws/**:human-owner:20261224T000000Z" rig' > /dev/null
printf "MDAT_RIG_OFFER_ALLOW=plain-agent/.skillset-shared\nMDAT_RIG_OFFER_PRESET=rig-start\n" >> "$rigClientWs/.local/.agents/magic-team.agent.env"
for rigPair in 'PRESET_CLI_SERVICE standard-v1' 'PRESET_ENDPOINT_URL http://127.0.0.1:1/v1' 'PRESET_MODEL_OR_MACRO rig-model' 'PRESET_CONTEXT_MAX_SIZE 2000' ; do
	rigAs client-boss rig-client bash "$rigTools" --agents-config-option preset-rig-start --upsert ${rigPair% *} "${rigPair#* }" < /dev/null
	[ "$rigRc" = 0 ] || rigRefuse "the preset of the client did not take ${rigPair% *}: $( cat "$rigTmp/err" )"
done
rigAs client-boss rig-client bash "$rigTools" --intern-directory-resolve .skillset-shared
rigPlace="$( cat "$rigTmp/out" )"
mkdir -p "$rigPlace" || rigRefuse "the place could not be made"

echo "-- 1. a grant starts the agent --"
rigStub 'cat > /dev/null ; printf "ANSWER roots=%s seconds=%s tools=[%s]\n" "$( printf %s "${MDAT_SPAWN_ACCESS_ROOTS:-}" | tr "\n" ";" )" "${MDAT_SPAWN_MAX_SECONDS:-}" "${MDAT_HARNESS_TOOLS_OFF-unset}"'
rigOffer 30 ; rigGood="$rigOfferId"
rigRounds "$rigGood" ended
rigAssert "the rig logged the states in order" "$( awk '{ printf "%s ", $2 ; }' "$rigFlowDir/offers/$rigGood.log" )" "offered accepted granted running ended "
rigAssert "the handback holds the answer: the place is the only root, the seconds are the offer’s, the tools are not switched off" "$( grep -l '^handback' "$rigFlowDir"/in/* | head -n 1 | xargs sed -n 3p )" "text: ANSWER roots=$rigPlace seconds=30 tools=[]"
rigAssert "the offer is ended on the client, and the session folder has the tier shared" "$( sed -n 1p "$rigOwn/offers/$rigGood.status" ) $( cat "$rigClientWs"/.local/agents/sessions/*/security.tier 2> /dev/null | sort -u | tr '\n' ' ' )" "ended shared "

echo "-- 2. a run that fails --"
rigStub 'cat > /dev/null ; exit 3'
rigOffer 30 ; rigBad="$rigOfferId"
rigRounds "$rigBad" failed
rigAssert "the rig logged failed, and the client says with which code" "$( rigLogLast "$rigBad" ) $( sed -n 1p "$rigOwn/offers/$rigBad.status" )" "failed failed 1"

echo "-- 3. the record, and a stop --"
rigAs rig team-rig bash "$rigTool" --rig-client-offer-record "$rigGood"
rigAssert "the record has the fields, each state and the answer of the handback" "$( grep -c '^agent-kind: plain-agent$' "$rigTmp/out" ) $( grep -c '^state: [0-9]* ended$' "$rigTmp/out" ) $( grep -c "^ANSWER roots=$rigPlace seconds=30" "$rigTmp/out" )" "1 1 1"
rigStub 'cat > /dev/null ; sleep 37 & wait'
rigOffer 60 ; rigLong="$rigOfferId"
rigRounds "$rigLong" running
rigAs rig team-rig bash "$rigTool" --rig-client-offer-stop "$rigLong"
rigAssert "the stop is sent, said, and the offer reads stopping" "$rigRc $( grep -c "^RIG-STOP: $rigLong\$" "$rigTmp/out" ) $( rigLogLast "$rigLong" )" "0 1 stopping"
rigRounds "$rigLong" failed
sleep 1
rigAssert "the agent and what it started are gone, and the client says stopped" "$( ps -ax -o command= | grep -c '[s]leep 37' ) $( sed -n 1p "$rigOwn/offers/$rigLong.status" ) $( awk '{ printf "%s ", $2 ; }' "$rigFlowDir/offers/$rigLong.log" )" "0 failed stopped offered accepted granted running stopping failed "
rigAs rig team-rig bash "$rigTool" --rig-client-offer-stop "$rigLong"
rigAssert "a stop for an offer that has ended is refused" "$rigRc" "1"
rigAs rig team-rig bash "$rigTool" --rig-client-offer-stop offer-20990101T000000Z-9
rigAssert "a stop for an offer that is none is refused" "$rigRc" "1"

echo "-- 4. a grant for an offer the client did not accept --"
printf 'Do the work\n' > "$rigTmp/brief.txt"
rigIn="$rigTmp/brief.txt" rigAs rig team-rig bash "$rigTool" --rig-client-offer --client boss-laptop --kind plain-agent --place .skillset-.local --seconds 30 ; rigIn=""
rigOpen="$( sed -n 's/^RIG-OFFER: \([^ ]*\) .*/\1/p' "$rigTmp/out" )"
rigStub 'echo STARTED > "'"$rigTmp"'/started"'
( cd "$rigTmp/rig/ws" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/rig/home" PATH="$rigPath" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" \
	bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlow.decl.include" && AgentsToolsRigFlowAppend "$MMDAPP/.local/agents/rig-flow/boss-laptop/out" grant <<< "offerId: $1"' rig "$rigOpen" ) > /dev/null 2>&1
rigFlow pump
sleep 1
rigAssert "the offer waits, and nothing was started for a grant that came too early" "$( sed -n 1p "$rigOwn/offers/$rigOpen.status" ) $( [ -e "$rigTmp/started" ] && echo started || echo none )" "asked none"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
