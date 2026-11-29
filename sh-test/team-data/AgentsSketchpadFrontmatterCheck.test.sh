#!/usr/bin/env bash
## Check of the frontmatter rule: every document of the workspace's todo-sketchpad opens with frontmatter that holds a `type`. Each
## file without it is named. A control of a file with no frontmatter is fed first, so a clean result is a result. Read-only.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPad="${MDAT_SKETCHPAD_ROOT:-$MMDAPP/source/myx/todo-sketchpad}"
[ -d "$rigPad" ] || { echo "SKETCHPAD_FRONTMATTER: OK (no todo-sketchpad in this workspace, nothing to read)" ; exit 0 ; }
rigScan='
	FNR == 1 { if ( seen != "" && !typed ) { print seen ; } ; seen = FILENAME ; typed = 0 ; inHead = ( $0 == "---" ) ; next ; }
	inHead && $0 == "---" { inHead = 0 ; next ; }
	inHead && /^type: [a-z]/ { typed = 1 ; }
	END { if ( seen != "" && !typed ) { print seen ; } ; }
'
rigControl="$( printf '# no frontmatter\n' | LC_ALL=C awk "$rigScan" )"
[ -n "$rigControl" ] || { echo "⛔ ERROR: the scan does not see its control -- refusing to report a result" >&2 ; exit 1 ; }
rigFound="$( find "$rigPad" -type f -name '*.md' -exec awk "$rigScan" {} + 2> /dev/null )"
if [ -n "$rigFound" ] ; then
	printf '%s\n' "$rigFound" | sed "s#^$rigPad/##"
	echo "⛔ SKETCHPAD FRONTMATTER CHECK FAILED: $( printf '%s\n' "$rigFound" | LC_ALL=C awk 'END { print NR ; }' ) document(s) with no frontmatter type" >&2
	exit 1
fi
echo "SKETCHPAD_FRONTMATTER: OK (control seen, every todo-sketchpad document read)"
