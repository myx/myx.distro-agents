#!/usr/bin/env bash
## Behavioural check on the local carrier of the rig link, run rather than read: `local://<place name>` is the carrier to a rig workspace on the same computer. The place is looked up by name in the client’s own place registry,
## the rig’s own installed tooling (`<place>/.local`) starts the gateway with a clean environment, as the forced command of the SSH carrier does, and the rig name the proof signs is the place name. No network. Held:
##   1. the words of the carrier end with the place name; a name that could be read as an option or a path is refused with no words
##   2. a sync through the carrier moves the board as the stream did, and the client’s own environment does not reach the rig
##   3. a place that is not registered, and a place with no installed tooling, are refused and nothing is cached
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
rigTmp="$( rigTempDir AgentsRigLocalCarrierCheck )" || exit 1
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
rigRigData="$rigTmp/rig/data"
[ -f "$rigRigData/board/running/task-20261006T0900Z-one.md" ] || rigRefuse "a board item could not be made: $( cat "$rigTmp/err" )"
rigIn=""
## the rig place: its own installed tooling, its team data in the store a workspace has by default, and a row for it in the registry of the client
mv "$rigTmp/rig/data" "$rigTmp/rig/ws/.local/agents/team-data-root" && rigRigData="$rigTmp/rig/ws/.local/agents/team-data-root" ; printf 'MDAT_WORKSPACE_MODE=team-rig\n' >> "$rigTmp/rig/ws/.local/.agents/magic-team.agent.env"
mkdir -p "$rigTmp/rig/ws/.local/myx"
for rigPart in myx.distro-agents myx.distro-.local myx.common ; do
	rsync -rt --exclude=.git --exclude=sh-test "$MDLT_ORIGIN/myx/$rigPart/" "$rigTmp/rig/ws/.local/myx/$rigPart/" || rigRefuse "the tooling $rigPart could not be copied into the rig place"
done
rigPlace=rig-place
rigRegister(){ ## place name, path -- a row in the registry of the client
	printf '%s\tworkspace\tread-write\t%s\tworkspace\n' "$1" "$2" > "$rigTmp/client/ws/.local/agents/directories.registry"
}
rigRegister "$rigPlace" "$rigTmp/rig/ws"
rigUrl(){ ## url -- the client’s setting
	printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nMDAT_RIG_URL=%s\n' "$rigAcct" "$1" > "$rigTmp/client/ws/.local/.agents/magic-team.agent.env"
}
rigWords(){ ## url -- the words of the carrier for that url, one a line, and rc
	rigAs client rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" && AgentsToolsRigLinkCarrierInto rigWordList "$1" && printf "%s\n" "${rigWordList[@]}"' rig "$1"
}
rigSync(){ rigAs client rig-client bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigLink.decl.include" && AgentsToolsRigLinkSyncUrl board' ; }
rigCached(){ [ -e "$rigTmp/client/ws/.local/cache/rig-client/board/running/task-20261006T0900Z-one.md" ] && echo cached || echo none ; }

echo "-- 1. the words --"
rigWords "local://$rigPlace"
rigAssert "bash, the carrier script, the place name last" "$rigRc $( tail -n 1 "$rigTmp/out" ) $( sed -n 1p "$rigTmp/out" ) $( sed -n 2p "$rigTmp/out" | sed 's|.*/||' )" "0 $rigPlace bash AgentsRigLocalCarrier.sh"
rigBad=""
for rigBadUrl in 'local://' 'local://-x' 'local://a b' 'local://a/b' 'local://rig-place:22' 'local://rig_place' 'local://rig;place' 'local://a@b' ; do
	rigWords "$rigBadUrl"
	[ "$rigRc" = 1 ] && [ "$(( $( wc -c < "$rigTmp/out" ) ))" = 0 ] || rigBad="$rigBad [$rigBadUrl]"
done
rigAssert "a name that is empty, an option, a path, a port or has a character the shell reads is refused with no word" "${rigBad:- all refused}" " all refused"

echo "-- 2. a sync through the carrier --"
rigUrl "local://$rigPlace"
rigPath="$( dirname "$( command -v myx.common )" ):/usr/bin:/bin:/usr/sbin:/sbin"
rigSync
rigAssert "the board is synced" "$rigRc $( cat "$rigTmp/out" )" "0 SYNCED board 1 0"
rigAssert "the item is in the cache as the rig has it" "$( cmp -s "$rigRigData/board/running/task-20261006T0900Z-one.md" "$rigTmp/client/ws/.local/cache/rig-client/board/running/task-20261006T0900Z-one.md" && echo same )" "same"

echo "-- 3. a place that is not there --"
rm -rf "$rigTmp/client/ws/.local/cache" ; rigAs client rig-client bash "$rigTools" --rig-link stop
rigRegister other-place "$rigTmp/rig/ws"
rigSync
rigAssert "a place that is not registered is refused and nothing is cached" "$( [ "$rigRc" != 0 ] && echo refused ) $( rigCached )" "refused none"
rigRegister "$rigPlace" "$rigTmp/bare"
mkdir -p "$rigTmp/bare/.local"
rigAs client rig-client bash "$rigTools" --rig-link stop
rigSync
rigAssert "a place with no installed tooling is refused and nothing is cached" "$( [ "$rigRc" != 0 ] && echo refused ) $( rigCached )" "refused none"
rigPath="/usr/bin:/bin:/usr/sbin:/sbin"

printf '\nTOTAL: %d passed, %d failed\n' "$rigPasses" "$rigFails"
[ "$rigFails" = 0 ]
