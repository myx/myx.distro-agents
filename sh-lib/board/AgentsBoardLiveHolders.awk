#!/usr/bin/env awk

# Takes spawn record files. Gives `<owner><TAB><spawn id><TAB><session id>` for each record whose front matter says `status: spawn-started` and holds no `exit-code:`.
FNR == 1 { frontCount = 0 ; ownerName = "" ; sessionId = "" ; spawnId = "" ; statusText = "" ; endedFlag = 0 ; }
$0 == "---" { if ( ++frontCount == 2 && statusText == "spawn-started" && ! endedFlag ) { printf "%s\t%s\t%s\n", ownerName, spawnId, sessionId ; } ; next ; }
frontCount == 1 && index( $0, "owner: " ) == 1 { ownerName = substr( $0, 8 ) ; }
frontCount == 1 && index( $0, "session-id: " ) == 1 { sessionId = substr( $0, 13 ) ; }
frontCount == 1 && index( $0, "spawn-id: " ) == 1 { spawnId = substr( $0, 11 ) ; }
frontCount == 1 && index( $0, "status: " ) == 1 { statusText = substr( $0, 9 ) ; }
frontCount == 1 && index( $0, "exit-code: " ) == 1 { endedFlag = 1 ; }
