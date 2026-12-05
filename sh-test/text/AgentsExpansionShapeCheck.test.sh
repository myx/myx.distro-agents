#!/usr/bin/env bash
## Behavioural check on the shape of a variable expansion: a dollar sign as the first character inside an expansion's
## braces. That is no shell at all, and bash answers `bad substitution` at run time, where `bash -n` reports the file
## clean. So a lane reaches an apply and dies between its base snapshot and its list write, leaving nothing behind.
## It reads every `*.sh` and `*.include` of the tree, tolerates the escaped cases a fixture needs, and is proved able
## to fail on a rig tree first. Offline: its own rig.
set -u

rigTree="$( cd "${BASH_SOURCE%/*}/../.." && pwd -P )"
[ -n "${MMDAPP:-}" ] || { echo "⛔ ERROR: MMDAPP is not set, so this rig has no place to live" >&2 ; exit 1 ; }
[ -d "$rigTree/sh-lib" ] || { echo "⛔ ERROR: the tree is not beside this check: $rigTree -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigTree/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsExpansionShapeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

## The shape is built from two pieces, so this file carries no hit of its own: a check that reads itself would make
## every scan of the tree red for the pattern it searches with.
rigBadMark='${'"\$"

## The scan: <root> -> a `file:line` for each line of a shell file carrying the shape. A line whose dollar is escaped
## reaches the shell as text and is no hit: the probe fixture of sh-test/config builds such a line on purpose.
## The walk is `find -L`, because BSD grep -r in a tree whose folders are symlinks enters none of them and prints
## exactly what a clean tree prints. `grep -H` keeps the file name on a batch of one.
rigScan(){ ## root
	find -L "$1" -type f \( -name '*.sh' -o -name '*.include' \) -exec env LC_ALL=C grep -nHF -- "$rigBadMark" {} + \
		| LC_ALL=C grep -vF -- "\\$rigBadMark"
	: true
}

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}

## The rig: one file of each shape the scan must tell apart, so a silence is a measurement and never a broken pattern.
rigRig="$rigTmp/rig"
mkdir -p "$rigRig" || exit 1
printf 'dMember="%sdSkillsetPath##*/}"\n' "$rigBadMark" > "$rigRig/bad.include" || exit 1
printf 'dMember="${dSkillsetPath##*/}"\n' > "$rigRig/good.trim.include" || exit 1
printf 'dMember="$( basename "$dSkillsetPath" )"\n' > "$rigRig/good.command.include" || exit 1
printf 'eval "rigUser=\\%sdSkillsetPath:-}"\n' "$rigBadMark" > "$rigRig/good.escaped.include" || exit 1
printf 'dMember="%sdSkillsetPath##*/}"\n' "$rigBadMark" > "$rigRig/bad.notread.txt" || exit 1

rigHits="$( rigScan "$rigRig" )"
## A count is awk's, never grep -c: grep exits 1 at a zero, which under set -e ends the check at its cleanest case.
rigCount(){ printf '%s\n' "$1" | WANT_TEXT="$2" LC_ALL=C awk 'index( $0, ENVIRON["WANT_TEXT"] ) { hitCount++ } END { print hitCount + 0 }' ; }

rigAssert "an expansion with a dollar sign inside its braces is one hit" \
	"$( rigCount "$rigHits" 'bad.include' )" "1"
rigAssert "the same value by trimming alone is no hit" \
	"$( rigCount "$rigHits" 'good.trim.include' )" "0"
rigAssert "the same value from a command substitution is no hit" \
	"$( rigCount "$rigHits" 'good.command.include' )" "0"
rigAssert "an escaped dollar reaches the shell as text, and is no hit" \
	"$( rigCount "$rigHits" 'good.escaped.include' )" "0"
rigAssert "a file of another suffix is not read" \
	"$( rigCount "$rigHits" 'bad.notread.txt' )" "0"

## The shell's own answer: the shape is no shell at all, and the plain form is. The scan's silence therefore rests on
## the same distinction bash makes, and not on the pattern alone.
printf 'x=/a/b/c\ndMember="%sx%%/*}"\n' "$rigBadMark" > "$rigTmp/bare.sh" || exit 1
printf 'x=/a/b/c\ndMember="${x%%/*}"\nprintf "%%s\\n" "$dMember"\n' > "$rigTmp/plain.sh" || exit 1
rigAssert "bash refuses the shape at run time" \
	"$( "$BASH" "$rigTmp/bare.sh" 2>&1 | WANT_TEXT='bad substitution' LC_ALL=C awk 'index( $0, ENVIRON["WANT_TEXT"] ) { hitCount++ } END { print hitCount + 0 }' )" "1"
rigAssert "bash runs the plain form, and gives the trimmed value" \
	"$( "$BASH" "$rigTmp/plain.sh" 2>&1 )" "/a/b"
rigAssert "bash -n reports the shape clean, which is why this check exists" \
	"$( "$BASH" -n "$rigTmp/bare.sh" > /dev/null 2>&1 ; echo $? )" "0"

## The tree this check came with: the files a writer edits, never a copy installed elsewhere.
rigTreeHits="$( rigScan "$rigTree" )"
if [ -n "$rigTreeHits" ] ; then
	printf '%s\n' "$rigTreeHits" | LC_ALL=C sed 's/^/        /' >&2
fi
rigAssert "the tree beside this check carries no expansion with a dollar sign inside its braces" \
	"$( printf '%s\n' "$rigTreeHits" | LC_ALL=C awk 'NF { hitCount++ } END { print hitCount + 0 }' )" "0"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ EXPANSION SHAPE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'EXPANSION_SHAPE: OK (%d assertions, offline)\n' "$rigPasses"
