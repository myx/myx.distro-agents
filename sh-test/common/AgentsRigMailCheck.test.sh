#!/usr/bin/env bash
## Behavioural check on the reply of the team to a contact, run rather than read: a member answers an item whose channel id is `rig:<client-id>` with the one answer send of the team (`AgentsToolsCommsAnswerSend`,
## the driver of the service the id names), the answer lands in the mailbox of that client on the rig, and the client reads it through the link with `--rig-client-mail`. A contact asks and the team answers where the
## contact is, as it answers a mail or a chat. Over a stand-in `ssh` that runs the rig’s helper; no network. Held:
##   1. an answer sent to `rig:<client-id>` is one message in the mailbox of that client: from the member, with its time, the channel id and the text; the send says what it did
##   2. an answer to a client that is not recorded, to one that is revoked, to a channel id with no client, and an empty answer are refused with nothing written
##   3. the client lists its messages (id, member, time, first line), reads one whole, and acknowledges it: an acknowledged message is not listed again, and is kept
##   4. a client sees its own mailbox and no other: the mail of another client is not listed, and its id is not found; an id that is no message id is refused
##   5. a revoked client is refused at its next call
##   6. a workspace that is no rig client has no mailbox to read: the operation says so
## Offline; only the rig’s own trees are written.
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
rigTmp="$( rigTempDir AgentsRigMailCheck )" || exit 1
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
rigAs(){ ## side, mode, words... -- one call as a clean child of that side, on the PATH rigPath: its standard input the file rigIn, else none; stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigSide rig
rigSide client-a "ssh://rig-client@rig.example" ; rigSide client-b "ssh://rig-client@rig.example" ; rigSide client-c "ssh://rig-client@rig.example" ; rigSide plain
for rigClient in a b c ; do
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
done
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-client --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id dan --name Dan --email dan@example.org --tier tier-client --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id eve --name Eve --email eve@example.org --tier tier-client --reached-by keeper-x
rigIn="$rigTmp/client-a/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact ada --workspace "Laptop"
[ "$rigRc" = 0 ] || rigRefuse "the key of client a could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-b/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact dan --workspace "Desk"
[ "$rigRc" = 0 ] || rigRefuse "the key of client b could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-c/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact eve --workspace "Old"
[ "$rigRc" = 0 ] || rigRefuse "the key of client c could not be registered: $( cat "$rigTmp/err" )"
rigIn=""
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
mkdir -p "$rigTmp/bin"
printf '#!/usr/bin/env bash\nexec bash "%s/carrier.sh"\n' "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigAnswer(){ ## channel id, text -- an answer of keeper-x, sent by the one answer send of the team, in the rig
	printf '%s' "$2" > "$rigTmp/answer.txt"
	rigIn="$rigTmp/answer.txt" rigAs rig team-rig bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsAnswerSend.decl.include" && MDSC_CMD=SendMessage AgentsToolsCommsAnswerSend "$1" keeper-x' rig "$1"
	rigIn=""
}
rigMailDir="$rigTmp/rig/ws/.local/agents/rig-mail"
rigFiles(){ find "$rigMailDir" -type f -name '*.md' 2> /dev/null | awk 'END { print NR ; }' ; }

echo "-- 1. an answer to a client --"
rigAnswer "rig:ada-laptop" $'Hello Ada\nSecond line of the answer.\n'
rigAssert "the send ends 0 and says what it did" "$rigRc $( grep -c -E 'RIG-MAIL: ada-laptop' "$rigTmp/out" )" "0 1"
rigAda1="$( find "$rigMailDir/ada-laptop" -type f -name '*.md' | head -1 )"
rigAssert "one message in the mailbox of that client" "$( find "$rigMailDir/ada-laptop" -type f -name '*.md' | awk 'END { print NR ; }' )" "1"
rigAssert "it is from the member, with the channel id, and holds the text" "$( grep -c -x 'from: keeper-x' "$rigAda1" ) $( grep -c -x 'channel: rig:ada-laptop' "$rigAda1" ) $( grep -c -x 'Second line of the answer.' "$rigAda1" ) $( grep -c -E '^at: ' "$rigAda1" )" "1 1 1 1"
rigAnswer "rig:ada-laptop:20261007T1000Z-s1" $'Second answer\nbody\n'
rigAssert "a channel id with a session part is the same client" "$rigRc $( find "$rigMailDir/ada-laptop" -type f -name '*.md' | awk 'END { print NR ; }' )" "0 2"

