#!/usr/bin/env awk

# Takes a MAGIC.md. Gives the commands of its `## Apply gate` section, one a line: the text between the backticks of each `- ` bullet that holds nothing else.
$0 == "## Apply gate" { inGate = 1 ; next ; }
/^## / { inGate = 0 ; }
inGate && /^- `[^`]*`$/ { print substr( $0, 4, length( $0 ) - 4 ) ; }
