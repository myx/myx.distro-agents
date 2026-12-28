#!/usr/bin/env bash
## Behavioural check on sh-lib/session/AgentsSessionParts.decl.include, the small file the client hooks read instead of the session
## concern's whole store include: the sessions store's leaf and its builders, generated from
## sh-lib/session/AgentsTools.SessionStore.decl.include by sh-scripts/AgentsSessionPartsMake.sh. Held:
##   1. the file is exactly what its generator prints from the store include and its Paths include, and the generator's --check says so
##   2. a store whose leaf moved, and nothing else, makes the check fail: the drift is caught rather than shipped
##   3. a store whose builder moved, and nothing else, makes the check fail: every block the parts file carries is watched
##   4. control: the untouched copy of all of them passes, so the two failures above are the edit and not the instrument
##   5. the builders answer what the store include's own answer: one folder for one session, and one file of it
##   6. this run's own id takes the folder the spawn proxy handed, and an id it is not -- the one it is starting -- resolves in the store
## Offline: two package copies under one temp tree, no operation of the real tooling, no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigScripts="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-scripts"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHere/session/AgentsSessionParts.decl.include" ] || rigRefuse "the parts file is missing from the package: $rigHere/session/AgentsSessionParts.decl.include"
[ -f "$rigScripts/AgentsSessionPartsMake.sh" ] || rigRefuse "the parts generator is missing from the package: $rigScripts/AgentsSessionPartsMake.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionPartsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## A package copy holding the files this check compares, and the generator beside them: one `sh-lib/session` and one `sh-scripts`.
rigPackage(){ ## folder name
	local copyRoot="$rigTmp/$1"
	mkdir -p "$copyRoot/sh-lib/session" "$copyRoot/sh-scripts"
	cp "$rigHere/session/AgentsTools.SessionStore.decl.include" "$rigHere/session/AgentsTools.SessionStore.Paths.decl.include" "$rigHere/session/AgentsSessionParts.decl.include" "$rigHere/session/AgentsSessionPartsBlocks.awk" "$copyRoot/sh-lib/session/"
	cp "$rigScripts/AgentsSessionPartsMake.sh" "$copyRoot/sh-scripts/"
	printf '%s' "$copyRoot"
}
rigCheck(){ ## package copy -- the generator's --check, its rc
	bash "$1/sh-scripts/AgentsSessionPartsMake.sh" "$1" --check > "$rigTmp/check.out" 2> "$rigTmp/check.err"
	rigCheckRc=$?
}

echo "-- 1. the file is what the generator prints --"
rigCopy="$( rigPackage same )"
bash "$rigCopy/sh-scripts/AgentsSessionPartsMake.sh" "$rigCopy" --print > "$rigTmp/printed" 2> /dev/null
rigAssert "the generator prints the package's own parts file" \
	"$( cmp -s "$rigTmp/printed" "$rigHere/session/AgentsSessionParts.decl.include" && printf same || printf differs )" "same"
rigCheck "$rigCopy"
rigAssert "and --check passes on that pair" "$rigCheckRc" "0"

echo "-- 2. the store's leaf moved alone --"
rigCopy="$( rigPackage leaf )"
LC_ALL=C sed 's|^agentsSessionStoreLeaf="\(.*\)"$|agentsSessionStoreLeaf="\1-moved"|' "$rigCopy/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include" > "$rigTmp/store.moved"
cmp -s "$rigTmp/store.moved" "$rigCopy/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include" && rigRefuse "the leaf is not where this check moves it: the Paths include names no agentsSessionStoreLeaf"
mv -f "$rigTmp/store.moved" "$rigCopy/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include"
rigCheck "$rigCopy"
rigAssert "the drift is caught: --check fails, and says the parts file is not what the store gives" \
	"$rigCheckRc:$( grep -c 'is not what the store include gives' "$rigTmp/check.err" )" "1:1"

echo "-- 3. a builder moved alone --"
rigCopy="$( rigPackage builder )"
LC_ALL=C sed 's|^AgentsToolsSessionStoreSessionFolderInto(){|AgentsSessionFolderIntoRenamed(){|' "$rigCopy/sh-lib/session/AgentsTools.SessionStore.decl.include" > "$rigTmp/store.renamed"
cmp -s "$rigTmp/store.renamed" "$rigCopy/sh-lib/session/AgentsTools.SessionStore.decl.include" && rigRefuse "the builder is not where this check renames it: the store include defines no AgentsToolsSessionStoreSessionFolderInto"
mv -f "$rigTmp/store.renamed" "$rigCopy/sh-lib/session/AgentsTools.SessionStore.decl.include"
rigCheck "$rigCopy"
rigAssert "every block is watched, not the leaf alone: --check fails" "$rigCheckRc" "1"

