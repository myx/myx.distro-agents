#!/usr/bin/env bash
## Behavioural check on `--product-sessions` and `--product-inbox`, run rather than read, in a rig: the sessions and the inbox items that record a scope, through the same product map and the same one awk pass as `--product-items`.
## A session records the scope lines of the board item it works on in its spawn record, an inbox item carries them in its front matter: `mdsc-select-projects`, `mdsc-project-selector`, `item-products` and the earlier `projects` and
## `products`. The products of a project are the map’s. A row is kept only where a scope is recorded, since most sessions and items name none. Held:
##   1. `--product-sessions`: a row `SESSION: <status> <session id> <products> <projects> <selector>` for each session that records a scope, once for a session of several runs; a session with no scope has no row
##   2. `--product-inbox`: a row `INBOX: <incoming|processed> <member>/<item> <products> <projects> <selector>` for each item of an inbox that records a scope, the processed ones only with `--include-processed`
##   3. the filters of `--product-items` on both: `--product`, `--contact` with `--tier`, and the two together
##   4. refused with nothing on stdout: an unknown option, a bad product id, a bad contact id, a bad tier
##   5. only a read: no file is changed
## Offline; only the rig’s own trees are written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsProductSessionsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigWs="$rigTmp/ws" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigTmp/home" "$rigData/contacts/persons" "$rigData/board/backlog" "$rigWs/source/myx/proj.one" "$rigWs/source/myx/proj.two" \
	"$rigWs/.local/agents/spawned/trk-a" "$rigWs/.local/agents/spawned/trk-b" "$rigData/inboxes/magic-coordinator/incoming" "$rigData/inboxes/magic-coordinator/processed" "$rigData/inboxes/keeper-x/incoming"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/proj.one\nDeclares: magic-team:product:farm\n' > "$rigWs/source/myx/proj.one/project.inf"
printf 'Name: myx/proj.two\nKeywords: nothing\n' > "$rigWs/source/myx/proj.two/project.inf"
rigPerson(){ ## id, tier, scope tiers
	printf -- '---\ntype: contact\ncontact-id: %s\ndisplay-name: %s\ntier: %s\nscope-tiers: %s\n---\n# %s\n' "$1" "$1" "$2" "$3" "$1" > "$rigData/contacts/persons/$1.md"
}
rigPerson ada tier-contact "farm=tier-admin"
rigPerson bob tier-contact "rmm2=tier-client"
rigRecord(){ ## tracking, spawn id, the lines of its front matter
	local recTrack="$1" recId="$2" ; shift 2
	printf '%s\n' '---' "spawn-id: $recId" "$@" 'started-at: 2026-12-24 10:00 +0200' '---' '' "# Spawn session: $recId" > "$rigWs/.local/agents/spawned/$recTrack/$recId.spawn.md"
}
rigRecord trk-a spawn-1 'session-id: sess-1' 'status: spawn-succeeded' 'mdsc-select-projects: myx/proj.one' 'item-products: camunda'
rigRecord trk-a spawn-2 'session-id: sess-1' 'status: running'
rigRecord trk-a spawn-4 'session-id: sess-2' 'status: running' 'projects: myx/proj.two' 'products: rmm2'
rigRecord trk-b spawn-3 'session-id: sess-3' 'status: running' 'spawned-by: task-none'
rigRecord trk-b spawn-5 'session-id: sess-4' 'status: spawn-succeeded' 'mdsc-project-selector: --select-all'
## The kept index of the records that carry a scope, which the spawn writes: a path a line, relative to the workspace. A scan of every record would take as long as the store is old (37 seconds for 23764 records), so the filter reads the index.
rigRecord trk-b spawn-6 'session-id: sess-5' 'status: running' 'products: farm'
rigRecord trk-b spawn-7 'session-id: sess-6' 'status: running' 'products: farm'
{ for rigIndexed in trk-a/spawn-1 trk-a/spawn-1 trk-a/spawn-4 trk-b/spawn-5 trk-b/spawn-7 ; do printf '.local/agents/spawned/%s.spawn.md\n' "$rigIndexed" ; done ; } > "$rigWs/.local/agents/session-scopes.index"
printf '.local/agents/spawned/trk-b/spawn-gone.spawn.md\n' >> "$rigWs/.local/agents/session-scopes.index"
rm -f "$rigWs/.local/agents/spawned/trk-b/spawn-7.spawn.md"
rigNote(){ ## member, state folder, file name, the lines of its front matter
	local noteMember="$1" noteState="$2" noteName="$3" ; shift 3
	printf '%s\n' '---' 'type: note' 'from: keeper-rig' "$@" '---' '# A note' > "$rigData/inboxes/$noteMember/$noteState/$noteName.md"
}
rigNote magic-coordinator incoming note-a 'item-products: farm'
rigNote magic-coordinator processed note-b 'mdsc-select-projects: myx/proj.one'
rigNote keeper-x incoming inquiry-c 'products: rmm2'
rigNote keeper-x incoming note-d 'status: free'
rigAs(){ ## words... -- one call as a clean child of the workspace: stdout in out, stderr in err
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="${rigCommon%/*}:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; "$@"' rig "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
}
rigOut(){ LC_ALL=C sort "$rigTmp/out" | LC_ALL=C tr '\t\n' ' |' ; }
rigNames(){ LC_ALL=C awk -F'\t' '{ print $2 ; }' "$rigTmp/out" | LC_ALL=C sort | tr '\n' ' ' ; }
rigSums(){ ( cd "$rigTmp" && find data ws -type f -exec cksum {} + | LC_ALL=C sort | cksum ) ; }
rigBefore="$( rigSums )"

