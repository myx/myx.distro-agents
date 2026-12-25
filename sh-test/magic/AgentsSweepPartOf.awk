#!/usr/bin/env awk

# Takes a sweep document, with wantText set by -v to one `# Incoming Communications Sweep -- <member>` heading line. Prints that member's part, from its heading to the next such heading.

/^# Incoming Communications Sweep -- / { inPart = ( $0 == wantText ) ; }

inPart { print ; }
