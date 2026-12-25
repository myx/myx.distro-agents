#!/usr/bin/env awk

# Takes the rows of the spawned-sessions registry (13 columns, the session id in column 2, the states in columns 12 and 13). Gives the session ids seen with no row running or waiting.
NF == 13 { seenMap[$2] = 1 ; if ( $12 == "running" || $13 == "waiting" ) { liveMap[$2] = 1 ; } ; }
END { for ( sessionId in seenMap ) { if ( ! ( sessionId in liveMap ) && sessionId != "-" ) { print sessionId ; } ; } ; }
