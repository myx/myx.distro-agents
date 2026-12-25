#!/usr/bin/env bash
## AgentsRigSessionRegistryCheck -- the sessions of the rig’s clients as the rig lists them, run, not read: `--rig-client-sessions [--client <id>]`, the sessions the rig started on a client (from its offers) and those a client announces
## of its own over the flow lane (the message kind `session`).
## Held: an announced session is kept once in the rig’s registry, a later announcement of the same id replaces it; the list has a row for each, remote ones from the offers with their state and local ones as announced, in the order of
## the ids; `--client` narrows it; an id that is no id, a message with no id, and a state word that is none are kept nowhere; a client sees none of another’s.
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
rigTmp="$( rigTempDir AgentsRigSessionRegistryCheck )" || exit 1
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
rigFlowDir="$rigTmp/rig/ws/.local/agents/rig-flow/boss-laptop"
rigFlow(){ ## words... -- `--rig-flow` of the client boss
	rigAs client-boss rig-client bash "$rigTools" --rig-flow "$@"
}
rigSay(){ ## body -- one `session` message of the client boss, sent
	printf '%s\n' "$1" > "$rigTmp/say.txt"
	rigIn="$rigTmp/say.txt" rigFlow say session > /dev/null ; rigIn=""
	rigFlow pump
}
rigList(){ ## words... -- `--rig-client-sessions` on the rig; the rows in out
	rigAs rig team-rig bash "$rigTool" --rig-client-sessions "$@"
}
rigAs rig team-rig bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd boss "contact:rig:spawn/ws/**:human-owner:20261224T000000Z" rig' > /dev/null
printf 'MDAT_RIG_OFFER_PRESET=rig-plain\nMDAT_RIG_OFFER_ALLOW=plain-agent/.skillset-shared\n' >> "$rigTmp/client-boss/ws/.local/.agents/magic-team.agent.env"

echo "-- 1. nothing yet --"
rigList
rigAssert "no session: no row, rc 0" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"

echo "-- 2. a client announces its own --"
rigSay $'sessionId: sess-b\nstatus: running\nmember: keeper-x\nstartedAt: 2026-12-24T10:00:00Z'
rigSay $'sessionId: sess-a\nstatus: ended\nmember: -\nstartedAt: 2026-12-24T09:00:00Z'
rigList
rigAssert "a row each, local, in the order of the ids" "$rigRc $( tr '\t\n' ' |' < "$rigTmp/out" )" "0 local sess-a boss-laptop ended - 2026-12-24T09:00:00Z|local sess-b boss-laptop running keeper-x 2026-12-24T10:00:00Z|"
rigSay $'sessionId: sess-b\nstatus: ended\nmember: keeper-x\nstartedAt: 2026-12-24T10:00:00Z'
rigList
rigAssert "the same id again replaces its row" "$( grep -c '^local' "$rigTmp/out" ) $( grep -c 'sess-b.*ended' "$rigTmp/out" )" "2 1"

echo "-- 3. what is kept nowhere --"
rigBefore="$( ls "$rigFlowDir/sessions" | awk 'END { print NR ; }' )"
rigSay $'sessionId: ../escape\nstatus: running\nmember: -\nstartedAt: -'
rigSay $'status: running\nmember: -\nstartedAt: -'
rigSay $'sessionId: sess-c\nstatus: weird state\nmember: -\nstartedAt: -'
rigAssert "an id that is none, no id, and a status that is none are not kept" "$( ls "$rigFlowDir/sessions" | awk 'END { print NR ; }' ) $( [ -e "$rigFlowDir/escape.md" ] && echo escaped || echo none )" "$rigBefore none"

echo "-- 4. the sessions the rig started --"
printf 'Do the work\n' > "$rigTmp/brief.txt"
rigIn="$rigTmp/brief.txt" rigAs rig team-rig bash "$rigTool" --rig-client-offer --client boss-laptop --kind plain-agent --place .skillset-shared --seconds 600 ; rigIn=""
rigOfferId="$( sed -n 's/^RIG-OFFER: \([^ ]*\) .*/\1/p' "$rigTmp/out" )"
rigList
rigAssert "an offer is a remote session with the state of its log; the rows are the remote ones first, then the local" "$( awk -F'\t' '{ printf "%s:%s:%s ", $1, $3, $4 ; }' "$rigTmp/out" )" "remote:boss-laptop:offered local:boss-laptop:ended local:boss-laptop:ended "
rigList --client nobody-here
rigAssert "--client narrows the list" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"
rigList --client boss-laptop
rigAssert "and names a client whose rows are all that there is: the offer and two sessions" "$( awk 'END { print NR ; }' "$rigTmp/out" )" "3"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
