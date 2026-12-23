#!/usr/bin/env bash
## Behavioural check on the remote board call of a rig client over a stand-in carrier, run rather than read: a client workspace in rig-client mode with its key, and a rig in team-rig mode with a board and the
## clients registered. The carrier runs the rig’s helper, `--intern-rig-gateway --stdio`, in the rig; two pipes join it to the client. No network. Held:
##   1. a client at tier-admin calls a listed read of the board and gets what the rig’s own operation prints: the same bytes, the rig’s return code, and nothing written on the client
##   2. a listed read with its listed options gives the lines asked for, and a read of an item that is not there says so with the rig’s return code
##   3. refused, with the code on standard error and the return code 125: a client below tier-admin (`tier`), an operation that is not listed (`not-listed`), an option that is not listed for the operation
##      (`not-listed`, so a client cannot name its own team member), a name that is no item name (`not-listed`), and a revoked client (`revoked`); and the rig’s board is as it was
##   4. nothing of the call is kept on the client: no cache, no team data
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
rigTmp="$( rigTempDir AgentsRigBoardCallCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
rigSide(){ ## side -- a workspace of that name: its tree, the owner’s console account, and a member the rig can name
	mkdir -p "$rigTmp/$1/ws/.local/.agents" "$rigTmp/$1/ws/.local/agents" "$rigTmp/$1/ws/.local/temp" "$rigTmp/$1/home" "$rigTmp/$1/data"
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigTmp/$1/ws/.local/.agents/magic-team.agent.env"
	mkdir -p "$rigTmp/$1/ws/.local/agents/members/keeper-x"
	printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/SKILL.md"
	printf 'rig\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
}
rigAs(){ ## side, mode, words... -- one call as a clean child of that side: its standard input the file rigIn, else none; stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/$asSide/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigIn=""
rigSide rig
for rigClient in a b c ; do
	rigSide "client-$rigClient"
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
done
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-admin --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id cleo --name Cleo --email cleo@example.org --tier tier-client --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id dan --name Dan --email dan@example.org --tier tier-admin --reached-by keeper-x
rigIn="$rigTmp/client-a/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact ada --workspace "Laptop 2"
[ "$rigRc" = 0 ] || rigRefuse "the key of client a could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-b/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact cleo --workspace "Desk"
[ "$rigRc" = 0 ] || rigRefuse "the key of client b could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-c/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact dan --workspace "Old"
[ "$rigRc" = 0 ] || rigRefuse "the key of client c could not be registered: $( cat "$rigTmp/err" )"
rigIn=""
rigClientC=dan-old
for rigItem in task-20261006T0900Z-one task-20261006T0910Z-two ; do
	printf 'body of %s\nsecond line\nthird line\n' "$rigItem" > "$rigTmp/body"
	rigIn="$rigTmp/body" rigAs rig team-rig bash "$rigItems" --create-running --team-member keeper-x "$rigItem.md" --upsert-from-stdin
	[ "$rigRc" = 0 ] && [ -f "$rigTmp/rig/data/board/running/$rigItem.md" ] || rigRefuse "a board item could not be made: $( cat "$rigTmp/err" )"
done
rigIn=""
rigBoard="$rigTmp/rig/data/board"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
rigCall(){ ## client side, operation, args... -- the call as the client makes it: the board read of the rig, through the carrier
	local callSide="$1" ; shift
	rigAs "$callSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" && agentsRigCallArgs=( "$@" ) && AgentsToolsRigLinkCall rig.example board-read "$RIG_TMP/carrier.sh"' rig "$@"
}
rigBoardCount(){ find "$rigBoard" -type f | LC_ALL=C sort | xargs cksum | cksum ; }
rigBoardBefore="$( rigBoardCount )"

echo "-- 1. a listed read of the board --"
rigCall client-a --get-board-item task-20261006T0900Z-one.md
rigAssert "the call returns 0 and standard output is the item as the rig has it" "$rigRc $( cmp -s "$rigTmp/out" "$rigBoard/running/task-20261006T0900Z-one.md" && echo same || echo different )" "0 same"
rigCall client-a --get-my-board-items keeper-x
rigAssert "the listing of a member’s items names both items" "$rigRc $( grep -c -E 'task-20261006T09(00|10)Z-(one|two)' "$rigTmp/out" )" "0 2"
rigAssert "nothing is kept on the client: no cache, no team data" "$( find "$rigTmp/client-a/ws/.local/cache" "$rigTmp/client-a/data" -type f 2> /dev/null | awk 'END { print NR ; }' )" "0"

echo "-- 2. the listed options, and an item that is not there --"
rigCall client-a --get-board-item task-20261006T0900Z-one.md --start-line 1 --end-line 2
rigAssert "a range of lines: the first two lines of the item as the rig prints them" "$rigRc $( cat "$rigTmp/out" )" "0 $( sed -n 1,2p "$rigBoard/running/task-20261006T0900Z-one.md" )"
rigCall client-a --get-board-item task-20261006T0999Z-none.md
rigAssert "an item that is not there: the rig’s own return code, not 125, and the rig’s own words" "$( [ "$rigRc" != 0 ] && [ "$rigRc" != 125 ] && echo failed ) $( [ -s "$rigTmp/err" ] || [ -s "$rigTmp/out" ] && echo said )" "failed said"

echo "-- 3. refused --"
rigCall client-b --get-board-item task-20261006T0900Z-one.md
rigAssert "a client at tier-client: 125, the code and the minimum on standard error, nothing on standard output" "$rigRc $( cat "$rigTmp/err" ) $( wc -c < "$rigTmp/out" | tr -d ' ' )" "125 REFUSED tier tier-admin 0"
rigCall client-a --create-running task-20261006T0955Z-new.md
rigAssert "an operation that is not listed: not-listed" "$rigRc $( cat "$rigTmp/err" )" "125 REFUSED not-listed"
rigCall client-a --get-board-item task-20261006T0900Z-one.md --team-member keeper-x
rigAssert "an option that is not listed for the operation: not-listed" "$rigRc $( cat "$rigTmp/err" )" "125 REFUSED not-listed"
rigCall client-a --get-board-item ../../../etc/hosts
rigAssert "a name that is no item name: not-listed" "$rigRc $( cat "$rigTmp/err" )" "125 REFUSED not-listed"
rigAs rig team-rig bash "$rigTool" --revoke-rig-client "$rigClientC"
[ "$rigRc" = 0 ] || rigRefuse "client c could not be revoked: $( cat "$rigTmp/err" )"
rigCall client-c --get-board-item task-20261006T0900Z-one.md
rigAssert "a revoked client: 125 and revoked" "$rigRc $( cat "$rigTmp/err" )" "125 REFUSED revoked"
rigAssert "the rig’s board is as it was after every refusal" "$( rigBoardCount )" "$rigBoardBefore"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
