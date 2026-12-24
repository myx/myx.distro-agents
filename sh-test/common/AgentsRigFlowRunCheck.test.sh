#!/usr/bin/env bash
## AgentsRigFlowRunCheck -- the flow of a rig client kept going (`--rig-flow run`), run, not read: the rig’s offers are taken as they come with no round started by hand.
## Held: a running flow takes an offer that a standing word covers and the rig grants it; one that waits is said in its log and listed; a second flow in the same workspace is refused; `stop` ends it and removes its pid;
## a rig that revokes the client ends it by itself, with its words in the log and no process left.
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
rigTmp="$( rigTempDir AgentsRigFlowRunCheck )" || exit 1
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
rigField(){ printf '%s' "$1" | LC_ALL=C awk -v path="$2" -v optional=1 -f "$rigHere/harness/AgentsHarnessJsonField.awk" || : ; }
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
rigOffer(){ ## kind, place -- an offer from the rig to the client boss, its id in rigOfferId
	printf 'Do the work\n' > "$rigTmp/brief.txt"
	rigIn="$rigTmp/brief.txt" rigAs rig team-rig bash "$rigTool" --rig-client-offer --client boss-laptop --kind "$1" --place "$2" --seconds 600 ; rigIn=""
	rigOfferId="$( sed -n 's/^RIG-OFFER: \([^ ]*\) .*/\1/p' "$rigTmp/out" )"
}
rigUntil(){ ## seconds, words... -- the words run until they succeed, every half second, up to those seconds
	local untilLeft=$(( $1 * 2 )) ; shift
	while ! "$@" > /dev/null 2>&1 ; do
		untilLeft=$(( untilLeft - 1 )) ; [ "$untilLeft" -gt 0 ] || return 1
		sleep 0.5
	done
}
rigLogLast(){ ## offer id -- the last words of its log on the rig, without the time
	tail -n 1 "$rigFlowDir/offers/$1.log" 2> /dev/null | cut -d' ' -f2-
}
rigIsLogged(){ ## offer id, words -- whether the log of the offer ends in those words
	[ "$( rigLogLast "$1" )" = "$2" ]
}
rigAs rig team-rig bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessllowAdd boss "contact:rig:spawn/ws/**:human-owner:20261224T000000Z" rig' > /dev/null
printf "MDAT_RIG_OFFER_ALLOW=plain-agent/.skillset-shared\nMDAT_RIG_OFFER_PRESET=rig-plain\n" >> "$rigTmp/client-boss/ws/.local/.agents/magic-team.agent.env"

echo "-- 1. the flow runs --"
( cd "$rigTmp/client-boss/ws" && exec env -i MDAT_WORKSPACE_MODE=rig-client HOME="$rigTmp/client-boss/home" PATH="$rigPath" MMDAPP="$rigTmp/client-boss/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/client-boss/data" bash "$rigTools" --rig-flow run --wait 1 ) > "$rigTmp/run.out" 2>&1 &
rigRunPid=$!
rigAssert "it is running, and its pid file names it" "$( rigUntil 10 test -s "$rigOwn/run.pid" && kill -0 "$( cat "$rigOwn/run.pid" )" && echo yes )" "yes"
rigOffer plain-agent .skillset-shared ; rigStanding="$rigOfferId"
rigAssert "an offer a standing word covers is accepted and granted with no round by hand" "$( rigUntil 20 rigIsLogged "$rigStanding" granted && echo granted )" "granted"
rigOffer plain-agent .skillset-.local ; rigWaiting="$rigOfferId"
rigUntil 20 grep -q "^ASK rig offer $rigWaiting" "$rigOwn/run.log"
rigAssert "one that waits is said in the log of the flow, and listed" "$( grep -c "^ASK rig offer $rigWaiting" "$rigOwn/run.log" ) $( rigFlow offers ; grep -c "^$rigWaiting	asked" "$rigTmp/out" )" "1 1"

echo "-- 2. one flow in a workspace --"
rigFlow run --wait 1
rigAssert "a second one is refused, said" "$rigRc $( grep -c 'runs already' "$rigTmp/err" )" "1 1"

echo "-- 3. stop --"
rigFlow stop
rigAssert "the process is gone and its pid file with it" "$( kill -0 "$rigRunPid" 2> /dev/null && echo alive || echo gone ) $( [ -e "$rigOwn/run.pid" ] && echo kept || echo removed )" "gone removed"
wait "$rigRunPid" 2> /dev/null

echo "-- 4. a rig that revokes the client --"
( cd "$rigTmp/client-boss/ws" && exec env -i MDAT_WORKSPACE_MODE=rig-client HOME="$rigTmp/client-boss/home" PATH="$rigPath" MMDAPP="$rigTmp/client-boss/ws" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/client-boss/data" bash "$rigTools" --rig-flow run --wait 1 ) > "$rigTmp/run.out" 2>&1 &
rigRunPid=$!
rigUntil 10 test -s "$rigOwn/run.pid"
rigAs rig team-rig bash "$rigTool" --revoke-rig-client boss-laptop
rigRevokeRc="$rigRc" ; rigRevokeSaid="$( tr "\n" "|" < "$rigTmp/err" | cut -c1-200 )"
rigAssert "it ends by itself, with its words in the log" "$( rigUntil 20 bash -c "! kill -0 $rigRunPid" && echo ended ) $( grep -c 'the rig refused this client; the flow ends' "$rigOwn/run.log" )" "ended 1"
echo "  INFO revoke rc=$rigRevokeRc said=$rigRevokeSaid log: $( tail -c 500 "$rigOwn/run.log" | tr "\n" "|" )"
wait "$rigRunPid" 2> /dev/null

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
