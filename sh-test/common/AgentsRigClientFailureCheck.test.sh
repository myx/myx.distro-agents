#!/usr/bin/env bash
## Behavioural check on what a rig client says when a board call fails, run rather than read: each failure of the link is one row, named by its code on standard error (`REFUSED <code> [<detail>]`, return code 125) and
## said in a sentence that names what failed and what to do, through the tool itself in rig-client mode and a stand-in `ssh`. Held:
##   1. the rig cannot be reached (the carrier ends at once with its own words): `unreachable`, the carrier’s words in the sentence, and the setting MDAT_RIG_URL named; it is not a timeout
##   2. the rig does not answer: `timeout`, after the seconds the setting MDAT_RIG_LINK_SECONDS names
##   3. no key was made: `key`, and the operation that makes it
##   4. a key the rig does not know: `refused`, and a revoked key: `revoked`; each says whom to ask
##   5. a tier that is too low: `tier`, with the minimum named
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
rigTmp="$( rigTempDir AgentsRigClientFailureCheck )" || exit 1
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
	( cd "$rigTmp/$asSide/ws" && env -i MDAT_WORKSPACE_MODE="$asMode" MDAT_RIG_LINK_SECONDS=2 HOME="$rigTmp/$asSide/home" PATH="$rigPath" MMDAPP="$rigTmp/$asSide/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/$asSide/data" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < "${rigIn:-/dev/null}"
	rigRc=$?
}
rigSide rig
for rigClient in ok low strange gone nokey ; do rigSide "client-$rigClient" "ssh://rig-client@rig.example" ; done
for rigClient in ok low strange gone ; do
	rigAs "client-$rigClient" rig-client bash "$rigTools" --manager-keys-generate rig-client
	[ "$rigRc" = 0 ] || rigRefuse "the key of client $rigClient could not be made: $( cat "$rigTmp/err" )"
done
rigAs rig team-rig bash "$rigTool" --collect-contact --id ada --name Ada --email ada@example.org --tier tier-admin --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id cleo --name Cleo --email cleo@example.org --tier tier-client --reached-by keeper-x
rigAs rig team-rig bash "$rigTool" --collect-contact --id dan --name Dan --email dan@example.org --tier tier-admin --reached-by keeper-x
rigIn="$rigTmp/client-ok/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact ada --workspace "Laptop 2"
[ "$rigRc" = 0 ] || rigRefuse "the key of client ok could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-low/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact cleo --workspace "Desk"
[ "$rigRc" = 0 ] || rigRefuse "the key of client low could not be registered: $( cat "$rigTmp/err" )"
rigIn="$rigTmp/client-gone/ws/.local/agents/rig-client/key.pub" rigAs rig team-rig bash "$rigTool" --collect-rig-client --contact dan --workspace "Old"
[ "$rigRc" = 0 ] || rigRefuse "the key of client gone could not be registered: $( cat "$rigTmp/err" )"
rigAs rig team-rig bash "$rigTool" --revoke-rig-client dan-old
[ "$rigRc" = 0 ] || rigRefuse "client gone could not be revoked: $( cat "$rigTmp/err" )"
rigIn=""
printf 'body\n' > "$rigTmp/body"
rigIn="$rigTmp/body" rigAs rig team-rig bash "$rigItems" --create-running --team-member keeper-x task-20261006T0900Z-one.md --upsert-from-stdin
[ "$rigRc" = 0 ] || rigRefuse "a board item could not be made: $( cat "$rigTmp/err" )"
rigIn=""
cat > "$rigTmp/carrier.sh" <<RIG_CARRIER
#!/usr/bin/env bash
cd "$rigTmp/rig/ws" && exec env -i MDAT_WORKSPACE_MODE=team-rig MDAT_RIG_CALL_MEMBER=keeper-x HOME="$rigTmp/rig/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigTmp/rig/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \\
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/rig/data" bash "$rigTools" --intern-rig-gateway --stdio --rig-name rig.example
RIG_CARRIER
chmod +x "$rigTmp/carrier.sh"
mkdir -p "$rigTmp/bin"
rigSsh(){ ## how -- the stand-in ssh: `run` starts the rig’s helper, `dead` ends at once with ssh’s own words, `mute` takes its input and says nothing
	case "$1" in
		run) printf '#!/usr/bin/env bash\nexec bash "%s/carrier.sh"\n' "$rigTmp" > "$rigTmp/bin/ssh" ;;
		dead) printf '#!/usr/bin/env bash\necho "ssh: connect to host rig.example port 22: Connection refused" >&2\nexit 255\n' > "$rigTmp/bin/ssh" ;;
		mute) printf '#!/usr/bin/env bash\nexec sleep 20\n' > "$rigTmp/bin/ssh" ;;
	esac
	chmod +x "$rigTmp/bin/ssh"
}
rigRead(){ ## client side -- the tool’s read of the item through the route
	rigAs "$1" rig-client bash "$rigItems" --get-board-item task-20261006T0900Z-one.md
}

echo "-- 1. the rig cannot be reached --"
rigSsh dead
rigStart="$( date +%s )"
rigRead client-ok
rigSpent=$(( $( date +%s ) - rigStart ))
rigAssert "125, the code unreachable on the first line of standard error" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" | sed 's/^REFUSED unreachable .*/REFUSED unreachable/' )" "125 REFUSED unreachable"
rigAssert "the sentence names the carrier’s own words and the setting" "$( grep -c -F 'Connection refused' "$rigTmp/err" ) $( grep -c -F 'MDAT_RIG_URL' "$rigTmp/err" ) $( grep -c -F 'could not be reached' "$rigTmp/err" )" "2 1 1"
rigAssert "it did not wait for the timeout (under 2 seconds)" "$( [ "$rigSpent" -lt 2 ] && echo fast || echo "slow $rigSpent" )" "fast"

echo "-- 2. the rig does not answer --"
rigSsh mute
rigRead client-ok
rigAssert "125, the code timeout, and the seconds in the sentence" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" ) $( grep -c -F 'did not answer in 2 seconds' "$rigTmp/err" )" "125 REFUSED timeout 2 1"

echo "-- 3. no key --"
rigSsh run
rigRead client-nokey
rigAssert "125, the code key, and the operation that makes the key" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" ) $( grep -c -F -e '--manager-keys-generate rig-client' "$rigTmp/err" )" "125 REFUSED key 1"

echo "-- 4. a key the rig does not know, and a revoked key --"
rigRead client-strange
rigAssert "refused: the code, and whom to ask" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" ) $( grep -c -F 'administrator' "$rigTmp/err" )" "125 REFUSED refused 1"
rigRead client-gone
rigAssert "revoked: the code, and whom to ask" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" ) $( grep -c -F 'administrator' "$rigTmp/err" )" "125 REFUSED revoked 1"

echo "-- 5. a tier that is too low --"
rigRead client-low
rigAssert "tier: the code with the minimum, and a sentence that names the minimum" "$rigRc $( grep -m 1 '^REFUSED' "$rigTmp/err" ) $( grep -c -F 'needs tier-admin' "$rigTmp/err" )" "125 REFUSED tier tier-admin 1"

echo "-- 6. what works still works --"
rigRead client-ok
rigAssert "a client at tier-admin reads the item as before" "$rigRc $( cmp -s "$rigTmp/out" "$rigTmp/rig/data/board/running/task-20261006T0900Z-one.md" && echo same || echo different )" "0 same"

printf '%s PASS, %s FAIL\n' "$rigPasses" "$rigFails"
[ "$rigFails" -eq 0 ]
