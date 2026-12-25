#!/usr/bin/env awk

# Takes -v wantSession, -v haveRuns (the spawned-sessions registry, or empty), that registry when given, then the pending-replies registry. Gives exit 0 where an open ask or a blocked board item stands against wantSession, or against a run that joined it, else exit 1.
haveRuns != "" && FILENAME == ARGV[1] {
	if ( ( $2 "" ) == ( wantSession "" ) && $8 != "" && $8 != "-" ) { runIds[++runCount] = $8 ; } ;
	next ;
}
( $2 == "ask" && $5 == "reply-pending" ) || $2 == "board-item" {
	if ( $3 == wantSession ) { foundFlag = 1 ; exit ; } ;
	for ( runIdx = 1 ; runIdx <= runCount ; runIdx++ ) {
		if ( $3 == runIds[runIdx] ) { foundFlag = 1 ; exit ; } ;
	} ;
}
END { exit ( foundFlag ? 0 : 1 ) ; }
