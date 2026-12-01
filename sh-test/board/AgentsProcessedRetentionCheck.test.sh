#!/usr/bin/env bash
## Behavioural check: a processed item is deleted only when it is past the retention days AND no live item, incoming item or vault item
## names it -- the sketch's "move, then delete the unreferenced". A referenced item of any age is kept, and the deletions of a store take
## one rm, not one an item. The items are written by the board's and the inbox's owners. Offline.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
prRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subject by its function's name, wherever its include stands.
prInclude="$( LC_ALL=C grep -l '^AgentsToolsProcessedRetentionRun()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$prInclude" ] || prRefuse "no include of the package defines AgentsToolsProcessedRetentionRun"
prRoot="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsProcessedRetentionCheck.XXXXXX" )" || exit 1
trap 'rm -rf -- "$prRoot" 2> /dev/null || :' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || prRefuse "the owner-writes fixture is missing from the package"
rigWs="$prRoot/ws" ; rigData="$prRoot/data" ; rigHome="$prRoot/home" ; rigAs=magic-tester
## The members the owners act for stand in the rig's skillset, and each owner's own account of a write is kept for a refusal to show.
rigSkills="$prRoot/skills" ; rigOwnerLog="$prRoot/owner.log"
mkdir -p "$rigWs/.local/agents" "$rigData" "$rigHome" "$rigSkills/magic-tester" "$prRoot/shim" || prRefuse "the rig folders could not be made"
rigOwnerBoardReady || prRefuse "the board could not be made ready"
prItem(){ ## state, item, type: one board item, written by the board's owner
	printf -- '---\ntype: %s\n---\n%s' "$3" "${4:-}" | rigOwnerBoardPut "$1" "$2" || prRefuse "the board item $2 could not be written"
}
prItem pending live-item.md task $'\nreferences task-20261101T0000Z-referenced-old.md, and verbatim-record-20261101T0000Z-said-old.md.\n'
prItem processed task-20261101T0000Z-referenced-old.md task
prItem processed verbatim-record-20261101T0000Z-said-old.md verbatim-record
## An item waiting in the backlog is live too: what it names is kept.
prItem backlog backlog-item.md task $'\nreferences task-20261101T0000Z-backlog-referenced-old.md\n'
prItem processed task-20261101T0000Z-backlog-referenced-old.md task
prItem processed task-20261101T0000Z-unreferenced-old.md task
prItem processed task-20261102T0000Z-unreferenced-old.md task
prItem processed task-20261125T0000Z-unreferenced-new.md task
printf -- '---\ntype: note\n---\n' | rigOwnerInboxPutHandled magic-tester note-20261101T0000Z-unreferenced-old.md '2026-11-01 00:00 +0000' || prRefuse "the inbox item could not be written: $( tail -3 "$rigOwnerLog" 2> /dev/null )"
prProcessed="$rigData/board/processed"
prInbox="$( find "$rigData" -type f -name 'note-20261101T0000Z-unreferenced-old.md' 2> /dev/null )"
[ -f "$prProcessed/task-20261101T0000Z-unreferenced-old.md" ] && [ -f "$prInbox" ] || prRefuse "the owners did not leave the items where the retention reads them"
touch -t 202610010000 "$prProcessed/verbatim-record-20261101T0000Z-said-old.md" "$prProcessed/task-20261101T0000Z-backlog-referenced-old.md" "$prProcessed/task-20261101T0000Z-referenced-old.md" "$prProcessed/task-20261101T0000Z-unreferenced-old.md" "$prProcessed/task-20261102T0000Z-unreferenced-old.md" "$prInbox"
## The new item keeps the time it was written, so it stays inside the retention days whatever day the check runs.
## A shim before rm on PATH notes each start, so the removals of a store are counted.
prReal="$( command -v rm )" || prRefuse "no rm on PATH"
printf '#!/bin/sh\nprintf "%%s\\n" rm >> "%s"\nexec "%s" "$@"\n' "$prRoot/rm.log" "$prReal" > "$prRoot/shim/rm" && chmod +x "$prRoot/shim/rm" || prRefuse "the rm shim could not be written"
: > "$prRoot/rm.log"
prOut="$( PATH="$prRoot/shim:$PATH" MDAT_DATA_ROOT="$rigData" MDAT_PROCESSED_RETENTION_DAYS=30 MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$1" || exit 9 ; AgentsToolsProcessedRetentionRun' rig "$prInclude" )" || prRefuse "the retention could not be loaded or run"
prPasses=0 prFails=0
prAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; prPasses=$(( prPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; prFails=$(( prFails + 1 )) ; fi
}
prAssert "the old unreferenced board items are deleted" "$( [ -e "$prProcessed/task-20261101T0000Z-unreferenced-old.md" ] || [ -e "$prProcessed/task-20261102T0000Z-unreferenced-old.md" ] && echo kept || echo deleted )" "deleted"
prAssert "the old unreferenced inbox item is deleted" "$( [ -e "$prInbox" ] && echo kept || echo deleted )" "deleted"
prAssert "the referenced old item is kept" "$( [ -e "$prProcessed/task-20261101T0000Z-referenced-old.md" ] && echo kept || echo deleted )" "kept"
[ -e "$prProcessed/task-20261101T0000Z-referenced-old.md" ] || find "$rigData/board" -type f -name '*.md' 2> /dev/null | LC_ALL=C sed "s|^$rigData/|        live board: |"
prAssert "and one named by a stem of several words, with a full stop after it" "$( [ -e "$prProcessed/verbatim-record-20261101T0000Z-said-old.md" ] && echo kept || echo deleted )" "kept"
prAssert "and so is the old item a backlog item names" "$( [ -e "$prProcessed/task-20261101T0000Z-backlog-referenced-old.md" ] && echo kept || echo deleted )" "kept"
prAssert "the new unreferenced item is kept" "$( [ -e "$prProcessed/task-20261125T0000Z-unreferenced-new.md" ] && echo kept || echo deleted )" "kept"
prAssert "one line says what it removed" "$( printf '%s\n' "$prOut" | LC_ALL=C awk '/removed 3 unreferenced item/ { seen++ ; } END { print seen + 0 ; }' )" "1"
prAssert "the deletions of each store take one rm, two stores here" "$( LC_ALL=C awk 'END { print NR ; }' "$prRoot/rm.log" )" "2"
if [ "$prFails" -ne 0 ] ; then
	echo "⛔ PROCESSED RETENTION CHECK FAILED: $prFails of $(( prPasses + prFails )) assertion(s)" >&2 ; exit 1
fi
echo "PROCESSED_RETENTION: OK ($prPasses assertions, offline)"
