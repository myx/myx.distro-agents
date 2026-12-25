#!/usr/bin/env bash
## Behavioural check on a contact acting as a named member of the rig, run rather than read. By default a contact asks, tasks and gets replies, and the rig answers every call as a member of its own
## (the setting MDAT_RIG_CALL_MEMBER). A contact acts as a named member only by permission: the human-owner’s own tier (`tier-owner`), or a grant, tool `rig`, target `act-as/<workspace>/<member>/**`, that names
## the member. Any other contact that names a member is refused. Over a stand-in carrier, the rig’s helper run in the rig; no network. Held:
##   1. the owner acts as a member of the rig: the rig’s bytes, rc 0; as a name that is no member: the rig’s own refusal, not 125, so the name reached the operation
##   2. a contact below the owner with no grant is refused (`tier <member> tier-owner`, 125); with a grant for one member it acts as that member and as no other
##   3. a name that is no member name (a path) is refused (`not-listed`)
##   4. a call that names no member runs as the setting’s member, for any contact that may read
##   5. through the tool itself in rig-client mode, the member a spawned agent acts as is forwarded, and the name the console answers as (`user-<account>`) is not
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
rigTmp="$( rigTempDir AgentsRigActAsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigHoldersEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
rigSide(){ ## side, [url] -- a workspace of that name: its tree, the owner’s console account, the URL where one is given, and two members the rig can name
	mkdir -p "$rigTmp/$1/ws/.local/.agents" "$rigTmp/$1/ws/.local/agents" "$rigTmp/$1/ws/.local/temp" "$rigTmp/$1/home" "$rigTmp/$1/data"
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n%s' "$rigAcct" "${2:+MDAT_RIG_URL=$2
}" > "$rigTmp/$1/ws/.local/.agents/magic-team.agent.env"
	for rigMember in keeper-x keeper-y ; do
		mkdir -p "$rigTmp/$1/ws/.local/agents/members/$rigMember"
		printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigTmp/$1/ws/.local/agents/members/$rigMember/SKILL.md"
		printf 'rig\n' > "$rigTmp/$1/ws/.local/agents/members/$rigMember/$rigMember.basic.md"
	done
}
rigPath="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" rigIn=""
rigAs(){ ## side, mode, words... -- one call as a clean child of that side, on the PATH rigPath, and as the member rigAgent where one is set: stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" ${rigAgent:+MDAT_SPAWN_AGENT="$rigAgent"} HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigAgent=""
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
rigAs rig team-rig bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include" && AgentsToolsContactsAccessAllowAdd dan "contact:rig:act-as/ws/keeper-y/**:human-owner:20261223T000000Z" "act-as/ws/keeper-y/**"'
[ "$rigRc" = 0 ] || rigRefuse "the grant of dan could not be written: $( cat "$rigTmp/err" )"
printf 'body\nsecond line\n' > "$rigTmp/body"
rigIn="$rigTmp/body" rigAs rig team-rig bash "$rigItems" --create-running --team-member keeper-x task-20261006T0900Z-one.md --upsert-from-stdin
[ "$rigRc" = 0 ] || rigRefuse "a board item could not be made: $( cat "$rigTmp/err" )"
rigIn=""
rigBoard="$rigTmp/rig/data/board"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
mkdir -p "$rigTmp/bin"
printf '#!/usr/bin/env bash\nexec bash "%s/carrier.sh"\n' "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigCallAs(){ ## client side, member, operation, args... -- a board call as that member (none where the member is empty), through the carrier
	local callSide="$1" callMember="$2" ; shift 2
	rigAs "$callSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" && agentsRigCallMember="$1" && shift && agentsRigCallArgs=( "$@" ) && AgentsToolsRigLinkCall rig.example board-read "$RIG_TMP/carrier.sh"' rig "$callMember" "$@"
}
rigSame(){ cmp -s "$rigTmp/out" "$rigBoard/running/task-20261006T0900Z-one.md" && echo same || echo different ; }

echo "-- 1. the owner acts as a member --"
rigCallAs client-boss keeper-y --get-board-item task-20261006T0900Z-one.md
rigAssert "as a member of the rig: the rig’s bytes, rc 0" "$rigRc $( rigSame )" "0 same"
rigCallAs client-boss ghost --get-board-item task-20261006T0900Z-one.md
rigAssert "as a name that is no member: the rig’s own refusal, not 125" "$( [ "$rigRc" != 0 ] && [ "$rigRc" != 125 ] && echo refused-by-the-operation ) $( rigSame )" "refused-by-the-operation different"

echo "-- 2. below the owner --"
rigCallAs client-ada keeper-y --get-board-item task-20261006T0900Z-one.md
rigAssert "no grant: refused, naming the member and the minimum" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED tier keeper-y tier-owner"
rigCallAs client-dan keeper-y --get-board-item task-20261006T0900Z-one.md
rigAssert "a grant for keeper-y: it acts as keeper-y" "$rigRc $( rigSame )" "0 same"
rigCallAs client-dan keeper-x --get-board-item task-20261006T0900Z-one.md
rigAssert "the same grant does not cover keeper-x" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED tier keeper-x tier-owner"

echo "-- 3. a name that is no member name --"
rigCallAs client-boss '../x' --get-board-item task-20261006T0900Z-one.md
rigAssert "refused: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"

echo "-- 4. no member named --"
rigCallAs client-ada "" --get-board-item task-20261006T0900Z-one.md
rigAssert "runs as the setting’s member for a contact that may read" "$rigRc $( rigSame )" "0 same"

echo "-- 5. through the tool in rig-client mode --"
rigAgent=keeper-y
rigAs client-boss rig-client bash "$rigItems" --get-board-item task-20261006T0900Z-one.md
rigAssert "a spawned agent’s member is forwarded: the owner acts as it, and the rig answers" "$rigRc $( rigSame )" "0 same"
rigAs client-ada rig-client bash "$rigItems" --get-board-item task-20261006T0900Z-one.md
rigAssert "forwarded for a contact below the owner with no grant: refused" "$rigRc $( grep -c -F 'REFUSED tier keeper-y tier-owner' "$rigTmp/err" )" "125 1"
rigAgent=""
rigAs client-ada rig-client bash "$rigItems" --get-board-item task-20261006T0900Z-one.md
rigAssert "the console’s own name is not forwarded: the call runs as the setting’s member" "$rigRc $( rigSame )" "0 same"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
