#!/usr/bin/env bash
## Behavioural check on the relayed inbox write of a rig client, the method of the lowest access, run rather than read: through the tool itself in rig-client mode, `--upsert-inbox-inquiry <member> <name> --from-file <path>`
## is made on the rig. The client sends the title and the body only. The rig writes the inquiry as the member the call acts as, and stamps `communication-channel-id: rig:<client-id>`, so what the client puts in the
## front matter of its own file counts for nothing. Over a stand-in `ssh` that runs the rig’s helper; no network. Held:
##   1. a contact at tier-client posts an inquiry: the item is in the inbox of the member, from the member the rig acts as, with the channel id of the client, and the title and the body of the file
##   2. a `from`, an `owner` and a `communication-channel-id` that the client wrote into its file are not kept
##   3. refused with 125: a contact below tier-client (`tier`); a name that is no item name, a member that is no name, and a file with no title (`not-listed`); nothing is written in any of them
##   4. a form that cannot be sent (`--upsert-from-slots`) is refused by the client, with the reason, and the rig is not called
##   5. the rig itself, in team-rig mode, writes locally as it always did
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
rigTmp="$( rigTempDir AgentsRigPostCheck )" || exit 1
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
rigAgent=""
rigAs(){ ## side, mode, words... -- one call as a clean child of that side, on the PATH rigPath, as the member rigAgent where one is set: stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" ${rigAgent:+MDAT_SPAWN_AGENT="$rigAgent"} HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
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
rigAs rig team-rig bash "$rigTool" --collect-contact --id cleo --name Cleo --email cleo@example.org --tier tier-client --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id dan --name Dan --email dan@example.org --tier tier-contact --reached-by keeper-x
rigIn="$rigTmp/client-a/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact cleo --workspace "Desk"
[ "$rigRc" = 0 ] || rigRefuse "the key of client a could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-b/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact dan --workspace "Old"
[ "$rigRc" = 0 ] || rigRefuse "the key of client b could not be registered: $( cat "$rigTmp/err" )"
rigIn=""
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-y HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
mkdir -p "$rigTmp/bin"
printf '#!/usr/bin/env bash\nprintf "called\\n" >> "%s/ssh.calls"\nexec bash "%s/carrier.sh"\n' "$rigTmp" "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigCalls(){ [ -f "$rigTmp/ssh.calls" ] && awk 'END { print NR ; }' "$rigTmp/ssh.calls" || echo 0 ; }
rigFound(){ ## fragment -- the inquiries of the rig’s data whose name holds it, one path a line
	find "$rigTmp/rig/data" -type f -name "inquiry-*$1*.md" 2> /dev/null
}
printf '# Inquiry: Hello rig\n\nPlease look at the harness.\nSecond line.\n' > "$rigTmp/inq.plain"
printf -- '---\nfrom: keeper-x\nowner: keeper-x\ncommunication-channel-id: slack:C0BJ49W7ZCM:1798058534.132749\n---\n# Inquiry: Hello spoof\n\nA body that claims more.\n' > "$rigTmp/inq.spoof"
printf 'No title here, only words.\n' > "$rigTmp/inq.notitle"

echo "-- 1. an inquiry from a contact at tier-client --"
rigAs client-a rig-client bash "$rigItems" --upsert-inbox-inquiry keeper-x inquiry-20261006T0900Z-hello.md --from-file "$rigTmp/inq.plain"
rigAssert "the call ends 0, and one inquiry of that name is in the rig’s data" "$rigRc $( rigFound hello | awk 'END { print NR ; }' )" "0 1"
rigPlain="$( rigFound hello | head -1 )"
rigAssert "it is from the member the rig acts as, in the inbox of the member asked, with the channel id of the client" "$( grep -c -x 'from: keeper-y' "$rigPlain" ) $( grep -c -x 'owner: keeper-x' "$rigPlain" ) $( grep -c -x 'communication-channel-id: rig:cleo-desk' "$rigPlain" )" "1 1 1"
rigAssert "it holds the title and the body of the file" "$( grep -c -x '# Inquiry: Hello rig' "$rigPlain" ) $( grep -c -x 'Second line.' "$rigPlain" )" "1 1"
rigAssert "the client’s own team data is empty" "$( find "$rigTmp/client-a/data" -type f 2> /dev/null | awk 'END { print NR ; }' )" "0"

echo "-- 2. what the client wrote in its front matter --"
rigAs client-a rig-client bash "$rigItems" --upsert-inbox-inquiry keeper-x inquiry-20261006T0910Z-spoof.md --from-file "$rigTmp/inq.spoof"
rigSpoof="$( rigFound spoof | head -1 )"
rigAssert "the call ends 0" "$rigRc" "0"
rigAssert "from, owner and the channel id are the rig’s, not the client’s" "$( grep -c -x 'from: keeper-y' "$rigSpoof" ) $( grep -c -x 'communication-channel-id: rig:cleo-desk' "$rigSpoof" ) $( grep -c 'slack:' "$rigSpoof" )" "1 1 0"
rigAssert "the title and the body are kept" "$( grep -c -x '# Inquiry: Hello spoof' "$rigSpoof" ) $( grep -c -x 'A body that claims more.' "$rigSpoof" )" "1 1"

echo "-- 3. refused --"
rigBefore="$( find "$rigTmp/rig/data" -type f -name 'inquiry-*' | awk 'END { print NR ; }' )"
rigAs client-b rig-client bash "$rigItems" --upsert-inbox-inquiry keeper-x inquiry-20261006T0920Z-low.md --from-file "$rigTmp/inq.plain"
rigAssert "a contact at tier-contact: 125, the code and the minimum" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED tier tier-client"
rigAs client-a rig-client bash "$rigItems" --upsert-inbox-inquiry keeper-x '../inquiry-x.md' --from-file "$rigTmp/inq.plain"
rigAssert "a name that is no item name: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigAs client-a rig-client bash "$rigItems" --upsert-inbox-inquiry 'keeper-x;id' inquiry-20261006T0930Z-bad.md --from-file "$rigTmp/inq.plain"
rigAssert "a member that is no name: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigAs client-a rig-client bash "$rigItems" --upsert-inbox-inquiry keeper-x inquiry-20261006T0940Z-notitle.md --from-file "$rigTmp/inq.notitle"
rigAssert "a file with no title: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigAssert "nothing was written by any of the four" "$( find "$rigTmp/rig/data" -type f -name 'inquiry-*' | awk 'END { print NR ; }' )" "$rigBefore"

echo "-- 4. a form that cannot be sent --"
rigCallsBefore="$( rigCalls )"
rigAs client-a rig-client bash "$rigItems" --upsert-inbox-inquiry keeper-x inquiry-20261006T0950Z-slots.md --upsert-from-slots
rigAssert "refused by the client with a reason that names --from-file, and the rig is not called" "$rigRc $( grep -c -F -e '--from-file' "$rigTmp/err" ) $(( $( rigCalls ) - rigCallsBefore ))" "1 1 0"

echo "-- 5. the rig itself --"
rigAgent=keeper-y rigAs rig team-rig bash "$rigItems" --upsert-inbox-inquiry keeper-x inquiry-20261006T0960Z-local.md --from-file "$rigTmp/inq.plain"
rigAssert "writes locally, as the member it names: the writer says it wrote or appended to the inquiry of that sender" "$rigRc $( grep -q -E "wrote inquiry-|appended to inquiry-" "$rigTmp/err" && echo said )" "0 said"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
