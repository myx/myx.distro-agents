#!/usr/bin/env bash
## Behavioural check on the proof of a rig client, run rather than read, across two workspaces built here: a client, in rig-client mode, with its key made by the key operation, and a rig,
## in team-rig mode, where that key is registered through --collect-rig-client. The real ssh-keygen signs and verifies; no network. Held:
##   1. the rig makes a challenge for a session: a nonce of 64 hexadecimal letters and the moment it expires; the client signs the text of its session, nonce, key and rig name,
##      and the rig accepts the signature for the client and its contact
##   2. refused, with the one answer `refused`, and the same answer for each: a signature over another session id, another nonce, another rig name, or another namespace; a nonce
##      used already, or expired; a key no client holds; a signature that is no signature
##   3. a client revoked with a valid signature answers `revoked`, and a key no client holds still answers `refused`: the answer does not show whether a key exists.
##      A valid signature for a contact who is suspended answers `refused`, and the same client is accepted once the contact is let in again
##   4. the client has no key, so it signs nothing and prints nothing; nothing printed anywhere holds the private key or a body of a signature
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
rigTmp="$( rigTempDir AgentsRigProofCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
for rigSide in client rig ; do
	mkdir -p "$rigTmp/$rigSide/ws/.local/.agents" "$rigTmp/$rigSide/ws/.local/agents" "$rigTmp/$rigSide/ws/.local/temp" "$rigTmp/$rigSide/home" "$rigTmp/$rigSide/data"
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$rigAcct" > "$rigTmp/$rigSide/ws/.local/.agents/magic-team.agent.env"
done
mkdir -p "$rigTmp/rig/ws/.local/agents/members/keeper-x"
printf -- '---\nname: keeper-x\ndescription: rig member\n---\n' > "$rigTmp/rig/ws/.local/agents/members/keeper-x/SKILL.md"
printf 'rig\n' > "$rigTmp/rig/ws/.local/agents/members/keeper-x/keeper-x.basic.md"
rigOut="$rigTmp/out" rigErr="$rigTmp/err" rigAll="$rigTmp/all" ; : > "$rigAll"
rigAs(){ ## side, mode, words... -- one call as a clean child of that side: stdin as it came, stdout in out, stderr in err, both kept in all
	local asSide="$1" asMode="$2" ; shift 2
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" HOME="$rigTmp/$asSide/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" ${rigEnv[@]+"${rigEnv[@]}"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigOut" 2> "$rigErr"
	rigRc=$?
	## the client prints its signature on purpose: what it says on stderr, and everything the rig printed, is what no body may be in
	if [ "$asSide" = rig ] ; then cat "$rigOut" "$rigErr" >> "$rigAll" ; else cat "$rigErr" >> "$rigAll" ; fi
}
rigEnv=()
rigFn(){ ## side, mode, function and words, the proof file sourced first
	local fnSide="$1" fnMode="$2" ; shift 2
	rigAs "$fnSide" "$fnMode" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigProof.decl.include" && "$@"' rig "$@"
}
rigChallenge(){ ## session -- the nonce the rig made, in rigNonce
	rigFn rig team-rig AgentsToolsRigProofChallenge "$1" < /dev/null
	rigNonce="$( LC_ALL=C cut -d ' ' -f 1 "$rigOut" )"
}
rigSign(){ ## session, nonce, rig name -- the signature on stdout of the client
	rigFn client rig-client AgentsToolsRigProofSign "$1" "$2" "$3" < /dev/null
	cat "$rigOut"
}
rigVerify(){ ## session, nonce, rig name, fingerprint, signature file -- the answer in out, the rc in rigRc
	rigFn rig team-rig AgentsToolsRigProofVerify "$1" "$2" "$3" "$4" < "$5"
}
## the client’s key, made by the key operation, and its registration at the rig
rigAs client rig-client bash "$rigTools" --manager-keys-generate rig-client < /dev/null
[ "$rigRc" = 0 ] || rigRefuse "the key of the client could not be made: $( cat "$rigErr" )"
rigPub="$rigTmp/client/ws/.local/agents/rig-client/key.pub"
rigPrint="$( "$rigKeygen" -l -f "$rigPub" | awk '{ print $2 ; }' )"
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --reached-by keeper-x < /dev/null
[ "$rigRc" = 0 ] || rigRefuse "the contact of the rig could not be recorded: $( cat "$rigErr" )"
rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact ada --workspace "Laptop 2" < "$rigPub"
[ "$rigRc" = 0 ] || rigRefuse "the key could not be registered at the rig: $( cat "$rigErr" )"
## a key no client holds
"$rigKeygen" -q -t ed25519 -N '' -C stranger -f "$rigTmp/stranger" < /dev/null > /dev/null 2>&1 || rigRefuse "a key could not be made"
rigPrintStranger="$( "$rigKeygen" -l -f "$rigTmp/stranger.pub" | awk '{ print $2 ; }' )"
rigSignText(){ ## key file, namespace, text -- the armoured signature a key makes of a text
	printf '%s' "$3" | "$rigKeygen" -Y sign -f "$1" -n "$2" 2> /dev/null
}
rigSignText "$rigTmp/stranger" rig-client-auth probe | grep -q -F 'BEGIN SSH SIGNATURE' || rigRefuse "this ssh-keygen cannot sign with -Y, which the proof needs"
rigText(){ ## session, nonce, fingerprint, rig name -- the signed text
	printf 'rig-client-auth 1\n%s\n%s\n%s\n%s\n' "$1" "$2" "$3" "$4"
}

