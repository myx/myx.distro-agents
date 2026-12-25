#!/usr/bin/env awk

# Takes a routine text. Prints the lines under its last `Tooling operations` heading, of any level, up to the next heading.

/^#+ Tooling operations$/ { insideFlag = 1 ; blockText = "" ; next ; }
insideFlag && /^#/ { seenText = blockText ; insideFlag = 0 ; next ; }
insideFlag { blockText = blockText $0 "\n" ; }

END { printf "%s", ( insideFlag || seenText != "" ) ? ( insideFlag ? blockText : seenText ) : "" ; }
