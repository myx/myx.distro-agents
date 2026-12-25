#!/usr/bin/env awk

# Takes -v wantKey and a file. Exits 0 where the front matter (between the first two `---` lines) holds a line `<wantKey>: `, else 1. Prints nothing.
$0 == "---" { fenceCount++ ; if ( fenceCount > 1 ) { exit ; } ; next ; }
fenceCount == 1 && index( $0, wantKey ": " ) == 1 { foundFlag = 1 ; }
END { exit ! foundFlag ; }
