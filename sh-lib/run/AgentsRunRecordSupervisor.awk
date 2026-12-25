#!/usr/bin/env awk

# Takes the environment MDAT_REGISTRY_THIS_HOST and a spawn record. Gives the `supervisor-process:` value of its front matter where the record is whole and names this host, else nothing.
$0 == "---" { if ( ++fenceCount > 1 ) { exit ; } ; next ; }
fenceCount != 1 { next ; }
index( $0, "host: " ) == 1 && ! hostSeen++ { hostNamed = substr( $0, 7 ) ; next ; }
index( $0, "supervisor-process: " ) == 1 && ! shellSeen++ { shellNamed = substr( $0, 21 ) ; }
END { if ( fenceCount > 1 && hostSeen && hostNamed == ENVIRON["MDAT_REGISTRY_THIS_HOST"] ) { print shellNamed ; } ; }
