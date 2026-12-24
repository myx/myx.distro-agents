#!/usr/bin/env bash
## Behavioural check on the relayed board item of a rig client, the method of the middle access, run rather than read: through the tool itself in rig-client mode, `--grooming-create-backlog <name> --owner-header-value <value>
## --upsert-from-stdin` is made on the rig. The client sends the title and the body only. The rig writes the task itself, as magic-coordinator (the writer of the board), into the BACKLOG, never into running: its owner is
## the contact the key proved, and its channel id is `rig:<client-id>`. What the client wrote in its own front matter, and the owner it named, count for nothing. Over a stand-in `ssh` that runs the rig’s helper; no network. Held:
##   1. a contact at tier-admin posts a task: it is in the backlog, owned by the contact, from magic-coordinator, with the channel id of the client, the title and the body; none in another state
##   2. a front matter the client wrote (a `from`, an `owner`, a `mark`, an `access-control`) and the owner it named are not kept
##   3. refused with 125: a contact below tier-admin (`tier`), a name that is no task name, a name with a path, a text with no title (`not-listed`); nothing is written in any of them
##   4. a form that cannot be sent (`--upsert-body:<text>`) is refused by the client with its reason, and the rig is not called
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
rigTmp="$( rigTempDir AgentsRigTaskPostCheck )" || exit 1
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
	for rigMember in keeper-x magic-coordinator ; do
		mkdir -p "$rigTmp/$1/ws/.local/agents/members/$rigMember"
		printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigTmp/$1/ws/.local/agents/members/$rigMember/SKILL.md"
		printf 'rig\n' > "$rigTmp/$1/ws/.local/agents/members/$rigMember/$rigMember.basic.md"
	done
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
rigSide client-a "ssh://rig-client@rig.example" ; rigSide client-b "ssh://rig-client@rig.example"
for rigClient in a b ; do
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
done
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-admin --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id dan --name Dan --email dan@example.org --tier tier-client --reached-by keeper-x
rigIn="$rigTmp/client-a/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact ada --workspace "Laptop"
[ "$rigRc" = 0 ] || rigRefuse "the key of client a could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-b/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact dan --workspace "Old"
[ "$rigRc" = 0 ] || rigRefuse "the key of client b could not be registered: $( cat "$rigTmp/err" )"
rigIn=""
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
mkdir -p "$rigTmp/bin"
printf '#!/usr/bin/env bash\nprintf "called\\n" >> "%s/ssh.calls"\nexec bash "%s/carrier.sh"\n' "$rigTmp" "$rigTmp" > "$rigTmp/bin/ssh"
chmod +x "$rigTmp/bin/ssh"
rigCalls(){ [ -f "$rigTmp/ssh.calls" ] && awk 'END { print NR ; }' "$rigTmp/ssh.calls" || echo 0 ; }
rigBoardFiles(){ find "$rigTmp/rig/data/board" -type f -name 'task-*' 2> /dev/null | awk 'END { print NR ; }' ; }
printf '# Task: Do the thing\n\nBody text.\nSecond line.\n' > "$rigTmp/task.plain"
printf -- '---\nfrom: keeper-x\nowner: someone\nmark: emergency\naccess-control: participants:allow-read:/etc/**:keeper-x:20261007T1000Z\n---\n# Task: Hello spoof\n\nA body that claims more.\n' > "$rigTmp/task.spoof"
printf 'No title here, only words.\n' > "$rigTmp/task.notitle"

