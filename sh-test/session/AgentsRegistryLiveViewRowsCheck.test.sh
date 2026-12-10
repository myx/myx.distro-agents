#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the live form of the spawned-sessions render (AgentsToolsRegistryRenderSpawnedSessions, its fourth argument `live`):
## every row it prints is the measured thirteen columns its consumers read, live twelfth and state thirteenth, and it prints one row for each
## record of a session the live list names. The retention prune reads the thirteenth column, and the housekeeping pass reads the twelfth and the
## thirteenth, so a row of any other shape reaches neither of them.
## Held here, on a rig store of this check's own:
##   1. CONTROL: the plain view measures both records the rig wrote, thirteen columns each.
##   2. the live form prints one row, for the one session the live list names.
##   3. that row carries thirteen columns, its twelfth a live word and its thirteenth a state word.
##   4. the record of the session the live list does not name is in no row the live form prints.
## Red before the change: the live form printed no data row at all. Its fallback split the record lister's line on a tab and kept only a row whose
## kind word was `own`, which that lister stopped printing, and the rows it did print carried seventeen stored columns, which no consumer reads.
## Offline: the rig's own store, removed at its end; no store of this machine is read.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-lib/session/AgentsTools.RegistrySpawnedSessions.include" ] || rigRefuse "the render this check holds is not in the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || rigRefuse "the rig's store owner is missing from the package"
rigTmp="$( rigTempDir AgentsRegistryLiveViewRowsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/temp" "$rigTmp/bin" "$rigHome" "$rigData" || exit 1
rigHost="$( hostname -s 2> /dev/null )" ; [ -n "$rigHost" ] || rigHost="unknown"
rigBoardStates "$rigData" pending || rigRefuse "the board's pending folder could not be made"

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

## One settled run record of the rig's store, written whole by the store's own writer.
rigRecord(){ ## run
	printf -- '---\nspawn-id: %s\nsession-id: %s\nparent-spawn-id: none\nhost: %s\nworkspace: rigws\nowner: keeper-rig\nstatus: spawn-succeeded\nstarted-at: 2026-12-01 09:00 +0200\nresolved-at: 2026-12-01 09:30 +0200\n---\n\n# Spawn session: %s\n' \
		"$1" "$1" "$rigHost" "$1" | rigOwnerStore AgentsSpawnRecordWrite "$1"
}
## The live list, and the pid file of each session's control thread, as that thread writes them: one line per session in the list, and the
## pid of a process that lives while the check does.
rigLiveList(){ ## session id...
	: > "$rigWs/.local/agents/live-sessions" || return 1
	local liveOne
	for liveOne in "$@" ; do
		mkdir -p "$rigWs/.local/agents/sessions/$liveOne/control" || return 1
		printf '%s\n' "$$" > "$rigWs/.local/agents/sessions/$liveOne/control/pid" || return 1
		printf '%s\n' "$liveOne" >> "$rigWs/.local/agents/live-sessions" || return 1
	done
}
## One render of the view, in a shell of its own, as a pass of the tooling makes it.
rigRender(){ ## the render's own arguments
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.include" || exit 3 ; AgentsToolsRegistryRenderSpawnedSessions "$@"' rig-render "$@" ) 2> /dev/null < /dev/null
}
## The data rows of a render's text, the heading, the notes and the prose left out: what a consumer of the view reads.
rigDataRows(){ ## render text
	printf '%s\n' "$1" | LC_ALL=C awk '/^## / || /^registry: / || /^this-host: / || /^this-workspace: / || /^columns: / || /^live and state: / || /^Compare these rows/ || NF == 0 { next ; } { print ; }'
}

echo "-- 1. control: the plain view measures both records the rig wrote --"
rigRecord run-live || rigRefuse "the record of the live session could not be written"
rigRecord run-quiet || rigRefuse "the record of the session off the live list could not be written"
rigLiveList run-live || rigRefuse "the live list of the rig could not be written"
rigPlain="$( rigRender agents "" "" )" || rigRefuse "the plain view of the rig could not be rendered"
rigAssert "the plain view prints a row for each record of the rig's store" "$( rigDataRows "$rigPlain" | LC_ALL=C awk 'END { printf "%d\n", NR ; }' )" "2"
rigAssert "and every row of it carries the thirteen columns a consumer reads" "$( rigDataRows "$rigPlain" | LC_ALL=C awk '$0 != "" { print NF ; }' | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" "13 "

echo "-- 2. the live form prints a row for the session the live list names --"
rigLive="$( rigRender agents "" "" live )" || rigRefuse "the live form of the rig could not be rendered"
rigAssert "the live form prints one data row, for the session the live list names" "$( rigDataRows "$rigLive" | LC_ALL=C awk 'END { printf "%d\n", NR ; }' )" "1"
rigAssert "and it names that session's run" "$( rigDataRows "$rigLive" | LC_ALL=C awk '{ print $8 ; }' )" "run-live"

echo "-- 3. that row is the measured thirteen columns, not the stored seventeen --"
rigAssert "the live row carries thirteen columns" "$( rigDataRows "$rigLive" | LC_ALL=C awk 'NF { print NF ; }' | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" "13 "
rigAssert "its twelfth column answers a live word and its thirteenth a state word" \
	"$( rigDataRows "$rigLive" | LC_ALL=C awk '$12 ~ /^(running|gone|remote|unknown)$/ && $13 ~ /^(thinking|tool|waiting|idling|busy|paused|parked|failed|finished|unclosed|starting)$/ { print "shaped" ; }' )" "shaped"
rigAssert "a settled run reads finished there, as the prune reads it" "$( rigDataRows "$rigLive" | LC_ALL=C awk '{ print $13 ; }' )" "finished"

echo "-- 4. the session the live list does not name is in no live row --"
rigAssert "the record of the session off the live list is named by no live row" "$( rigDataRows "$rigLive" | LC_ALL=C awk '{ print $8 ; }' | LC_ALL=C grep -c -x -e run-quiet || : )" "0"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ REGISTRY LIVE VIEW ROWS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'REGISTRY_LIVE_VIEW_ROWS: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
