#!/usr/bin/env bash
## Behavioural check on the key a rig-client workspace proves itself with, run rather than read: the key `rig-client` of the
## --manager-keys-* family, against a workspace built here, with the real ssh-keygen. It is listed and made in rig-client mode
## only, in the workspace’s own .local/agents/rig-client folder, and it is none of the keys of the account’s ssh home.
## Held:
##   1. in rig-client mode the list names the key, group `ours`, its files in .local/agents/rig-client, absent until it is made; in
##      the other two modes the list has no such row and the key is refused by name
##   2. generate makes the pair: the folder mode 700, the private file 600, the public file 644, ed25519 with no passphrase, the
##      comment the word rig-client alone, so no host name and no account name; one row `generated` with the fingerprint of the
##      public file; the ssh home of the account is not made or touched
##   3. nothing of the private key is in what any call printed, and the probe is shown able to see it
##   4. a second generate refuses and changes no file; regenerate replaces both files with another fingerprint, the comment as it was
##   5. from inside a member’s session each of the three operations is refused
## Offline; only the rig’s own tree is written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPackage="${rigHere%/sh-lib}"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigKeygen="$( PATH=/usr/bin:/bin command -v ssh-keygen )" || rigRefuse "this machine has no ssh-keygen"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigClientKeyCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigSkills="$rigTmp/skills" ; rigHostDir="$rigTmp/etc-ssh"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents" "$rigHome" "$rigSkills" "$rigHostDir"
: > "$rigWs/.local/.agents/keeper-rig.agent.env" ; chmod 770 "$rigWs/.local/.agents" ; chmod 660 "$rigWs/.local/.agents"/*.agent.env
[ "$rigHome" != "$HOME" ] || rigRefuse "the rig account is the real one"
rigRealBefore="$( cksum < "$HOME/.ssh/id_ed25519.pub" 2> /dev/null || echo none ) $( cksum < "$HOME/.gitconfig" 2> /dev/null || echo none )"
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
: > "$rigTmp/all"
rigPre=(MDAT_WORKSPACE_MODE=rig-client)
rigRun(){ ## tool arguments... -- one dispatcher call from the rig workspace as the rig account; rc in rigRc, stdout in out, stderr in err, both kept in all
	rigRc=0
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_MANAGER_KEYS_HOST_DIR="$rigHostDir" ${rigPre[@]+"${rigPre[@]}"} \
		bash "$rigTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
	cat "$rigTmp/out" "$rigTmp/err" >> "$rigTmp/all"
}
rigFlat(){ LC_ALL=C tr '\t' ' ' < "$1" | LC_ALL=C tr '\n' '/' ; }
rigMode(){ stat -f '%Lp' "$1" 2> /dev/null || stat -c '%a' "$1" ; }
rigPrint(){ "$rigKeygen" -l -f "$1" | awk '{ print $2 ; }' ; }
rigRow(){ awk -F'\t' '$1 == "key" && $2 == "rig-client" { print $4, $9, $10 ; }' "$rigTmp/out" ; }
rigDir="$rigWs/.local/agents/rig-client"
rigPrivate="$rigDir/key"

echo "-- 1. the list, in each mode --"
rigRun --manager-keys-list
rigAssert "in rig-client mode the list names the key: group ours, its files in the workspace folder, absent" "$rigRc $( rigRow )" "0 ours $rigPrivate.pub absent"
rigPre=(MDAT_WORKSPACE_MODE=just-agents)
rigRun --manager-keys-list
rigAssert "in just-agents mode the list has no such row" "$rigRc $( rigRow | awk 'END { print NR ; }' )" "0 0"
rigPre=(MDAT_WORKSPACE_MODE=team-rig)
rigRun --manager-keys-list
rigAssert "in team-rig mode the list has no such row" "$rigRc $( rigRow | awk 'END { print NR ; }' )" "0 0"
rigRun --manager-keys-generate rig-client
rigAssert "outside rig-client mode the key is refused by name, and nothing is made" "$rigRc $( [ -e "$rigDir" ] && echo made || echo none ) $( grep -c -F -- 'no key is named' "$rigTmp/err" )" "1 none 1"
rigPre=(MDAT_WORKSPACE_MODE=rig-client)

echo "-- 2. generate: the pair --"
rigRun --manager-keys-generate rig-client
rigAssert "the call ends 0 and prints one row: generated, the key, its private file, its type and its fingerprint" "$rigRc $( rigFlat "$rigTmp/out" )" "0 generated rig-client $rigPrivate ssh-ed25519 $( rigPrint "$rigPrivate.pub" )/"
rigAssert "the folder is mode 700, the private file 600, the public file 644" "$( rigMode "$rigDir" ) $( rigMode "$rigPrivate" ) $( rigMode "$rigPrivate.pub" )" "700 600 644"
rigAssert "it is ed25519 with no passphrase, and its comment is the word rig-client alone" "$( LC_ALL=C cut -d ' ' -f 1 "$rigPrivate.pub" ) $( LC_ALL=C cut -d ' ' -f 3- "$rigPrivate.pub" ) $( "$rigKeygen" -y -P '' -f "$rigPrivate" > /dev/null 2>&1 && echo opens )" "ssh-ed25519 rig-client opens"
rigAssert "the ssh home of the account is not made" "$( [ -e "$rigHome/.ssh" ] && echo made || echo none )" "none"
rigRun --manager-keys-list
rigAssert "the list now reads the key present" "$( rigRow )" "ours $rigPrivate.pub present"
rigRun --manager-keys-list
rigAssert "the key the tools connect out with is not this key: no outgoing row names its file" "$( awk -F'\t' -v ownFile="$rigPrivate.pub" '$1 == "key" && $2 == "outgoing" && $9 == ownFile { print "same" ; }' "$rigTmp/out" )" ""

echo "-- 3. nothing of the private key is printed --"
rigSecondLine="$( LC_ALL=C sed -n 2p "$rigPrivate" )"
rigAssert "no call so far printed a line of the private file or its armour" "$( grep -c -F -e 'PRIVATE KEY' -e "$rigSecondLine" "$rigTmp/all" || : )" "0"
printf '%s\n' "$rigSecondLine" > "$rigTmp/control"
rigAssert "the probe is able to fail: the same search over a file holding that line finds it" "$( grep -c -F -e 'PRIVATE KEY' -e "$rigSecondLine" "$rigTmp/control" )" "1"

echo "-- 4. a second generate, and regenerate --"
rigSumBefore="$( cksum "$rigPrivate" "$rigPrivate.pub" )"
rigRun --manager-keys-generate rig-client
rigAssert "a second generate refuses, says how to replace it, prints nothing and changes no file" "$rigRc $(( $( wc -c < "$rigTmp/out" ) )) $( grep -c -F -- '--manager-keys-regenerate' "$rigTmp/err" ) $( [ "$( cksum "$rigPrivate" "$rigPrivate.pub" )" = "$rigSumBefore" ] && echo same )" "1 0 1 same"
rigPrintBefore="$( rigPrint "$rigPrivate.pub" )"
rigRun --manager-keys-regenerate rig-client
rigAssert "regenerate replaces both files: one row, another fingerprint, the modes and the comment as they were" "$rigRc $( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 1-3 ) $( [ "$( rigPrint "$rigPrivate.pub" )" != "$rigPrintBefore" ] && echo another ) $( rigMode "$rigPrivate" ) $( rigMode "$rigPrivate.pub" ) $( LC_ALL=C cut -d ' ' -f 3- "$rigPrivate.pub" )" "0 regenerated rig-client $rigPrivate another 600 644 rig-client"
rigAssert "the new fingerprint is in the row, and no file of its making is left beside the key" "$( rigFlat "$rigTmp/out" | LC_ALL=C cut -d ' ' -f 4-5 ) $( for rigName in "$rigDir"/* ; do printf '%s ' "${rigName##*/}" ; done )" "ssh-ed25519 $( rigPrint "$rigPrivate.pub" )/ key key.pub "
rigAssert "regenerate printed nothing of the private key either" "$( grep -c -F -e 'PRIVATE KEY' -e "$( LC_ALL=C sed -n 2p "$rigPrivate" )" "$rigTmp/all" || : )" "0"

echo "-- 5. from a member’s session --"
rigPre=(MDAT_WORKSPACE_MODE=rig-client MDAT_SPAWN_AGENT=magic-coordinator)
rigSumBefore="$( cksum "$rigPrivate" "$rigPrivate.pub" )"
rigBad=""
for rigOp in generate regenerate delete ; do
	rigRun --manager-keys-$rigOp rig-client
	[ "$rigRc" = 1 ] && [ "$(( $( wc -c < "$rigTmp/out" ) ))" = 0 ] || rigBad="$rigBad [$rigOp]"
done
rigAssert "a member’s session is refused each, magic-coordinator’s too, and the key stands as it was" "${rigBad:- all refused} $( [ "$( cksum "$rigPrivate" "$rigPrivate.pub" )" = "$rigSumBefore" ] && echo same )" " all refused same"

echo "-- 6. nothing of the real account was touched --"
rigAssert "the real ssh key and the real git settings are as they were" "$( cksum < "$HOME/.ssh/id_ed25519.pub" 2> /dev/null || echo none ) $( cksum < "$HOME/.gitconfig" 2> /dev/null || echo none )" "$rigRealBefore"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
