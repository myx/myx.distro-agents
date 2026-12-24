#!/usr/bin/env bash
## Behavioural check on the SSH carrier of the rig link, run rather than read: the words of the `ssh` command the client starts, built from MDAT_RIG_URL, and a sync through a stand-in `ssh` (first on the
## client’s PATH) that records its words and runs the rig’s helper in the rig. No network. Held:
##   1. the words for `ssh://[user@]host[:port]`: a stream with no terminal, no prompt, the client’s own key and only it, the port and the user where the URL has them, the host key checked, and no remote
##      command: the forced command of the rig’s account starts the helper
##   2. what turns the check off is in no word: no host key check off, no known hosts file thrown away
##   3. a URL that could be read as an option or a command is refused with no words: a user or a host starting with a hyphen, a character the shell reads, a port that is no number
##   4. the other carriers say they are not built, and a clear text URL off loopback is refused
##   5. the sync through the stand-in `ssh` moves the board as the stream did, the stand-in was called with the words of 1, and the rig name the proof signs is the host of the URL: a rig that answers to another name refuses it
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
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigSshCarrierCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigHoldersEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
rigSide(){ ## side
	mkdir -p "$rigTmp/$1/ws/.local/.agents" "$rigTmp/$1/ws/.local/agents" "$rigTmp/$1/ws/.local/temp" "$rigTmp/$1/home" "$rigTmp/$1/data"
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigTmp/$1/ws/.local/.agents/magic-team.agent.env"
	mkdir -p "$rigTmp/$1/ws/.local/agents/members/keeper-x"
	printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/SKILL.md"
	printf 'rig\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
}
rigPath="/usr/bin:/bin:/usr/sbin:/sbin" rigIn=""
rigAs(){ ## side, mode, words... -- one call as a clean child of that side, on the PATH rigPath
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigSide rig ; rigSide client
rigAs client rig-client bash "$rigTools" --manager-keys-generate rig-client
[ "$rigRc" = 0 ] || rigRefuse "the key of the client could not be made: $( cat "$rigTmp/err" )"
rigKey="$rigTmp/client/ws/.local/agents/rig-client/key"
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-admin --reached-by keeper-x
rigIn="$rigKey.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact ada --workspace "Laptop 2"
[ "$rigRc" = 0 ] || rigRefuse "the key could not be registered: $( cat "$rigTmp/err" )"
printf 'body of one\n' > "$rigTmp/body"
rigIn="$rigTmp/body" rigAs rig team-rig bash "$rigItems" --create-running --team-member keeper-x task-20261006T0900Z-one.md --upsert-from-stdin
[ -f "$rigTmp/rig/data/board/running/task-20261006T0900Z-one.md" ] || rigRefuse "a board item could not be made: $( cat "$rigTmp/err" )"
rigIn=""
## the rig’s end, as a forced command would start it, and a stand-in ssh that records its words and runs it
rigRigName=rig.example
rigCarrier(){ ## -- writes the carrier script for the rig name in rigRigName
	cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name $rigRigName
RIG_CARRIER
	chmod +x "$rigTmp/carrier.sh"
}
rigCarrier
mkdir -p "$rigTmp/bin"
cat > "$rigTmp/bin/ssh" <<RIG_SSH
#!/usr/bin/env bash
printf '%s\n' "\$@" > "$rigTmp/ssh.args"
exec bash "$rigTmp/carrier.sh"
RIG_SSH
chmod +x "$rigTmp/bin/ssh"
rigUrl(){ ## url -- the client’s setting
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_RIG_URL=%s\n' "$rigAcct" "$1" > "$rigTmp/client/ws/.local/.agents/magic-team.agent.env"
}
rigWords(){ ## url -- the words of the carrier for that url, one a line, and rc
	rigAs client rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" && AgentsToolsRigLinkCarrierInto rigWordList "$1" && printf "%s\n" "${rigWordList[@]}"' rig "$1"
}
rigFlat(){ LC_ALL=C tr '\n' ' ' < "$1" ; }

echo "-- 1. the words --"
rigWords "ssh://rig-client@rig.example:24022"
rigAssert "with a user and a port" "$rigRc $( rigFlat "$rigTmp/out" )" "0 ssh -T -o BatchMode=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=4 -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes -i $rigKey -p 24022 rig-client@rig.example "
rigWords "ssh://rig.example"
rigAssert "with neither: no port word, no user" "$rigRc $( rigFlat "$rigTmp/out" )" "0 ssh -T -o BatchMode=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=4 -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes -i $rigKey rig.example "

echo "-- 2. nothing turns the check off --"
rigWords "ssh://rig-client@rig.example:24022"
rigAssert "no word switches the host key check off or discards the known hosts, and the check is named on" "$( grep -c -E -i 'StrictHostKeyChecking=(no|accept-new|off)|UserKnownHostsFile|CheckHostIP=no|ProxyCommand|LocalCommand' "$rigTmp/out" || : ) $( grep -c -x -F 'StrictHostKeyChecking=yes' "$rigTmp/out" )" "0 1"

echo "-- 3. a URL that is read as an option --"
rigBad=""
for rigBadUrl in 'ssh://-oProxyCommand=x@rig.example' 'ssh://rig-client@-rig.example' 'ssh://rig.example:22x' 'ssh://rig.example;rm' 'ssh://rig-client@rig.example:99999' 'ssh://' 'ssh://rig example' ; do
	rigWords "$rigBadUrl"
	[ "$rigRc" = 1 ] && [ "$(( $( wc -c < "$rigTmp/out" ) ))" = 0 ] || rigBad="$rigBad [$rigBadUrl]"
done
rigAssert "each is refused and gives no word" "${rigBad:- all refused}" " all refused"

echo "-- 4. the others --"
rigWords "https://rig.example"
rigAssert "https is built since the HTTPS carrier: its words end with the host (AgentsRigHttpsCheck holds the rest)" "$rigRc $( tail -n 1 "$rigTmp/out" )" "0 rig.example"
rigWords "wss://rig.example"
rigAssert "wss is built since the WebSocket carrier: its words end with the host (AgentsRigWebSocketCheck holds the rest)" "$rigRc $( tail -n 1 "$rigTmp/out" )" "0 rig.example"
rigWords "http://rig.example"
rigAssert "clear text off loopback is refused" "$rigRc $(( $( wc -c < "$rigTmp/out" ) ))" "1 0"

echo "-- 5. a sync through the stand-in --"
rigUrl "ssh://rig-client@rig.example:24022"
rigPath="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin"
rigAs client rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" && AgentsToolsRigLinkSyncUrl board'
rigAssert "the board is synced" "$rigRc $( cat "$rigTmp/out" )" "0 SYNCED board 1 0"
rigAssert "the item is in the cache as the rig has it" "$( cmp -s "$rigTmp/rig/data/board/running/task-20261006T0900Z-one.md" "$rigTmp/client/ws/.local/cache/rig-client/board/running/task-20261006T0900Z-one.md" && echo same )" "same"
rigAssert "the stand-in was called with the words of the carrier" "$( rigFlat "$rigTmp/ssh.args" )" "-T -o BatchMode=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=4 -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes -i $rigKey -p 24022 rig-client@rig.example "
rigRigName=other.example ; rigCarrier
rm -rf "$rigTmp/client/ws/.local/cache"
rigAs client rig-client bash "$rigTools" --rig-link stop
rigAs client rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" && AgentsToolsRigLinkSyncUrl board'
rigAssert "a rig that answers to another name than the host of the URL refuses the proof, and nothing is cached" "$rigRc $( cat "$rigTmp/out" ) $( [ -e "$rigTmp/client/ws/.local/cache/rig-client/board" ] && echo cached || echo none )" "1 REFUSED refused none"
rigPath="/usr/bin:/bin:/usr/sbin:/sbin"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
