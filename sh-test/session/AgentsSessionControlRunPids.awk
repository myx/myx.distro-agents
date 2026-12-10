#!/usr/bin/env awk
## Takes a `<pid> <command line>` list and -v wantId; prints the pid of each claude line whose --session-id is wantId.
$2 == "claude" { for ( wordAt = 3 ; wordAt < NF ; wordAt++ ) { if ( $wordAt == "--session-id" && $( wordAt + 1 ) == wantId ) { print $1 ; } ; } ; }
