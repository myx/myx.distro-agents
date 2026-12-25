#!/usr/bin/env awk

# Takes a routine file. Prints the name of the last `## ` step under its `# Opening steps` section.

/^# Opening steps$/ { onFlag = 1 ; next ; }

/^# / { onFlag = 0 ; }

onFlag && /^## / { lastText = $0 ; }

END { sub( /^## /, "", lastText ) ; print lastText ; }
