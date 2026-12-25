#!/usr/bin/env awk
## For AgentsAdvanceInputScanStatesCheck: one frontmatter value of an item or record.
## Takes: wantName, then the file. Gives: the value, or "absent".
NR == 1 && $0 != "---" { exit ; }
NR > 1 && $0 == "---" { exit ; }
index($0, wantName ": ") == 1 { print substr($0, length(wantName) + 3) ; headerFound = 1 ; exit ; }
END { if ( ! headerFound ) { print "absent" ; } ; }
