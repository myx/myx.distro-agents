#!/usr/bin/env awk

# Takes the environment anchorId and a spawn record. Gives its `routine-stack:` lines where the record opens with front matter naming session-id anchorId, else exit 1.
NR == 1 { if ( $0 != "---" ) { exit 1 ; } ; next ; }
$0 == "---" { exit ( recordMine ? 0 : 1 ) ; }
index( $0, "session-id: " ) == 1 { if ( substr( $0, 13 ) == ENVIRON["anchorId"] ) { recordMine = 1 ; } ; next ; }
recordMine && index( $0, "routine-stack: " ) == 1 { print ; }
