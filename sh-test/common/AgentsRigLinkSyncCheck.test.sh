#!/usr/bin/env bash
## Behavioural check on the link of a rig client over a stand-in carrier, run rather than read: a client workspace, in rig-client mode with its key, and a rig, in team-rig mode with a board and the client
## registered. The carrier is a script that runs the rig’s helper, `--intern-rig-gateway --stdio`, in the rig; two pipes join it to the client. No network. Held:
##   1. a client at tier-admin proves itself and syncs the board: its cache holds each item as the rig has it, `SYNCED board <changed> <gone>` says what moved, and its own team data root is empty
##   2. a second sync moves nothing; an item changed on the rig is sent again, and an item that left the board leaves the cache
##   3. refused, and the cache as it was: a client below tier-admin (`tier`), a client the rig holds no key for (`refused`)
##   4. a revoked client is told `revoked` after its proof, and its cache is removed
##   5. what a rig sends is not trusted: an item frame whose key is a way out of the cache writes nothing outside it
##   6. nothing the client sent holds its private key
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
rigTmp="$( rigTempDir AgentsRigLinkSyncCheck )" || exit 1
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
## the rig: contacts, the keys of clients a and b registered, and a board of three items made by the board’s own writer
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-admin --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id cleo --name Cleo --email cleo@example.org --tier tier-client --reached-by keeper-x
rigIn="$rigTmp/client-a/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact ada --workspace "Laptop 2"
[ "$rigRc" = 0 ] || rigRefuse "the key of client a could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-b/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact cleo --workspace "Desk"
[ "$rigRc" = 0 ] || rigRefuse "the key of client b could not be registered: $( cat "$rigTmp/err" )"
rigIn=""
for rigItem in task-20261006T0900Z-one task-20261006T0910Z-two note-20261006T0920Z-three ; do
	printf 'body of %s\n' "$rigItem" > "$rigTmp/body"
	rigIn="$rigTmp/body" rigAs rig team-rig bash "$rigItems" --create-running --team-member keeper-x "$rigItem.md" --upsert-from-stdin
	[ "$rigRc" = 0 ] && [ -f "$rigTmp/rig/data/board/running/$rigItem.md" ] || rigRefuse "a board item could not be made: $( cat "$rigTmp/err" )"
