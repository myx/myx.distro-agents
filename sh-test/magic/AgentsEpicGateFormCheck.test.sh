#!/usr/bin/env bash
## Behavioural check on `AgentDispatcherTools.fn.sh --epic-gate`: the printed gate is the epic-gate
## template's skeleton filled, every slot takes its value, and an empty optional group takes its label too.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/AgentDispatcherTools.fn.sh"
rigTemplate="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/templates/epic-gate.document.format.md"
[ -f "$rigTool" ] && [ -f "$rigTemplate" ] || { echo "⛔ ERROR: the dispatcher or the epic-gate template is not at the origin" >&2 ; exit 1 ; }
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/epic-gate-form-check.XXXXXX" )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
printf '%s\n' 'S1: a file line 12 -- the statement' > "$rigTmp/statements"
printf '%s\n' 'AgentsEpicGateFormCheck red then green' > "$rigTmp/tests"
printf '%s\n' 'a ruling' > "$rigTmp/rulings"
printf '%s\n' 'a case left undone' > "$rigTmp/undone"
rigErrors=0 rigFails=0
rigAssert(){ if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigErrors=$(( rigErrors + 1 )) ; fi ; }
rigCall(){ env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigTmp" MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$MDLT_ORIGIN/myx/myx.distro-agents/skillset/magic-team" bash "$rigTool" "$@" ; }

rigCall --epic-gate --feature demo-feature --diff-path /tmp/diff.patch --statements-file "$rigTmp/statements" --tests-file "$rigTmp/tests" --rulings-file "$rigTmp/rulings" --left-undone-file "$rigTmp/undone" > "$rigTmp/full.out" 2> "$rigTmp/full.err"
rigAssert "the gate is printed, rc 0" "$?" 0
rigAssert "the heading and diff path slots are filled" "$( sed -n '1p;3p' "$rigTmp/full.out" | tr '\n' '|' )" "gate: demo-feature|diff path: /tmp/diff.patch|"
rigAssert "the statements and tests slots carry their files' text" "$( grep -c -x -F 'S1: a file line 12 -- the statement' "$rigTmp/full.out" ):$( grep -c -x -F 'AgentsEpicGateFormCheck red then green' "$rigTmp/full.out" )" "1:1"
rigAssert "both optional groups carry their labels and lines when given" "$( grep -c -x -F 'the coordinator must rule:' "$rigTmp/full.out" ):$( grep -c -x -F 'economy and script-writes cases left undone:' "$rigTmp/full.out" ):$( grep -c -x -F 'a ruling' "$rigTmp/full.out" ):$( grep -c -x -F 'a case left undone' "$rigTmp/full.out" )" "1:1:1:1"
rigAssert "no template placeholder is left" "$( grep -c '{{' "$rigTmp/full.out" )" 0
rigCall --epic-gate --feature demo-feature --diff-path /tmp/diff.patch --statements-file "$rigTmp/statements" --tests-file "$rigTmp/tests" > "$rigTmp/none.out" 2> "$rigTmp/none.err"
rigAssert "an empty optional group leaves out its label and lines together" "$( grep -c -e 'the coordinator must rule' -e 'economy and script-writes cases left undone' "$rigTmp/none.out" )" 0
if [ "$rigErrors" -ne 0 ] ; then echo "⛔ EPIC GATE FORM CHECK FAILED: $rigErrors assertion(s)" >&2 ; exit 1 ; fi
printf 'EPIC_GATE_FORM: OK (6 assertions, offline)\n'