echo "-- 1. a proof accepted --"
rigChallenge s1
rigAssert "the rig’s challenge: a nonce of 64 hexadecimal letters, then the moment it expires, a number" "$rigRc $( LC_ALL=C cut -d ' ' -f 1 "$rigOut" | grep -c -E '^[0-9a-f]{64}$' ) $( LC_ALL=C cut -d ' ' -f 2 "$rigOut" | grep -c -E '^[0-9]+$' )" "0 1 1"
rigSign s1 "$rigNonce" rig.example > "$rigTmp/sig.1"
rigAssert "the client signs: an armoured signature, and nothing else on stdout" "$rigRc $( head -n 1 "$rigTmp/sig.1" ) $( tail -n 1 "$rigTmp/sig.1" )" "0 -----BEGIN SSH SIGNATURE----- -----END SSH SIGNATURE-----"
rigVerify s1 "$rigNonce" rig.example "$rigPrint" "$rigTmp/sig.1"
rigAssert "the rig accepts it for the client and its contact" "$rigRc $( cat "$rigOut" )" "0 ok ada-laptop-2 ada"

echo "-- 2. refused, each with the one answer --"
rigBadAnswers=""
rigTry(){ ## label, session to sign, nonce to sign, rig name signed, namespace, key file -- a challenge made fresh, the signature over what is given, the verdict
	rigChallenge s1
	local tryNonce="${3:-$rigNonce}"
	rigSignText "${6:-$rigTmp/client/ws/.local/agents/rig-client/key}" "${5:-rig-client-auth}" "$( rigText "${2:-s1}" "$tryNonce" "${rigTryPrint:-$rigPrint}" "${4:-rig.example}" )" > "$rigTmp/sig.try"
	rigVerify s1 "$rigNonce" rig.example "${rigTryPrint:-$rigPrint}" "$rigTmp/sig.try"
	printf '%s' "$rigRc $( cat "$rigOut" )"
}
rigAssert "a signature over another session id" "$( rigTry x s2 )" "1 refused"
rigAssert "a signature over another nonce" "$( rigTry x s1 0000000000000000000000000000000000000000000000000000000000000000 )" "1 refused"
rigAssert "a signature over another rig name" "$( rigTry x s1 '' other.example )" "1 refused"
rigAssert "a signature in another namespace" "$( rigTry x s1 '' '' other-namespace )" "1 refused"
rigAssert "a key no client holds, signing as itself" "$( rigTryPrint="$rigPrintStranger" rigTry x s1 '' '' '' "$rigTmp/stranger" )" "1 refused"
rigChallenge s1
printf 'not a signature\n' > "$rigTmp/sig.junk"
rigVerify s1 "$rigNonce" rig.example "$rigPrint" "$rigTmp/sig.junk"
rigAssert "a signature that is no signature" "$rigRc $( cat "$rigOut" )" "1 refused"
rigChallenge s1
rigSign s1 "$rigNonce" rig.example > "$rigTmp/sig.once"
rigVerify s1 "$rigNonce" rig.example "$rigPrint" "$rigTmp/sig.once"
rigVerify s1 "$rigNonce" rig.example "$rigPrint" "$rigTmp/sig.once"
rigAssert "a nonce used already: the second proof is refused" "$rigRc $( cat "$rigOut" )" "1 refused"
rigEnv=(MDAT_RIG_CHALLENGE_SECONDS=1)
rigChallenge s1
rigSign s1 "$rigNonce" rig.example > "$rigTmp/sig.late"
sleep 3
rigVerify s1 "$rigNonce" rig.example "$rigPrint" "$rigTmp/sig.late"
rigAssert "a nonce that expired" "$rigRc $( cat "$rigOut" )" "1 refused"
rigEnv=()
rigVerify s9 "$rigNonce" rig.example "$rigPrint" "$rigTmp/sig.late"
rigAssert "a session the rig made no challenge for" "$rigRc $( cat "$rigOut" )" "1 refused"

