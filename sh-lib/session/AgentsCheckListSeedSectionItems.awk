#!/usr/bin/env awk

# Takes a text. Gives the `- ` items under its `## Formal task` heading, a line each, with a leading `[ ] ` and trailing blanks taken off. Any other heading ends the section.
$0 == "## Formal task" { inSection = 1 ; next ; }
inSection && /^#+ / { exit ; }
inSection && /^- / { itemText = substr( $0, 3 ) ; sub( /^\[ \] /, "", itemText ) ; sub( /[ \t\r]+$/, "", itemText ) ; if ( itemText != "" ) { print itemText ; } ; }
