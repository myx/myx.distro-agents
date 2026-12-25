#!/usr/bin/env bash
## AgentsRigSpawnOfferCheck -- an offer of the rig to start an agent on a rig client’s machine, run, not read: the rig side and the answer over the flow lane.
## Held: no grant, no offer; with the grant, one `offer` message with its fields and brief, and a record with a log; an `accept` in time makes one `grant` message and the state `granted`; a refusal or a late answer makes
## none; a repeated answer makes no second grant; `running` and a handback move the state; the list names each offer with its state, and one past its time reads `expired`; arguments that are none are refused with nothing written.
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
rigTmp="$( rigTempDir AgentsRigSpawnOfferCheck )" || exit 1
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
rigFlow(){ ## words... -- `--rig-flow` of the client boss
	rigAs client-boss rig-client bash "$rigTools" --rig-flow "$@"
}
rigOffer(){ ## brief, words... -- `--rig-client-offer` as the human-owner of the rig
	local offerBrief="$1" ; shift
	printf '%s\n' "$offerBrief" > "$rigTmp/brief.txt"
	rigIn="$rigTmp/brief.txt" rigAs rig team-rig bash "$rigTool" --rig-client-offer "$@" ; rigIn=""
}
rigSay(){ ## kind, body -- one message of the client boss for the rig
	printf '%s\n' "$2" > "$rigTmp/say.txt"
	rigIn="$rigTmp/say.txt" rigFlow say "$1" > /dev/null ; rigIn=""
}
rigState(){ ## offer id -- the state the list gives
	rigAs rig team-rig bash "$rigTool" --rig-client-offers --client boss-laptop
	awk -F'\t' -v idText="$1" '$1 == idText { print $3 ; }' "$rigTmp/out"
}
rigLogWords(){ ## offer id -- the words of its log, in order
	awk '{ printf "%s ", $2 ; }' "$rigFlowDir/offers/$1.log"
}
rigOfferArgs=( --client boss-laptop --kind plain-agent --place .skillset-shared --seconds 600 )

printf 'MDAT_RIG_OFFER_PRESET=rig-plain\n' >> "$rigTmp/client-boss/ws/.local/.agents/magic-team.agent.env"
echo "-- 1. no grant, no offer --"
rigOffer "Fix the build" "${rigOfferArgs[@]}"
rigAssert "refused for the grant, and nothing is written" "$rigRc $( grep -c 'grant' "$rigTmp/err" ) $( ls "$rigFlowDir" 2> /dev/null | awk 'END { print NR ; }' )" "1 1 0"

echo "-- 2. with the grant --"
rigAs rig team-rig bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd boss "contact:rig:spawn/ws/**:human-owner:20261224T000000Z" rig' > /dev/null
rigOffer $'Fix the build\nof the second line' "${rigOfferArgs[@]}"
rigOfferId="$( sed -n 's/^RIG-OFFER: \([^ ]*\) .*/\1/p' "$rigTmp/out" )"
rigAssert "one offer: the id, the client and message number 1" "$rigRc $( sed -n 's/^RIG-OFFER: [^ ]* \(.*\)$/\1/p' "$rigTmp/out" )" "0 boss-laptop 1"
rigAssert "its message holds the fields and the brief" "$( head -n 1 "$rigFlowDir/out/0000000001" ) $( sed -n 2,6p "$rigFlowDir/out/0000000001" | tr '\n' '|' ) $( sed -n 8,9p "$rigFlowDir/out/0000000001" | tr '\n' '|' )" "offer offerId: $rigOfferId|agentKind: plain-agent|placeName: .skillset-shared|limitSeconds: 600|answerSeconds: 3600| Fix the build|of the second line|"
rigAssert "its record has the state offered" "$( rigState "$rigOfferId" ) $( rigLogWords "$rigOfferId" )" "offered offered "

