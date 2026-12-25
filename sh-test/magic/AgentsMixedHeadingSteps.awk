#!/usr/bin/env awk

# Takes a routine file, with wantText set by -v to a `# ` heading line. Prints the names of the `##` and deeper headings under it, in order, a space between them.

/^# / { onFlag = ( $0 == wantText ) ; next ; }

onFlag && /^##+ / { stepName = $0 ; sub( /^#+ /, "", stepName ) ; printf "%s%s", sepText, stepName ; sepText = " " ; }
