#!/usr/bin/env awk

# Takes a spawn record. Gives exit 0 where its front matter holds a `run-process:` line, or the file ends before the front matter closes, and exit 1 where the front matter closes without one.
$0 == "---" { if ( ++fenceCount > 1 ) { exit 1 ; } ; next ; }
fenceCount == 1 && index( $0, "run-process: " ) == 1 { exit 0 ; }
