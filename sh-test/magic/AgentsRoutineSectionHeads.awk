#!/usr/bin/env awk

# Takes a routine file. Prints the text of each `# ` heading that stands below its frontmatter, one a line.

NR == 1 && $0 == "---" { frontFlag = 1 ; next ; }

frontFlag { if ( $0 == "---" ) { frontFlag = 0 ; } ; next ; }

/^# / { print substr( $0, 3 ) ; }
