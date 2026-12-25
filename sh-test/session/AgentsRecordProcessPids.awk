#!/usr/bin/env awk
## Takes a spawn record.
## Prints the pid of its `run-process:` and of its `supervisor-process:` header, one a line.
$0 == "---" { if ( ++fenceCount > 1 ) { exit ; } ; next ; }
fenceCount != 1 { next ; }
index( $0, "run-process: " ) == 1 || index( $0, "supervisor-process: " ) == 1 { split( substr( $0, index( $0, ": " ) + 2 ), beganAt, " " ) ; print beganAt[1] ; }