echo "-- 3. the client accepts --"
rigFlow pump
rigAssert "the client holds the offer" "$( head -n 1 "$rigOwn/in/0000000001" ) $( grep -c "^offerId: $rigOfferId\$" "$rigOwn/in/0000000001" )" "offer 1"
rigSay answer $'offerId: '"$rigOfferId"$'\ndecision: accept'
rigFlow pump
rigAssert "the rig granted: the state and one grant message" "$( rigState "$rigOfferId" ) $( rigLogWords "$rigOfferId" ) $( ls "$rigFlowDir/out" | awk 'END { print NR ; }' ) $( head -n 1 "$rigFlowDir/out/0000000002" )" "granted offered accepted granted  2 grant"
rigFlow pump
rigAssert "the client holds the grant and names the offer" "$( head -n 1 "$rigOwn/in/0000000002" ) $( sed -n 2p "$rigOwn/in/0000000002" )" "grant offerId: $rigOfferId"
rigSay answer $'offerId: '"$rigOfferId"$'\ndecision: accept'
rigFlow pump
rigAssert "the answer again has no second effect" "$( ls "$rigFlowDir/out" | awk 'END { print NR ; }' ) $( rigLogWords "$rigOfferId" )" "2 offered accepted granted "
rigSay state $'offerId: '"$rigOfferId"$'\nstate: running'
rigFlow pump
rigAssert "a running state moves it" "$( rigState "$rigOfferId" )" "running"
rigSay handback $'offerId: '"$rigOfferId"$'\ntext: done'
rigFlow pump
rigAssert "a handback ends it" "$( rigState "$rigOfferId" )" "ended"

echo "-- 4. a refusal and a late answer --"
rigOffer "Second brief" "${rigOfferArgs[@]}"
rigSecond="$( sed -n 's/^RIG-OFFER: \([^ ]*\) .*/\1/p' "$rigTmp/out" )"
rigOffer "Third brief" --client boss-laptop --kind plain-agent --place .skillset-shared --seconds 600 --answer-seconds 1
rigThird="$( sed -n 's/^RIG-OFFER: \([^ ]*\) .*/\1/p' "$rigTmp/out" )"
rigFlow pump
rigSay answer $'offerId: '"$rigSecond"$'\ndecision: policy-closed'
sleep 2
rigSay answer $'offerId: '"$rigThird"$'\ndecision: accept'
rigFlow pump
rigAssert "a refusal is refused with its code, and no grant came of it" "$( rigState "$rigSecond" ) $( rigLogWords "$rigSecond" ) $( grep -l "offerId: $rigSecond" "$rigFlowDir"/out/* 2> /dev/null | awk 'END { print NR ; }' )" "refused offered refused  1"
rigAssert "a late accept is expired, and no grant came of it" "$( rigState "$rigThird" ) $( rigLogWords "$rigThird" ) $( grep -l "^grant" "$rigFlowDir"/out/* 2> /dev/null | awk 'END { print NR ; }' )" "expired offered expired  1"
rigAs rig team-rig bash "$rigTool" --rig-client-offers
rigAssert "the list names each offer, one row each" "$( awk 'END { print NR ; }' "$rigTmp/out" ) $( awk -F'\t' '$1 == "'"$rigOfferId"'" { print $2 " " $4 " " $5 ; }' "$rigTmp/out" )" "3 boss-laptop plain-agent .skillset-shared"

echo "-- 5. arguments that are none --"
rigBefore="$( ls "$rigFlowDir/offers" | awk 'END { print NR ; }' )"
rigOffer "x" --client nobody-here --kind plain-agent --place .skillset-shared --seconds 60
rigAssert "a client that is not recorded: refused" "$rigRc" "1"
rigOffer "x" --client boss-laptop --kind 'Bad Kind' --place .skillset-shared --seconds 60
rigAssert "a kind with a space and capitals: refused" "$rigRc" "1"
rigOffer "x" --client boss-laptop --kind plain-agent --place .skillset-shared --seconds 0
rigAssert "no seconds: refused" "$rigRc" "1"
rigOffer "" --client boss-laptop --kind plain-agent --place .skillset-shared --seconds 60
rigAssert "an empty brief: refused" "$rigRc" "1"
rigAssert "nothing of those was written" "$( ls "$rigFlowDir/offers" | awk 'END { print NR ; }' )" "$rigBefore"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
