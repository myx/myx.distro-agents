#!/usr/bin/env awk

# Takes the environment MDAT_LIVE_HOST and a spawn record. Gives `named` where the record is whole, names this host and holds a well formed `run-process:` of `<pid> <start>`, else nothing.
$0 == "---" { if ( ++fenceCount > 1 ) { exit ; } ; next ; }
fenceCount != 1 { next ; }
index( $0, "host: " ) == 1 && ! hostSeen++ { hostNamed = substr( $0, 7 ) ; next ; }
index( $0, "run-process: " ) == 1 && ! runSeen++ { runNamed = substr( $0, 14 ) ; }
END { if ( fenceCount > 1 && hostSeen && hostNamed == ENVIRON["MDAT_LIVE_HOST"] && runNamed ~ /^[0-9]+ [^ ]+$/ ) { print "named" ; } ; }