echo "-- 2. refused, nothing written --"
rigBefore="$( rigFiles )"
rigAnswer "rig:nobody-here" $'To nobody\n'
rigAssert "a client that is not recorded: refused" "$rigRc" "1"
rigAnswer "rig:" $'No client\n'
rigAssert "a channel id with no client: refused" "$rigRc" "1"
rigAnswer "rig:ada-laptop" ""
rigAssert "an empty answer: refused" "$rigRc" "1"
rigAs rig team-rig bash "$rigTool" --revoke-rig-client eve-old
[ "$rigRc" = 0 ] || rigRefuse "client c could not be revoked: $( cat "$rigTmp/err" )"
rigAnswer "rig:eve-old" $'To a revoked client\n'
rigAssert "a client that is revoked: refused" "$rigRc" "1"
rigAssert "nothing was written by the four" "$( rigFiles )" "$rigBefore"

echo "-- 3. the client reads its mail --"
sleep 1
rigAnswer "rig:dan-desk" $'For Dan only\nprivate\n'
rigAs client-a rig-client bash "$rigTools" --rig-client-mail
rigAssert "the list: a row for each of the two messages of ada, the member in each, none of dan’s" "$rigRc $( awk -F'\t' 'NF >= 4 && $2 == "keeper-x" { keeperCount++ ; } END { print keeperCount + 0 ; }' "$rigTmp/out" ) $( grep -c 'For_Dan_only\|For Dan' "$rigTmp/out" )" "0 2 0"
rigAssert "the row has the first line of the text" "$( grep -c -E 'Hello' "$rigTmp/out" ) $( grep -c -E 'Second_answer' "$rigTmp/out" )" "1 1"
rigMsgId="$( awk -F'\t' '/Hello/ { print $1 ; exit ; }' "$rigTmp/out" )"
rigAs client-a rig-client bash "$rigTools" --rig-client-mail "$rigMsgId"
rigAssert "one message is read whole: its text, and rc 0" "$rigRc $( grep -c -x 'Second line of the answer.' "$rigTmp/out" )" "0 1"
rigAs client-a rig-client bash "$rigTools" --rig-client-mail --ack "$rigMsgId"
rigAssert "it is acknowledged, rc 0" "$rigRc" "0"
rigAs client-a rig-client bash "$rigTools" --rig-client-mail
rigAssert "an acknowledged message is not listed again, and the other one is" "$( grep -c 'Hello' "$rigTmp/out" ) $( grep -c 'Second_answer' "$rigTmp/out" )" "0 1"
rigAssert "the acknowledged message is kept on the rig" "$( find "$rigMailDir/ada-laptop" -type f -name '*.md' | awk 'END { print NR ; }' )" "2"

echo "-- 4. its own mailbox only --"
rigAs client-b rig-client bash "$rigTools" --rig-client-mail
rigAssert "dan lists his one message and none of ada’s" "$rigRc $( grep -c 'For_Dan' "$rigTmp/out" ) $( grep -c -E 'Hello|Second_answer' "$rigTmp/out" )" "0 1 0"
rigAs client-b rig-client bash "$rigTools" --rig-client-mail "$rigMsgId"
rigAssert "the id of ada’s message is not found in dan’s mailbox" "$( [ "$rigRc" != 0 ] && echo notfound ) $( grep -c 'Second line of the answer.' "$rigTmp/out" )" "notfound 0"
rigAs client-b rig-client bash "$rigTools" --rig-client-mail '../ada-laptop/x'
rigAssert "an id that is no message id: refused" "$( [ "$rigRc" != 0 ] && echo refused ) $( [ -s "$rigTmp/out" ] && echo said )" "refused "

echo "-- 5. a revoked client --"
rigAs client-c rig-client bash "$rigTools" --rig-client-mail
rigAssert "refused at its next call: 125 and revoked" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED revoked"

echo "-- 6. a workspace that is no rig client --"
rigAs plain just-agents bash "$rigTools" --rig-client-mail
rigAssert "the operation says it is for a rig client, and ends 1" "$rigRc $( grep -c -i 'rig-client' "$rigTmp/err" )" "1 1"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
