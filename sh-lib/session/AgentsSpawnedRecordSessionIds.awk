#!/usr/bin/env awk

# Takes spawn record files. Gives the value of the `session-id:` and the `parent-session-id:` lines of the front matter of each, a line each.
FNR == 1 { fenceCount = 0 ; }
$0 == "---" { if ( ++fenceCount > 1 ) { nextfile ; } ; next ; }
fenceCount == 1 && ( index( $0, "session-id: " ) == 1 || index( $0, "parent-session-id: " ) == 1 ) { sub( /^[a-z-]*: /, "" ) ; print ; }
