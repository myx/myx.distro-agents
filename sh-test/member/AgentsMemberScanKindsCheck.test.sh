#!/usr/bin/env bash
## Behavioural check on the member-work-session scan's inbox kinds: a routine's frontmatter line chooses which kinds of
## its member's inbox reach the dispatch (`input-scan-def: member-work-session --inbox-kinds note`), and the scan pulls
## those kinds alone. Held, against a scratch team data store:
##   1. with no --inbox-kinds the scan lists the note, the inquiry and the reflection, as before
##   2. --inbox-kinds note lists the note, and neither the inquiry nor the reflection
##   3. --inbox-kinds note,inquiry lists those two, and not the reflection
##   4. a kind that is none of note, inquiry, reflection and other is refused, with a non-zero exit
## Offline: one mktemp tree, every call through one `env -i` whose child refuses to run outside it; no remote.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMemberScanKindsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigSkills="$rigTmp/skills"
mkdir -p "$rigTmp/ws/.local" "$rigTmp/home" "$rigSkills/rig-member" "$rigSkills/magic-coordinator" "$rigData" || rigRefuse "could not create the scratch team data store"
printf 'rig\n' > "$rigSkills/rig-member/rig-member.basic.md"
printf 'rig\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHolds(){ ## file, fixed text
	LC_ALL=C grep -q -F -- "$2" "$1" 2> /dev/null && printf yes || printf no
}
rigOp(){ ## result file, op and arguments... -- one team op, guarded; rc into <result>.rc
	local opOut="$1" ; shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="/usr/bin:/bin" MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_WAIT_REMIND=off RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$opOut" 2>&1 < /dev/null
	printf '%s' "$?" > "$opOut.rc"
}

## One item of each kind, written by the inbox's own writers.
printf -- '---\ntype: note\n---\n\n# RIG-NOTE-TEXT\n' > "$rigTmp/note.md"
printf -- '---\ntype: inquiry\n---\n\n# RIG-INQUIRY-TEXT\n' > "$rigTmp/inquiry.md"
printf -- '---\ntype: reflection\n---\n\n# RIG-REFLECTION-TEXT\n' > "$rigTmp/reflection.md"
rigOp "$rigTmp/w1" --upsert-inbox-note --team-member rig-member note-20261203T1200Z-rig.md --from-member rig-member --from-file "$rigTmp/note.md"
rigOp "$rigTmp/w2" --upsert-inbox-inquiry rig-member inquiry-20261203T1200Z-rig.md --from-member magic-coordinator --from-file "$rigTmp/inquiry.md"
rigOp "$rigTmp/w3" --upsert-inbox-reflection --team-member rig-member reflection-20261203T1200Z-rig.md --from-member rig-member --from-file "$rigTmp/reflection.md"
[ "$( cat "$rigTmp/w1.rc" ):$( cat "$rigTmp/w2.rc" ):$( cat "$rigTmp/w3.rc" )" = "0:0:0" ] || rigRefuse "the rig items could not be written: $( cat "$rigTmp/w1" "$rigTmp/w2" "$rigTmp/w3" | head -5 )"

echo "-- 1. no --inbox-kinds: every kind, as before --"
rigOp "$rigTmp/s1" --intern-op-member-work-session-input-scan rig-member
rigAssert "the scan succeeds"                                   "$( cat "$rigTmp/s1.rc" )" 0
rigAssert "it lists the note, the inquiry and the reflection"   "$( rigHolds "$rigTmp/s1" note-20261203T1200Z-rig.md ):$( rigHolds "$rigTmp/s1" inquiry-20261203T1200Z-rig.md ):$( rigHolds "$rigTmp/s1" reflection-20261203T1200Z-rig.md )" "yes:yes:yes"

echo "-- 2. --inbox-kinds note: the note alone --"
rigOp "$rigTmp/s2" --intern-op-member-work-session-input-scan rig-member --inbox-kinds note
rigAssert "the scan succeeds"                                   "$( cat "$rigTmp/s2.rc" )" 0
rigAssert "it lists the note, and not the inquiry or the reflection" "$( rigHolds "$rigTmp/s2" note-20261203T1200Z-rig.md ):$( rigHolds "$rigTmp/s2" inquiry-20261203T1200Z-rig.md ):$( rigHolds "$rigTmp/s2" reflection-20261203T1200Z-rig.md )" "yes:no:no"

echo "-- 3. --inbox-kinds note,inquiry: those two --"
rigOp "$rigTmp/s3" --intern-op-member-work-session-input-scan rig-member --inbox-kinds note,inquiry
rigAssert "it lists the note and the inquiry, and not the reflection" "$( rigHolds "$rigTmp/s3" note-20261203T1200Z-rig.md ):$( rigHolds "$rigTmp/s3" inquiry-20261203T1200Z-rig.md ):$( rigHolds "$rigTmp/s3" reflection-20261203T1200Z-rig.md )" "yes:yes:no"

echo "-- 4. an unknown kind is refused --"
rigOp "$rigTmp/s4" --intern-op-member-work-session-input-scan rig-member --inbox-kinds notes
rigAssert "a kind outside the four is refused, non-zero"        "$( [ "$( cat "$rigTmp/s4.rc" )" -ne 0 ] && printf non-zero || printf 0 )" non-zero

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MEMBER SCAN KINDS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MEMBER_SCAN_KINDS: OK (%d assertions, offline)\n' "$rigPassCount"
