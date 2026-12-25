#!/usr/bin/env awk

# Takes the pending-replies registry, then the spawned-sessions registry. Gives the session id of each spawned row that an open ask or a blocked board item names, by the row's session or by its run.
FILENAME == ARGV[1] {
	if ( ( $2 == "ask" && $5 == "reply-pending" ) || $2 == "board-item" ) { openIds[++openCount] = $3 ; } ;
	next ;
}
$2 == "" || $2 == "-" || index( $2, "\\" ) > 0 { next ; }
{
	for ( openIdx = 1 ; openIdx <= openCount ; openIdx++ ) {
		if ( $2 == openIds[openIdx] || ( $8 != "" && $8 != "-" && $8 == openIds[openIdx] ) ) { print $2 ; break ; } ;
	} ;
}
