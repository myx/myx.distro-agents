#!/usr/bin/env bash
## AgentsRigOfferDecideCheck -- what a rig client does with an offer of the rig, run, not read: it is asked each time unless a standing word of MDAT_RIG_OFFER_ALLOW covers it.
## Held: an offer that no word covers waits and is said on standard error; `decide accept` or a refusal code answers it; a kind or place the client does not have is refused by its code with no question; an offer that a word covers
## is accepted with no question; an answer after the offer’s time is `expired` and sends nothing; an offer id that is none, an answer that is none, and an offer that is not waiting are refused with nothing sent.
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
rigTmp="$( rigTempDir AgentsRigOfferDecideCheck )" || exit 1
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
rigOffer(){ ## kind, place, [seconds to answer] -- an offer from the rig to the client boss, its id in rigOfferId
	printf 'Do the work\n' > "$rigTmp/brief.txt"
	rigIn="$rigTmp/brief.txt" rigAs rig team-rig bash "$rigTool" --rig-client-offer --client boss-laptop --kind "$1" --place "$2" --seconds 600 --answer-seconds "${3:-3600}" ; rigIn=""
	rigOfferId="$( sed -n 's/^RIG-OFFER: \([^ ]*\) .*/\1/p' "$rigTmp/out" )"
}
rigLogLast(){ ## offer id -- the last words of its log on the rig, without the time
	tail -n 1 "$rigFlowDir/offers/$1.log" | cut -d' ' -f2-
}
rigAs rig team-rig bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd boss "contact:rig:spawn/ws/**:human-owner:20261224T000000Z" rig' > /dev/null

echo "-- 0. no preset for the agents of the rig --"
rigOffer plain-agent .skillset-shared ; rigNoPreset="$rigOfferId"
rigFlow pump
rigAssert "refused with harness-missing, and no question" "$( rigLogLast "$rigNoPreset" ) $( grep -c '^ASK' "$rigTmp/err" )" "refused harness-missing 0"
printf 'MDAT_RIG_OFFER_PRESET=rig-plain\n' >> "$rigTmp/client-boss/ws/.local/.agents/magic-team.agent.env"

echo "-- 1. no word covers it: it waits --"
rigOffer plain-agent .skillset-shared ; rigWaiting="$rigOfferId"
rigFlow pump
rigAssert "the offer is kept as asked, and the question is said with the way to answer" "$rigRc $( sed -n 1p "$rigOwn/offers/$rigWaiting.status" ) $( grep -c "^ASK rig offer $rigWaiting: start a plain-agent in .skillset-shared for 600s" "$rigTmp/err" ) $( grep -c 'rig-flow decide' "$rigTmp/err" )" "0 asked 1 1"
rigFlow offers
rigAssert "the offers list names it" "$( grep -F "$rigWaiting" "$rigTmp/out" )" "$( printf '%s\tasked\tplain-agent\t.skillset-shared' "$rigWaiting" )"
rigAssert "the rig has heard nothing" "$( rigLogLast "$rigWaiting" )" "offered"

echo "-- 2. the human-owner decides --"
rigFlow decide "$rigWaiting" accept
rigAssert "accepted: said answered" "$rigRc $( sed -n 1p "$rigOwn/offers/$rigWaiting.status" )" "0 answered accept"
rigFlow pump
rigAssert "the rig granted it, and the client holds the grant" "$( rigLogLast "$rigWaiting" ) $( grep -l '^grant' "$rigOwn"/in/* | awk 'END { print NR ; }' )" "granted 1"
rigBefore="$( grep -l -x answer "$rigOwn"/out/* | awk 'END { print NR ; }' )"
rigFlow decide "$rigWaiting" accept
rigAssert "answered again: refused, no second answer kept" "$rigRc $( grep -l -x answer "$rigOwn"/out/* | awk 'END { print NR ; }' )" "1 $rigBefore"
rigOffer plain-agent .skillset-shared ; rigRefused="$rigOfferId"
rigFlow pump
rigFlow decide "$rigRefused" busy
rigFlow pump
rigAssert "a refusal code is the answer, and the rig starts nothing" "$( rigLogLast "$rigRefused" ) $( grep -l "offerId: $rigRefused" "$rigFlowDir"/out/* | awk 'END { print NR ; }' )" "refused busy 1"

echo "-- 3. a kind or a place the client does not have --"
rigOffer other-kind .skillset-shared ; rigKind="$rigOfferId"
rigOffer plain-agent no-such-place ; rigPlace="$rigOfferId"
rigFlow pump
rigAssert "no question, and the refusal codes go up" "$( rigLogLast "$rigKind" ) | $( rigLogLast "$rigPlace" ) | $( grep -c '^ASK' "$rigTmp/err" )" "refused kind-not-allowed | refused place-unknown | 0"

echo "-- 4. a word covers it --"
printf "MDAT_RIG_OFFER_ALLOW=plain-agent/.skillset-shared\n" >> "$rigTmp/client-boss/ws/.local/.agents/magic-team.agent.env"
rigOffer plain-agent .skillset-shared ; rigStanding="$rigOfferId"
rigOffer plain-agent .skillset-.local ; rigOther="$rigOfferId"
rigFlow pump
rigAssert "accepted at once with no question, and the rig granted it" "$( rigLogLast "$rigStanding" ) $( grep -c "^ASK rig offer $rigStanding" "$rigTmp/err" )" "granted 0"
rigAssert "a place the word does not name still waits" "$( rigLogLast "$rigOther" )" "offered"

echo "-- 5. past its time --"
rigOffer plain-agent .skillset-.local 1 ; rigLate="$rigOfferId"
rigFlow pump
sleep 2
rigFlow decide "$rigLate" accept
rigAssert "a late answer: refused, said expired, sent nothing" "$rigRc $( sed -n 1p "$rigOwn/offers/$rigLate.status" ) $( grep -c 'is past its time' "$rigTmp/err" )" "1 expired 1"

echo "-- 6. what is none --"
rigFlow decide not-an-offer accept
rigAssert "an id that is none" "$rigRc" "1"
rigFlow decide "$rigOther" 'Bad_Code'
rigAssert "an answer that is none" "$rigRc" "1"
rigFlow decide offer-20990101T000000Z-9 accept
rigAssert "an offer that is not known" "$rigRc" "1"
rigFlow decide "$rigOther"
rigAssert "no answer given" "$rigRc" "1"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
