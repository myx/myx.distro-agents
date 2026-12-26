#!/usr/bin/env awk
# Fills the skeleton block of sh-lib/templates/epic-gate.document.format.md from GATE_* environment
# words; the parent fills the template's skeleton, nothing outside it is printed.
function ttSlot( name ) {
	if ( name == "feature-id" ) return ENVIRON["GATE_FEATURE_ID"]
	if ( name == "diff-path" ) return ENVIRON["GATE_DIFF_PATH"]
	if ( name == "statements" ) return ENVIRON["GATE_STATEMENTS"]
	if ( name == "tests" ) return ENVIRON["GATE_TESTS"]
	if ( name == "rulings" ) return ENVIRON["GATE_RULINGS"]
	if ( name == "left-undone" ) return ENVIRON["GATE_LEFT_UNDONE"]
	return ""
}
$0 == "# Skeleton" { section = 1 ; next }
section && /^```/ { if ( opened ) exit ; opened = 1 ; next }
section && opened { skeletonText = ( skeletonText == "" ? "" : skeletonText "\n" ) $0 }
END {
	if ( ! opened ) { print "⛔ ERROR: the epic-gate template holds no closed skeleton block" > "/dev/stderr" ; exit 1 }
	print ttFill( skeletonText )
}