echo "-- 1. sessions --"
rigAs bash "$rigTool" --product-sessions
rigAssert "a row for each session that records a scope, once for a session of two runs" "$rigRc $( rigOut )" "0 SESSION: running sess-2 rmm2 myx/proj.two no|SESSION: spawn-succeeded sess-1 camunda,farm myx/proj.one no|SESSION: spawn-succeeded sess-4 - - yes|"
rigAssert "a record with a scope that is not in the index has no row, and nor has an index line whose record is gone: only the index is read" "$( grep -c -E 'sess-5|sess-6|gone' "$rigTmp/out" )" "0"
rigAs bash "$rigTool" --product-sessions --product farm
rigAssert "a product: the session whose project declares it" "$rigRc $( rigNames )" "0 sess-1 "
rigAs bash "$rigTool" --product-sessions --product camunda
rigAssert "a product named by the key" "$rigRc $( rigNames )" "0 sess-1 "
rigAs bash "$rigTool" --product-sessions --contact bob
rigAssert "a contact: the sessions of the products it holds" "$rigRc $( rigNames )" "0 sess-2 "
rigAs bash "$rigTool" --product-sessions --contact ada --product farm
rigAssert "contact and product together that meet" "$rigRc $( rigNames )" "0 sess-1 "
rigAs bash "$rigTool" --product-sessions --contact ada --product rmm2
rigAssert "contact and product together that do not meet" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "0 0"

mv "$rigWs/.local/agents/session-scopes.index" "$rigTmp/index.away"
rigAs bash "$rigTool" --product-sessions
rigAssert "with no index there is no row, and no error: sessions started before the index kept no scope" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "0 0 0"
mv "$rigTmp/index.away" "$rigWs/.local/agents/session-scopes.index"

echo "-- 2. the inbox --"
rigAs bash "$rigTool" --product-inbox
rigAssert "a row for each incoming item that records a scope, with its member" "$rigRc $( rigOut )" "0 INBOX: incoming keeper-x/inquiry-c rmm2 - no|INBOX: incoming magic-coordinator/note-a farm - no|"
rigAs bash "$rigTool" --product-inbox --include-processed
rigAssert "with --include-processed the processed ones too" "$rigRc $( rigOut )" "0 INBOX: incoming keeper-x/inquiry-c rmm2 - no|INBOX: incoming magic-coordinator/note-a farm - no|INBOX: processed magic-coordinator/note-b farm myx/proj.one no|"
rigAs bash "$rigTool" --product-inbox --product rmm2
rigAssert "a product" "$rigRc $( rigNames )" "0 keeper-x/inquiry-c "
rigAs bash "$rigTool" --product-inbox --contact ada
rigAssert "a contact" "$rigRc $( rigNames )" "0 magic-coordinator/note-a "

echo "-- 3b. the map from stdin --"
rigAs bash "$rigTool" --product-sessions --contact bob
rigPlain="$rigRc $( rigOut )"
rigAs bash -c 'bash "$1" --product-map | bash "$1" --product-sessions --map-from-stdin --contact bob' rig "$rigTool"
rigAssert "--map-from-stdin with the rows of --product-map gives the same rows" "$rigRc $( rigOut )" "$rigPlain"
rigAs bash -c 'bash "$1" --product-map | sed "s/farm/barn/g" | bash "$1" --product-sessions --map-from-stdin' rig "$rigTool"
rigAssert "a map from stdin that names another product changes the rows: none is built" "$rigRc $( rigOut )" "0 SESSION: running sess-2 rmm2 myx/proj.two no|SESSION: spawn-succeeded sess-1 barn,camunda myx/proj.one no|SESSION: spawn-succeeded sess-4 - - yes|"
rigAs bash "$rigTool" --product-inbox --map-from-stdin
rigAssert "--map-from-stdin is not for the inbox: refused" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "1 0"

echo "-- 4. refused --"
for rigVerb in --product-sessions --product-inbox ; do
	for rigBad in '--bogus' '--contact Bad_Id' '--contact ada --tier admin' '--product Bad_Id' '--contact' ; do
		rigAs bash "$rigTool" $rigVerb $rigBad
		rigAssert "refused: $rigVerb $rigBad" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' ) $( grep -c 'ERROR' "$rigTmp/err" )" "1 0 1"
	done
done
rigAs bash "$rigTool" --product-sessions --include-processed
rigAssert "--include-processed is the inbox’s: refused for sessions" "$rigRc $( wc -c < "$rigTmp/out" | tr -d ' ' )" "1 0"

echo "-- 5. only a read --"
rigAssert "no file was made, changed or removed" "$( rigSums )" "$rigBefore"

echo
echo "PASS=$rigPasses FAIL=$rigFails"
[ "$rigFails" = 0 ]
