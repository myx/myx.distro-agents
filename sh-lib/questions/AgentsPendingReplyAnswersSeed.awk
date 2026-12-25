#!/usr/bin/env awk
## Takes every record of the pending-reply store, closed and open, as files.
## Prints `<session id> <epoch>` for each session: the moment its last answered ask was resolved.
FNR == 1 { fenceCount = 0 ; thisSession = "" ; statusText = "" ; resolvedEpoch = "" ; }
$0 == "---" { fenceCount++ ; if ( fenceCount > 1 ) { if ( statusText == "reply-received" && thisSession != "" && resolvedEpoch != "" && resolvedEpoch > bestMap[thisSession] ) { bestMap[thisSession] = resolvedEpoch ; } ; nextfile ; } ; next ; }
fenceCount == 1 && index( $0, "session-id: " ) == 1 { thisSession = substr( $0, 13 ) ; next ; }
fenceCount == 1 && index( $0, "status: " ) == 1 { statusText = substr( $0, 9 ) ; next ; }
fenceCount == 1 && index( $0, "resolved-epoch: " ) == 1 { resolvedEpoch = substr( $0, 17 ) ; next ; }
END { for ( sessionId in bestMap ) { print sessionId, bestMap[sessionId] ; } ; }