echo "-- 3. suspended, revoked, and the answer that hides nothing --"
for rigWord in yes no ; do
	rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --suspended "$rigWord" --reached-by keeper-x < /dev/null
	rigChallenge s1
	rigSign s1 "$rigNonce" rig.example > "$rigTmp/sig.held"
	rigVerify s1 "$rigNonce" rig.example "$rigPrint" "$rigTmp/sig.held"
	rigAssert "a valid signature for a contact with suspended: $rigWord" "$rigRc $( cat "$rigOut" )" "$( [ "$rigWord" = yes ] && echo '1 refused' || echo '0 ok ada-laptop-2 ada' )"
done
rigAs rig team-rig bash "$rigTool" --revoke-rig-client ada-laptop-2 < /dev/null
rigChallenge s1
rigSign s1 "$rigNonce" rig.example > "$rigTmp/sig.rev"
rigVerify s1 "$rigNonce" rig.example "$rigPrint" "$rigTmp/sig.rev"
rigAssert "a client revoked, with a valid signature: revoked" "$rigRc $( cat "$rigOut" )" "1 revoked"
rigAssert "a key no client holds, and a bad signature, answer alike" "$( rigTryPrint="$rigPrintStranger" rigTry x s1 '' '' '' "$rigTmp/stranger" ) $( rigTry x s2 )" "1 refused 1 refused"

echo "-- 4. nothing leaks --"
rm -f "$rigTmp/client/ws/.local/agents/rig-client/key" "$rigTmp/client/ws/.local/agents/rig-client/key.pub"
rigSign s1 "$rigNonce" rig.example > "$rigTmp/sig.nokey"
rigAssert "a client with no key signs nothing and prints nothing" "$rigRc $(( $( wc -c < "$rigTmp/sig.nokey" ) ))" "1 0"
rigSecond="$( LC_ALL=C sed -n 2p "$rigTmp/stranger" )"
rigAssert "nothing printed by any call holds a private key armour or a body of a signature" "$( grep -c -F -e 'PRIVATE KEY' -e "$( LC_ALL=C sed -n 2p "$rigTmp/sig.1" )" "$rigAll" || : )" "0"
printf '%s\n' "$rigSecond" > "$rigTmp/control"
rigAssert "the probe is able to fail: the same search over a file holding such a line finds it" "$( grep -c -F -e 'PRIVATE KEY' -e "$rigSecond" "$rigTmp/control" )" "1"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