echo "-- 4. control: the untouched copy passes --"
rigCopy="$( rigPackage control )"
rigCheck "$rigCopy"
rigAssert "control: the same two files, untouched, pass -- so 2 and 3 fail on the edit" "$rigCheckRc" "0"

echo "-- 5. the builders answer as the store's own do --"
rigCopy="$( rigPackage answer )"
rigAnswer="$( env -i PATH="/usr/bin:/bin" bash -c '
	. "$1/sh-lib/session/AgentsSessionParts.decl.include" || exit 98
	. "$1/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include" || exit 96
	. "$1/sh-lib/session/AgentsTools.SessionStore.decl.include" || exit 97
	folder="" ; storeFolder="" ; part="" ; storePart=""
	AgentsSessionPartsFolderInto folder /ws rig-session || exit 1
	AgentsToolsSessionStoreSessionFolderInto storeFolder /ws rig-session || exit 2
	AgentsSessionPartsPartInto part /ws rig-session tokens || exit 3
	AgentsToolsSessionStoreSessionPartInto storePart /ws rig-session tokens || exit 4
	badFolder=no ; AgentsSessionPartsFolderInto badOut /ws "bad/name" || badFolder=refused
	printf "%s %s %s %s %s\n" "$folder" "$storeFolder" "$part" "$storePart" "$badFolder"
' rig "$rigCopy" 2> /dev/null )"
rigAssert "one folder and one file of it, as the store include builds them, and a name that is no bare id refused" \
	"$rigAnswer" "/ws/.local/agents/sessions/rig-session /ws/.local/agents/sessions/rig-session /ws/.local/agents/sessions/rig-session/tokens /ws/.local/agents/sessions/rig-session/tokens refused"

echo "-- 6. the id being started resolves in the store, never to the caller's own folder --"
rigCopy="$( rigPackage ownid )"
## The proxy's own state: this run is CALLERSESS01, it is starting NEXTRUN0099, and it hands its own folder down.
rigOwn="$( env -i PATH="/usr/bin:/bin" MDAT_SESSION_ID=CALLERSESS01 MDAT_SPAWN_SESSION_ID=NEXTRUN0099 MDAT_SESSION_FOLDER=/elsewhere/sessions/CALLERSESS01 bash -c '
	. "$1/sh-lib/session/AgentsSessionParts.decl.include" || exit 98
	. "$1/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include" || exit 96
	. "$1/sh-lib/session/AgentsTools.SessionStore.decl.include" || exit 97
	ownPart="" ; ownStore="" ; newPart="" ; newStore=""
	AgentsSessionPartsFolderInto ownPart /ws CALLERSESS01 || exit 1
	AgentsToolsSessionStoreSessionFolderInto ownStore /ws CALLERSESS01 || exit 2
	AgentsSessionPartsFolderInto newPart /ws NEXTRUN0099 || exit 3
	AgentsToolsSessionStoreSessionFolderInto newStore /ws NEXTRUN0099 || exit 4
	printf "%s %s %s %s\n" "$ownPart" "$ownStore" "$newPart" "$newStore"
' rig "$rigCopy" 2> /dev/null )"
rigAssert "THE ID BEING STARTED RESOLVES IN THE STORE: this run's own id takes the handed folder, the new id its own" \
	"$rigOwn" "/elsewhere/sessions/CALLERSESS01 /elsewhere/sessions/CALLERSESS01 /ws/.local/agents/sessions/NEXTRUN0099 /ws/.local/agents/sessions/NEXTRUN0099"

## The started run's own state: its two ids are one, and the folder handed down is its own.
rigSelf="$( env -i PATH="/usr/bin:/bin" MDAT_SESSION_ID=THISRUN0001 MDAT_SPAWN_SESSION_ID=THISRUN0001 MDAT_SESSION_FOLDER=/elsewhere/sessions/THISRUN0001 bash -c '
	. "$1/sh-lib/session/AgentsSessionParts.decl.include" || exit 98
	. "$1/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include" || exit 96
	. "$1/sh-lib/session/AgentsTools.SessionStore.decl.include" || exit 97
	ownPart="" ; ownStore=""
	AgentsSessionPartsFolderInto ownPart /ws THISRUN0001 || exit 1
	AgentsToolsSessionStoreSessionFolderInto ownStore /ws THISRUN0001 || exit 2
	printf "%s %s\n" "$ownPart" "$ownStore"
' rig "$rigCopy" 2> /dev/null )"
rigAssert "a run's own id keeps the handed folder, so MMDAPP pointing elsewhere does not move it" \
	"$rigSelf" "/elsewhere/sessions/THISRUN0001 /elsewhere/sessions/THISRUN0001"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION PARTS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_PARTS: OK (%d assertions, offline)\n' "$rigPassCount"
