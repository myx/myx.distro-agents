#!/usr/bin/env bash
## Behavioural check on the further reads a rig client may call, run rather than read: the inbox (`--list-inbox-items`, `--get-inbox-item`) and the vault (`--vault-item-list`, `--get-vault-item`) of the rig, each
## with the options its row of rig-board-calls.list lists. Over a stand-in carrier, the rig’s helper run in the rig; no network. Held:
##   1. a contact at tier-admin lists and reads the inbox of a member and the vault of the rig through the link, and gets the rig’s own bytes; a flag, a word and a type the row lists are taken
##   2. refused with 125: a contact below tier-admin (`tier`), an option the row does not list, a search word that is no plain word, a type that is no type word
##   3. through the tool itself in rig-client mode a listed read goes to the rig, and one that is not listed does not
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
rigTmp="$( rigTempDir AgentsRigStoreCallCheck )" || exit 1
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
rigSide client-a "ssh://rig-client@rig.example" ; rigSide client-b "ssh://rig-client@rig.example"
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
## the rig’s inbox note and vault item, made by the rig’s own writers
printf 'A note for the member about the harness.\n' > "$rigTmp/note.body"
rigAs rig team-rig bash "$rigItems" --upsert-inbox-note --team-member keeper-x note-20261006T0900Z-harness.md --from-file "$rigTmp/note.body"
[ "$rigRc" = 0 ] || rigRefuse "an inbox note could not be made: $( cat "$rigTmp/err" )"
printf -- '---\nstatus: accepted\n---\nA decision about the harness.\n' > "$rigTmp/vault.body"
rigIn="$rigTmp/vault.body" rigAs rig team-rig bash "$rigItems" --upsert-vault-decision-record --team-member keeper-x adr-20261006T0900Z-harness.md --upsert-from-stdin
[ "$rigRc" = 0 ] || rigRefuse "a vault item could not be made: $( cat "$rigTmp/err" )"
rigIn=""
rigNote="$( find "$rigTmp/rig/data" -name 'note-20261006T0900Z-harness.md' -type f | head -1 )"
rigVault="$( find "$rigTmp/rig/data" -name 'adr-20261006T0900Z-harness.md' -path '*vault*' -type f | head -1 )"
[ -n "$rigNote" ] && [ -n "$rigVault" ] || rigRefuse "the note or the vault item is not where the writers put it: note=$rigNote vault=$rigVault"
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
mkdir -p "$rigTmp/bin"
printf '#!/usr/bin/env bash\nprintf "called\\n" >> "%s/ssh.calls"\nexec bash "%s/carrier.sh"\n' "$rigTmp" "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigCall(){ ## client side, word, operation, args... -- a call as the client makes it: the word the row of the operation names
	local callSide="$1" callWord="$2" ; shift 2
	rigAs "$callSide" rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" && agentsRigCallArgs=( "$@" ) && AgentsToolsRigLinkCall rig.example '"$callWord"' "$RIG_TMP/carrier.sh"' rig "$@"
}
rigSame(){ ## file -- whether standard output is that file
	cmp -s "$rigTmp/out" "$1" && echo same || echo different
}

echo "-- 1. the inbox and the vault, at tier-admin --"
rigCall client-a inbox-read --list-inbox-items --type note
rigAssert "the inbox of the member lists the note" "$rigRc $( grep -c 'note-20261006T0900Z-harness' "$rigTmp/out" )" "0 1"
rigCall client-a inbox-read --get-inbox-item note-20261006T0900Z-harness.md
rigAssert "the note is read as the rig has it" "$rigRc $( rigSame "$rigNote" )" "0 same"
rigCall client-a inbox-read --list-inbox-items --type note --include-processed --grep harness
rigAssert "a flag, a word and a type the row lists are taken" "$rigRc $( grep -c 'note-20261006T0900Z-harness' "$rigTmp/out" )" "0 1"
rigCall client-a vault-read --vault-item-list adr
rigAssert "the vault lists the record of the type" "$rigRc $( grep -c 'adr-20261006T0900Z-harness' "$rigTmp/out" )" "0 1"
rigCall client-a vault-read --get-vault-item adr-20261006T0900Z-harness.md
rigAssert "the vault item is read as the rig has it" "$rigRc $( rigSame "$rigVault" )" "0 same"

echo "-- 2. refused --"
rigCall client-b inbox-read --list-inbox-items --type note
rigAssert "a contact at tier-client: tier, and the minimum" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED tier tier-admin"
rigCall client-b vault-read --get-vault-item adr-20261006T0900Z-harness.md
rigAssert "a contact at tier-client reads no vault item" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED tier tier-admin"
rigCall client-a inbox-read --list-inbox-items --type note --from-file /etc/hosts
rigAssert "an option the row does not list: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigCall client-a inbox-read --list-inbox-items --type note --grep 'x$(id)'
rigAssert "a search word that is no plain word: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigCall client-a inbox-read --list-inbox-items --type 'note;x'
rigAssert "a type that is no type word: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigCall client-a vault-read --list-inbox-items --type note
rigAssert "an operation under the wrong call word: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"

echo "-- 2b. the audit store --"
rigCall client-b audit-read --get-audit-item nothing-here.md
rigAssert "a contact at tier-client reads no audit item: tier, and the minimum" "$rigRc $( grep -m 1 "^REFUSED" "$rigTmp/err" )" "125 REFUSED tier tier-admin"
rigCall client-a audit-read --get-audit-item nothing-here.md
rigAssert "a contact at tier-admin: the call is made, and the rig’s own operation says there is no such item (not 125)" "$( [ "$rigRc" != 0 ] && [ "$rigRc" != 125 ] && echo refused-by-the-operation )" "refused-by-the-operation"

echo "-- 3. through the tool --"
rigCalls(){ [ -f "$rigTmp/ssh.calls" ] && awk 'END { print NR ; }' "$rigTmp/ssh.calls" || echo 0 ; }
rigCallsBefore="$( rigCalls )"
rigAs client-a rig-client bash "$rigItems" --get-vault-item adr-20261006T0900Z-harness.md
rigAssert "a listed read goes to the rig: its bytes, one call of the stand-in" "$rigRc $( rigSame "$rigVault" ) $(( $( rigCalls ) - rigCallsBefore ))" "0 same 1"
rigAs client-a rig-client bash "$rigItems" --upsert-inbox-note --team-member keeper-x note-none.md --from-file "$rigTmp/note.body"
rigAssert "a read that is not listed does not go to the rig" "$(( $( rigCalls ) - rigCallsBefore ))" "1"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
