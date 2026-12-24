#!/usr/bin/env bash
## Behavioural check on the rig side of the SSH carrier, run rather than read: `DistroAgentsContacts.fn.sh --rig-client-authorized-keys --rig-name <name> [--fingerprint <fingerprint>]` prints the lines of an
## `authorized_keys` file, or the answer of an `AuthorizedKeysCommand`, for the registered rig clients that are not revoked. Held, in a rig:
##   1. a line for each live client, none for a revoked one: `restrict,command="<command>" <the client’s public key line>`; `restrict` takes away the terminal and every forwarding
##   2. `--fingerprint` answers the one line of the key with that fingerprint, and nothing for a revoked, an unknown or a malformed one
##   3. a rig name that could break the line (a space, a quote, a leading hyphen, none) is refused, and nothing is printed
##   4. the command, run as `sshd` runs a forced command (a clean environment, through `sh -c`), starts the rig’s helper: it answers a hello with a challenge for the rig name it was given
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
rigTmp="$( rigTempDir AgentsRigSshRigSideCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
rigSide(){ ## side -- a workspace of that name: its tree, the owner’s console account, and a member the rig can name; the team data root is the default one
	mkdir -p "$rigTmp/$1/ws/.local/.agents" "$rigTmp/$1/ws/.local/agents" "$rigTmp/$1/ws/.local/temp" "$rigTmp/$1/home"
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigTmp/$1/ws/.local/.agents/magic-team.agent.env"
	mkdir -p "$rigTmp/$1/ws/.local/agents/members/keeper-x"
	printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/SKILL.md"
	printf 'rig\n' > "$rigTmp/$1/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
}
rigIn=""
rigAs(){ ## side, mode, words... -- one call as a clean child of that side: stdout in out, stderr in err
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/$asSide/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigSide rig
for rigClient in a b ; do
	rigSide "client-$rigClient"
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
rigAs rig team-rig bash "$rigTool" --revoke-rig-client cleo-desk
[ "$rigRc" = 0 ] || rigRefuse "client b could not be revoked: $( cat "$rigTmp/err" )"
rigKeyA="$( awk '{ print $1 " " $2 ; exit ; }' "$rigTmp/client-a/ws/.local/agents/rig-client/key.pub" )"
rigPrintA="$( ssh-keygen -l -f "$rigTmp/client-a/ws/.local/agents/rig-client/key.pub" | awk '{ print $2 ; exit ; }' )"
rigPrintB="$( ssh-keygen -l -f "$rigTmp/client-b/ws/.local/agents/rig-client/key.pub" | awk '{ print $2 ; exit ; }' )"

echo "-- 1. the lines of the live clients --"
rigAs rig team-rig bash "$rigTool" --rig-client-authorized-keys --rig-name rig.example
rigAssert "one line, for the live client, and the operation ends 0" "$rigRc $( awk 'END { print NR ; }' "$rigTmp/out" )" "0 1"
rigAssert "the line begins with restrict and a forced command, and ends with the client’s own public key, its type and text" "$( sed -n 1p "$rigTmp/out" | cut -c1-23 ) $( sed -n 1p "$rigTmp/out" | grep -c -F -- "\" $rigKeyA" )" "restrict,command=\"env M 1"
rigAssert "the revoked client has no line" "$( grep -c -F -- "$( awk '{ print $2 ; }' "$rigTmp/client-b/ws/.local/agents/rig-client/key.pub" )" "$rigTmp/out" )" "0"

echo "-- 2. the answer for one fingerprint --"
rigAs rig team-rig bash "$rigTool" --rig-client-authorized-keys --rig-name rig.example --fingerprint "$rigPrintA"
rigAssert "the live client’s fingerprint: its one line" "$rigRc $( awk 'END { print NR ; }' "$rigTmp/out" ) $( grep -c -F -- "\" $rigKeyA" "$rigTmp/out" )" "0 1 1"
rigAs rig team-rig bash "$rigTool" --rig-client-authorized-keys --rig-name rig.example --fingerprint "$rigPrintB"
rigAssert "the revoked client’s fingerprint: nothing, and 0" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"
rigAs rig team-rig bash "$rigTool" --rig-client-authorized-keys --rig-name rig.example --fingerprint "SHA256:nothing"
rigAssert "an unknown fingerprint: nothing, and 0" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"
rigAs rig team-rig bash "$rigTool" --rig-client-authorized-keys --rig-name rig.example --fingerprint 'SHA256:a b'
rigAssert "a fingerprint with a space: nothing, and 1" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "1 0"

echo "-- 3. a rig name that could break the line --"
for rigBad in "rig example" 'rig"x' "-rig" "rig;x" ; do
	rigAs rig team-rig bash "$rigTool" --rig-client-authorized-keys --rig-name "$rigBad"
	rigAssert "refused: $rigBad" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "1 0"
done
rigAs rig team-rig bash "$rigTool" --rig-client-authorized-keys
rigAssert "no rig name: refused" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "1 0"

echo "-- 4. the command, as sshd runs it --"
rigAs rig team-rig bash "$rigTool" --rig-client-authorized-keys --rig-name rig.example
rigCommand="$( sed -n 1p "$rigTmp/out" | sed -e 's/^restrict,command="//' -e 's/" ssh-.*$//' )"
printf '{"frameOp":"hello","protocolVersion":1,"keyFingerprint":"%s"}\n' "$rigPrintA" > "$rigTmp/hello"
( cd / && env -i HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" /bin/sh -c "$rigCommand" < "$rigTmp/hello" > "$rigTmp/said" 2> "$rigTmp/said.err" )
rigAssert "run with a clean environment through sh -c, it answers the hello with a challenge" "$( head -c 40 "$rigTmp/said" | grep -c -F '{"frameOp":"challenge","sessionId":"' )" "1"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
