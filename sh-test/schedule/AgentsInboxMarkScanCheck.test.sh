#!/usr/bin/env bash
## Behavioural check on AgentsInboxMarkScan.awk: one pass over many inbox files answers `<file>\t<mark>` exactly as one awk a file
## did, so the schedule's important-and-emergency step reads the whole incoming in one process. Offline.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
scanAwk="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/inbox/AgentsInboxMarkScan.awk"
oneAwk="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsBoardItemFrontmatterPrint.awk"
[ -f "$scanAwk" ] && [ -f "$oneAwk" ] || { echo "⛔ ERROR: the awk scripts are not at the origin" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
scanTmp="$( rigTempDir AgentsInboxMarkScanCheck )" || exit 1
scanTmp="$( cd "$scanTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$scanTmp"' EXIT
printf -- '---\nmark: important\ntype: note\n---\nbody\n' > "$scanTmp/note-a.md"
printf -- '---\nmark: emergency\n---\n' > "$scanTmp/note-b.md"
printf -- '---\ntype: note\n---\n' > "$scanTmp/note-c.md"
printf -- '---\nmark: urgent\n' > "$scanTmp/note-d-no-close.md"
scanPasses=0 scanFails=0
scanAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; scanPasses=$(( scanPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; scanFails=$(( scanFails + 1 )) ; fi
}
scanBatch="$( LC_ALL=C awk -f "$scanAwk" "$scanTmp"/*.md 2> /dev/null )"
scanOne=""
for scanFile in "$scanTmp"/*.md ; do
	scanMark="$( LC_ALL=C awk -f "$oneAwk" "$scanFile" 2> /dev/null | sed -n 's/^mark: //p' | tail -n 1 )"
	[ -z "$scanMark" ] || scanOne="$scanOne$scanFile	$scanMark
"
done
scanMismatch=0
for scanFile in "$scanTmp"/*.md ; do
	batchMark="$( printf '%s\n' "$scanBatch" | awk -F'\t' -v wantFile="$scanFile" '$1 == wantFile { print $2 ; }' )"
	oneMark="$( printf '%s' "$scanOne" | awk -F'\t' -v wantFile="$scanFile" '$1 == wantFile { print $2 ; }' )"
	[ "$batchMark" = "$oneMark" ] || scanMismatch=$(( scanMismatch + 1 ))
done
scanAssert "the one pass answers each file exactly as one awk a file answered" "$scanMismatch" "0"
scanAssert "a file with no mark answers nothing" "$( printf '%s\n' "$scanBatch" | grep -c 'note-c.md' )" "0"
scanAssert "three marked files are found, a malformed last line included" "$( printf '%s\n' "$scanBatch" | grep -c 'mark:' )" "0"
scanAssert "the marked count is three" "$( printf '%s\n' "$scanBatch" | grep -c $'\t' )" "3"
if [ "$scanFails" -ne 0 ] ; then
	echo "⛔ INBOX MARK SCAN CHECK FAILED: $scanFails of $(( scanPasses + scanFails )) assertion(s)" >&2 ; exit 1
fi
echo "INBOX_MARK_SCAN: OK ($scanPasses assertions, offline)"
