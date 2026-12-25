#!/usr/bin/env awk
## Takes -v wantSession, -v trackChannel and the rows of the spawned-sessions registry. Prints the thread of the first row of that session that is not a thread of the track channel, and exits 1 where no row has one.
$2 == wantSession && $10 != "-" && ( trackChannel == "" || index( $10, trackChannel ":" ) != 1 ) {
	print $10 ;
	rowFound = 1 ;
	exit ;
}
END {
	exit ( rowFound ? 0 : 1 ) ;
}
