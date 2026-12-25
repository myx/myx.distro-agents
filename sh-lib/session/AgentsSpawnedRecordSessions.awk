## Takes spawn record files and -v wantSession.
## Gives `own TAB <path>` for each record whose `session-id:` is the session and `parent TAB <path>` for each whose `parent-session-id:` is, read from its front matter.
FNR == 1 { fenceCount = 0 ; ownSession = "" ; parentSession = "" ; }
$0 == "---" { fenceCount++ ; if ( fenceCount > 1 ) { if ( ownSession == wantSession ) { print "own\t" FILENAME ; } else if ( parentSession == wantSession ) { print "parent\t" FILENAME ; } ; nextfile ; } ; next ; }
fenceCount == 1 && index( $0, "session-id: " ) == 1 && ownSession == "" { ownSession = substr( $0, 13 ) ; }
fenceCount == 1 && index( $0, "parent-session-id: " ) == 1 && parentSession == "" { parentSession = substr( $0, 20 ) ; }