echo "-- 1. a task from a contact at tier-admin --"
rigIn="$rigTmp/task.plain" rigAs client-a rig-client bash "$rigItems" --grooming-create-backlog task-20261007T1000Z-thing.md --owner-header-value ada --upsert-from-stdin
rigPlain="$rigTmp/rig/data/board/backlog/task-20261007T1000Z-thing.md"
rigAssert "the call ends 0 and the task is in the backlog, and in no other state" "$rigRc $( [ -f "$rigPlain" ] && echo backlog ) $( find "$rigTmp/rig/data/board" -type f -name 'task-20261007T1000Z-thing.md' | awk 'END { print NR ; }' )" "0 backlog 1"
rigAssert "it is owned by the contact, from magic-coordinator, with the channel id of the client" "$( grep -c -x 'owner: ada' "$rigPlain" ) $( grep -c -x 'from: magic-coordinator' "$rigPlain" ) $( grep -c -x 'communication-channel-id: rig:ada-laptop' "$rigPlain" )" "1 1 1"
rigAssert "it holds the title and the body" "$( grep -c -x '# Task: Do the thing' "$rigPlain" ) $( grep -c -x 'Second line.' "$rigPlain" )" "1 1"
rigAssert "the client’s own team data is empty" "$( find "$rigTmp/client-a/data" -type f 2> /dev/null | awk 'END { print NR ; }' )" "0"

echo "-- 2. what the client wrote --"
rigIn="$rigTmp/task.spoof" rigAs client-a rig-client bash "$rigItems" --grooming-create-backlog task-20261007T1010Z-spoof.md --owner-header-value someone --upsert-from-stdin
rigSpoof="$rigTmp/rig/data/board/backlog/task-20261007T1010Z-spoof.md"
rigAssert "the call ends 0, and the task is the contact’s: owner and channel id are the rig’s" "$rigRc $( grep -c -x 'owner: ada' "$rigSpoof" ) $( grep -c -x 'communication-channel-id: rig:ada-laptop' "$rigSpoof" )" "0 1 1"
rigAssert "no mark, no access-control, no owner someone, no from keeper-x" "$( grep -c -E '^(mark|access-control):' "$rigSpoof" ) $( grep -c 'someone' "$rigSpoof" ) $( grep -c -x 'from: keeper-x' "$rigSpoof" )" "0 0 0"
rigAssert "the title and the body are kept" "$( grep -c -x '# Task: Hello spoof' "$rigSpoof" ) $( grep -c -x 'A body that claims more.' "$rigSpoof" )" "1 1"

echo "-- 3. refused --"
rigBefore="$( rigBoardFiles )"
rigIn="$rigTmp/task.plain" rigAs client-b rig-client bash "$rigItems" --grooming-create-backlog task-20261007T1020Z-low.md --owner-header-value dan --upsert-from-stdin
rigAssert "a contact at tier-client: 125, the code and the minimum" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED tier tier-admin"
rigIn="$rigTmp/task.plain" rigAs client-a rig-client bash "$rigItems" --grooming-create-backlog '../task-x.md' --owner-header-value ada --upsert-from-stdin
rigAssert "a name with a path: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigIn="$rigTmp/task.plain" rigAs client-a rig-client bash "$rigItems" --grooming-create-backlog note-20261007T1030Z-x.md --owner-header-value ada --upsert-from-stdin
rigAssert "a name that is no task name: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigIn="$rigTmp/task.notitle" rigAs client-a rig-client bash "$rigItems" --grooming-create-backlog task-20261007T1040Z-notitle.md --owner-header-value ada --upsert-from-stdin
rigAssert "a text with no title: not-listed" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" )" "125 REFUSED not-listed"
rigAssert "nothing was written by any of the four" "$( rigBoardFiles )" "$rigBefore"

echo "-- 4. a form that cannot be sent --"
rigCallsBefore="$( rigCalls )"
rigAs client-a rig-client bash "$rigItems" --grooming-create-backlog task-20261007T1050Z-body.md --owner-header-value ada '--upsert-body:some text'
rigAssert "refused by the client with a reason that names --upsert-from-stdin, and the rig is not called" "$rigRc $( grep -c -F -e '--upsert-from-stdin' "$rigTmp/err" ) $(( $( rigCalls ) - rigCallsBefore ))" "1 1 0"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
