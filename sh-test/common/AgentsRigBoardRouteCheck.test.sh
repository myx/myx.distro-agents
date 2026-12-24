#!/usr/bin/env bash
## Behavioural check on the routing of the board reads of a rig client, run rather than read: in rig-client mode the listed reads of DistroAgentsItems (rig-board-calls.list) go to the rig named by
## MDAT_RIG_URL through `ssh`, here a stand-in that runs the rig’s helper; in every other mode, and for every operation that is not listed, the call runs where it always did. Held:
##   1. a client at tier-admin reads an item and the items of a member through the tool itself, and gets what the rig’s own operation prints; its own team data stays empty
##   2. the member the local caller names with the team member option is sent to the rig as the member the call acts as, and the gate there decides (AgentsRigActAsCheck holds the rest)
##   3. a client below tier-admin is refused as the call is (125, the code on standard error)
##   4. a client with no URL set is told what to set, and nothing is started
##   5. the team rig itself, and a workspace in just-agents mode, run the same call locally: the stand-in is not called; so is an operation that is not listed, in rig-client mode
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigItems="$rigPackage/sh-scripts/DistroAgentsItems.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] && [ -f "$rigTools" ] && [ -f "$rigItems" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigKeygen="$( PATH=/usr/bin:/bin command -v ssh-keygen )" || rigRefuse "this machine has no ssh-keygen"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigBoardRouteCheck )" || exit 1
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
rigSide client-a "ssh://rig-client@rig.example" ; rigSide client-b "ssh://rig-client@rig.example" ; rigSide client-n
for rigClient in a b ; do
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
done
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-admin --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id cleo --name Cleo --email cleo@example.org --tier tier-client --reached-by keeper-x
rigIn="$rigTmp/client-a/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact ada --workspace "Laptop 2"
[ "$rigRc" = 0 ] || rigRefuse "the key of client a could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-b/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact cleo --workspace "Desk"
[ "$rigRc" = 0 ] || rigRefuse "the key of client b could not be registered: $( cat "$rigTmp/err" )"
rigIn=""
for rigItem in task-20261006T0900Z-one task-20261006T0910Z-two ; do
	printf 'body of %s\nsecond line\n' "$rigItem" > "$rigTmp/body"
	rigIn="$rigTmp/body" rigAs rig team-rig bash "$rigItems" --create-running --team-member keeper-x "$rigItem.md" --upsert-from-stdin
	[ "$rigRc" = 0 ] && [ -f "$rigTmp/rig/data/board/running/$rigItem.md" ] || rigRefuse "a board item could not be made: $( cat "$rigTmp/err" )"
done
rigIn=""
rigBoard="$rigTmp/rig/data/board"
## the rig’s end, as a forced command would start it, and a stand-in ssh that records its words and runs it
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
mkdir -p "$rigTmp/bin"
cat > "$rigTmp/bin/ssh" <<RIG_SSH
#!/usr/bin/env bash
printf 'called\n' >> "$rigTmp/ssh.calls"
exec bash "$rigTmp/carrier.sh"
RIG_SSH
chmod +x "$rigTmp/bin/ssh"
rigCalls(){ [ -f "$rigTmp/ssh.calls" ] && awk 'END { print NR ; }' "$rigTmp/ssh.calls" || echo 0 ; }

echo "-- 1. the tool itself, in rig-client mode --"
rigAs client-a rig-client bash "$rigItems" --get-board-item task-20261006T0900Z-one.md
rigAssert "an item is read: the rig’s bytes, return code 0" "$rigRc $( cmp -s "$rigTmp/out" "$rigBoard/running/task-20261006T0900Z-one.md" && echo same || echo different )" "0 same"
rigAs client-a rig-client bash "$rigItems" --get-my-board-items keeper-x
rigAssert "the items of a member are read: both of them" "$rigRc $( grep -c -E 'task-20261006T09(00|10)Z-(one|two)' "$rigTmp/out" )" "0 2"
rigAssert "the client’s own team data is empty" "$( find "$rigTmp/client-a/data" -type f 2> /dev/null | awk 'END { print NR ; }' )" "0"

echo "-- 2. the member the local caller names --"
rigAs client-a rig-client bash "$rigItems" --get-board-item --team-member someone-else task-20261006T0900Z-one.md
rigAssert "sent to the rig: a contact at tier-admin with no grant is refused, naming the member" "$rigRc $( grep -c -F "REFUSED tier someone-else tier-owner" "$rigTmp/err" )" "125 1"

echo "-- 3. refused --"
rigAs client-b rig-client bash "$rigItems" --get-board-item task-20261006T0900Z-one.md
rigAssert "a client at tier-client: 125, the code and the minimum on standard error" "$rigRc $( grep -c -F 'REFUSED tier tier-admin' "$rigTmp/err" )" "125 1"

echo "-- 4. no URL --"
rigCallsBefore="$( rigCalls )"
rigAs client-n rig-client bash "$rigItems" --get-board-item task-20261006T0900Z-one.md
rigAssert "the setting is named, and nothing was started" "$rigRc $( grep -c -F 'MDAT_RIG_URL' "$rigTmp/err" ) $( rigCalls )" "1 1 $rigCallsBefore"

echo "-- 5. everything else runs where it always did --"
rigCallsBefore="$( rigCalls )"
rigAs rig team-rig bash "$rigItems" --get-board-item --team-member keeper-x task-20261006T0900Z-one.md
rigAssert "the team rig reads its own board" "$rigRc $( cmp -s "$rigTmp/out" "$rigBoard/running/task-20261006T0900Z-one.md" && echo same || echo different ) $( rigCalls )" "0 same $rigCallsBefore"
rigAs client-a just-agents bash "$rigItems" --get-board-item task-20261006T0900Z-one.md
rigAssert "a workspace in just-agents mode does not call the rig" "$( rigCalls )" "$rigCallsBefore"
rigAs client-a rig-client bash "$rigItems" --upsert-inbox-note --team-member keeper-x note-none.md --from-file /dev/null
rigAssert "an operation that is not listed does not call the rig, in rig-client mode" "$( rigCalls )" "$rigCallsBefore"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