done
rigBoard="$rigTmp/rig/data/board"
## the stand-in carrier: it runs the rig’s helper in the rig, as ssh would on its host
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
rigLink(){ ## client side, words after the rig name... -- the link’s answer in out, its rc in rigRc
	local linkSide="$1" ; shift
	rigAs "$linkSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" && AgentsToolsRigLinkSync rig.example "$@"' rig "$@"
}
rigCacheSame(){ ## client side -- whether each item of the rig’s board is in the cache as the rig has it, and nothing else is
	local sameBad="" sameFile sameKey sameCount=0 sameCache="$rigTmp/$1/ws/.local/cache/rig-client/board"
	for sameFile in "$rigBoard"/*/*.md ; do
		[ -f "$sameFile" ] || continue
		sameKey="${sameFile#"$rigBoard"/}"
		cmp -s "$sameFile" "$sameCache/$sameKey" || sameBad="$sameBad $sameKey"
		sameCount=$(( sameCount + 1 ))
	done
	printf '%s items, %s in the cache,%s' "$sameCount" "$( find "$sameCache" -name '*.md' -type f 2> /dev/null | awk 'END { print NR ; }' )" "${sameBad:- all as they are}"
}

echo "-- 1. a first sync --"
rigLink client-a board "$rigTmp/carrier.sh"
rigAssert "the link says what moved" "$rigRc $( cat "$rigTmp/out" )" "0 SYNCED board 3 0"
rigAssert "the cache holds each item of the board as the rig has it, and nothing else" "$( rigCacheSame client-a )" "3 items, 3 in the cache, all as they are"
rigAssert "the client’s own team data root is empty, and it holds no board" "$( find "$rigTmp/client-a/data" -type f 2> /dev/null | awk 'END { print NR ; }' )" "0"

echo "-- 2. the next syncs --"
rigLink client-a board "$rigTmp/carrier.sh"
rigAssert "nothing changed: nothing moves" "$rigRc $( cat "$rigTmp/out" )" "0 SYNCED board 0 0"
printf 'a line more\n' > "$rigTmp/body"
rigIn="$rigTmp/body" rigAs rig team-rig bash "$rigItems" --create-running --team-member keeper-x task-20261006T0930Z-four.md --upsert-from-stdin
rigAs rig team-rig bash "$rigItems" --move-to-pending --team-member keeper-x task-20261006T0900Z-one.md --from-state:running
rigLink client-a board "$rigTmp/carrier.sh"
rigAssert "a new item and a moved one are sent, and the old place of the moved one goes" "$rigRc $( cat "$rigTmp/out" )" "0 SYNCED board 2 1"
rigAssert "the cache equals the board again" "$( rigCacheSame client-a )" "4 items, 4 in the cache, all as they are"

echo "-- 3. refused --"
rigCacheBefore="$( find "$rigTmp/client-b/ws/.local/cache" -type f 2> /dev/null | awk 'END { print NR ; }' )"
rigLink client-b board "$rigTmp/carrier.sh"
rigAssert "a client at tier-client: refused by tier, naming the project and the minimum" "$rigRc $( cat "$rigTmp/out" )" "1 REFUSED tier tier-admin"
rigAssert "the cache as it was" "$( find "$rigTmp/client-b/ws/.local/cache" -type f 2> /dev/null | awk 'END { print NR ; }' )" "$rigCacheBefore"
rigLink client-c board "$rigTmp/carrier.sh"
rigAssert "a client whose key the rig does not hold: refused, and no more said" "$rigRc $( cat "$rigTmp/out" )" "1 REFUSED refused"
rigAssert "no cache is made for it" "$( [ -e "$rigTmp/client-c/ws/.local/cache/rig-client" ] && echo made || echo none )" "none"

echo "-- 4. revoked --"
rigAs rig team-rig bash "$rigTool" --revoke-rig-client ada-laptop-2
rigLink client-a board "$rigTmp/carrier.sh"
rigAssert "a revoked client is told so after its proof" "$rigRc $( cat "$rigTmp/out" )" "1 REFUSED revoked"
rigAssert "and its cache is removed" "$( [ -e "$rigTmp/client-a/ws/.local/cache/rig-client/board" ] && echo kept || echo removed )" "removed"

echo "-- 5. a rig that is not trusted --"
cat > "$rigTmp/fake-rig.sh" <<'RIG_FAKE'
#!/usr/bin/env bash
IFS= read -r hello
printf '%s\n' '{"frameOp":"challenge","sessionId":"s1","proofNonce":"00","expiresAt":9999999999}'
IFS= read -r prove
printf '%s\n' '{"frameOp":"ready","clientId":"x","contactId":"x","actingIdentity":"contact:x"}'
IFS= read -r sync
printf '%s\n' '{"frameOp":"item","itemKey":"../../evil.md","itemStamp":"1-1","itemContent":"evil\n"}'
printf '%s\n' '{"frameOp":"item","itemKey":"running/task-ok.md","itemStamp":"2-2","itemContent":"fine\n"}'
printf '%s\n' '{"frameOp":"synced","syncSubject":"board"}'
IFS= read -r bye
RIG_FAKE
chmod +x "$rigTmp/fake-rig.sh"
rigLink client-c board "$rigTmp/fake-rig.sh"
rigAssert "a key that is a way out of the cache writes nothing outside it, says that a frame was refused, and does not repeat the key" "$( [ -e "$rigTmp/client-c/ws/.local/evil.md" ] || [ -e "$rigTmp/client-c/ws/evil.md" ] && echo written || echo none ) $( grep -c -F -- 'evil' "$rigTmp/err" || : ) $( grep -c -F -- '1 item frame refused' "$rigTmp/err" || : )" "none 0 1"
rigAssert "the honest item of the same answer is kept, the bad one is counted refused" "$( [ -f "$rigTmp/client-c/ws/.local/cache/rig-client/board/running/task-ok.md" ] && echo kept || echo missing ) $( cat "$rigTmp/out" )" "kept SYNCED board 1 0"

echo "-- 6. nothing sent holds the private key --"
rigSecond="$( LC_ALL=C sed -n 2p "$rigTmp/client-b/ws/.local/agents/rig-client/key" )"
cat > "$rigTmp/tee-carrier.sh" <<RIG_TEE
#!/usr/bin/env bash
exec bash "$rigTmp/carrier.sh" < <( tee "$rigTmp/sent.log" )
RIG_TEE
chmod +x "$rigTmp/tee-carrier.sh"
rigLink client-b board "$rigTmp/tee-carrier.sh"
rigAssert "the control: the log of what was sent exists and holds the proof frame" "$( grep -c -F '"frameOp":"prove"' "$rigTmp/sent.log" 2> /dev/null || : )" "1"
rigAssert "it holds no line of the private key" "$( grep -c -F -e 'PRIVATE KEY' -e "$rigSecond" "$rigTmp/sent.log" 2> /dev/null || : )" "0"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
