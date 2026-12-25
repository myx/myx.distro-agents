#!/usr/bin/env bash
## AgentsRigProxyClientCheck -- the route of a tool call to the rig, run, not read: in rig-client mode the operations of a tool of rig-proxied-tools.list are run on the rig, as they are on the rig itself.
## Held: the call gives what the rig’s tool gave and uses one connection; a file of this machine is not sent and the call is refused with the reason; an operation of rig-never.list stays local; a workspace that is not a rig client runs the tool as before.
## Over a stand-in `ssh`; no network. Offline; only the rig’s own trees are written.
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
rigTmp="$( rigTempDir AgentsRigProxyClientCheck )" || exit 1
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
rigSlack="$rigPackage/sh-scripts/DistroAgentsSlack.fn.sh"

echo "-- 1. a call of a listed tool --"
rigAs client-boss rig-client bash "$rigSlack" --slack-conversations-roster
rigAssert "the operation is made on the rig: its own answer comes back (the rig holds no Slack token here, so it ends 1 and says so), over one connection" "$rigRc $( grep -c 'ERROR' "$rigTmp/err" | awk '{ print ( $1 > 0 ) ? "said" : "silent" ; }' ) $( rigCalls )" "1 said 1"
rigAs client-boss rig-client bash "$rigSlack" --slack-conversations-roster
rigAssert "a second call uses the same connection" "$( rigCalls )" "1"

echo "-- 2. what is not sent --"
rigAs client-boss rig-client bash "$rigSlack" --slack-file-share some.txt
rigAssert "an operation that takes a file of this machine is refused with the reason, and the rig is not asked" "$rigRc $( grep -c 'takes no file of this machine' "$rigTmp/err" ) $( rigCalls )" "1 1 1"
rigAs client-boss rig-client bash "$rigSlack" --slack-send-message --from-file /etc/hosts
rigAssert "an option that names a file is refused the same way" "$rigRc $( grep -c 'takes no file of this machine' "$rigTmp/err" ) $( rigCalls )" "1 1 1"
rigAs client-boss rig-client bash "$rigSlack" --intern-no-such-step
rigAssert "an operation of rig-never.list stays local: the tool answers, and the rig is not asked" "$( [ "$rigRc" != 0 ] && echo failed ) $( rigCalls )" "failed 1"

echo "-- 3. a workspace that is no rig client --"
rigAs client-boss just-agents bash "$rigSlack" --slack-conversations-roster
rigAssert "the tool runs here as before, with its own answer, and the rig is not asked" "$( [ "$rigRc" != 0 ] && echo failed ) $( grep -c 'ERROR' "$rigTmp/err" | awk '{ print ( $1 > 0 ) ? "said" : "silent" ; }' ) $( rigCalls )" "failed said 1"

echo "-- 4. a human at the console --"
rigAs client-boss rig-client bash "$rigTools" --rig-run DistroAgentsTesting --no-such-operation-here
rigAssert "the owner runs an operation of a tool that is not on the list on the rig: the tool answers there" "$( [ "$rigRc" != 0 ] && echo failed ) $( grep -c 'DistroAgentsTesting' "$rigTmp/err" | awk '{ print ( $1 > 0 ) ? "said" : "silent" ; }' )" "failed said"
rigAs client-boss rig-client bash "$rigTools" --rig-run --as keeper-x DistroAgentsSlack --slack-conversations-roster
rigAssert "with --as the owner names the member it acts as, and the call is made" "$( grep -c 'ERROR' "$rigTmp/err" | awk '{ print ( $1 > 0 ) ? "said" : "silent" ; }' )" "said"
rigAs client-boss rig-client bash "$rigTools" --rig-run DistroAgentsSlack --slack-file-share some.txt
rigAssert "a file of this machine is refused here too, with the reason" "$rigRc $( grep -c 'takes no file of this machine' "$rigTmp/err" )" "1 1"
rigAs client-ada rig-client bash "$rigTools" --rig-run DistroAgentsTesting --no-such-operation-here
rigAssert "a contact at tier-admin is refused the console: 125 and tier" "$rigRc $( grep -c 'REFUSED tier' "$rigTmp/err" )" "125 1"
rigAs client-boss just-agents bash "$rigTools" --rig-run DistroAgentsSlack --slack-conversations-roster
rigAssert "a workspace that is no rig client says that nothing was run on the rig" "$rigRc $( grep -c 'nothing was run on the rig' "$rigTmp/err" )" "1 1"

echo "-- 5. an agent of the team on the client --"
rigAs client-ada rig-client env MDAT_SPAWN_AGENT=magic-coordinator bash "$rigSlack" --slack-conversations-roster
rigAssert "the call carries the member that acts here, and the rig’s act-as gate refuses it for a contact below tier-owner: tier" "$rigRc $( grep -c 'REFUSED tier' "$rigTmp/err" )" "125 1"
rigAs client-boss rig-client env MDAT_SPAWN_AGENT=magic-coordinator bash "$rigSlack" --slack-conversations-roster
rigAssert "for the owner the same call is made, as that member, and the tool answers" "$( grep -c 'ERROR' "$rigTmp/err" | awk '{ print ( $1 > 0 ) ? "said" : "silent" ; }' ) $( grep -c 'REFUSED' "$rigTmp/err" )" "said 0"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
