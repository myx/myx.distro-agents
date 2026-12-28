#!/usr/bin/env bash
## Behavioural check on AgentsToolsDutyNote: a file's own text is kept however often the note is ensured, with and without a
## heading of its own. Offline: two files under one temp tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyNoteKeepsTextCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.DutyNote.decl.include" || rigRefuse "the duty note writer is not at this origin"

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

printf 'PLAIN OWN LINE\nSECOND OWN LINE\n' > "$rigTmp/plain.md"
printf '## A sub heading only\n\nSUB OWN LINE\n' > "$rigTmp/sub.md"
for rigName in plain sub ; do
	rigOwn="$( < "$rigTmp/$rigName.md" )"
	rigAssert "$rigName: the first run writes the note" "$( AgentsToolsDutyNote "$rigTmp/$rigName.md" )" CHANGED
	rigAssert "$rigName: a second run changes nothing" "$( AgentsToolsDutyNote "$rigTmp/$rigName.md" )" UNCHANGED
	rigAssert "$rigName: the file still ends with its own text" "$( [[ "$( < "$rigTmp/$rigName.md" )" == *"$rigOwn" ]] && printf yes || printf no )" yes
	rigAssert "$rigName: one note heading" "$( grep -c -x '# Magic-Team duty note' "$rigTmp/$rigName.md" )" 1
done

## an outdated note with `##` sections of the file's own ahead of the next `# ` heading
printf '# Magic-Team duty note\nold text\n\n## Own conventions\n- one OWN LINE\n\n# Real next heading\nkeep this tail\n' > "$rigTmp/old.md"
rigAssert "outdated: the note is rewritten" "$( AgentsToolsDutyNote "$rigTmp/old.md" )" CHANGED
rigAssert "outdated: the file's own section is kept" "$( grep -c -x -e '## Own conventions' -e '- one OWN LINE' -e '# Real next heading' -e 'keep this tail' "$rigTmp/old.md" )" 4
rigAssert "outdated: the old text is gone" "$( grep -c -x 'old text' "$rigTmp/old.md" )" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ DUTY NOTE KEEPS TEXT CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  sh-lib/config/AgentsDutyNoteEnsure.awk -- never the assertion" >&2
	exit 1
fi
printf 'DUTY_NOTE_KEEPS_TEXT: OK (%d assertions, offline)\n' "$rigPass"
