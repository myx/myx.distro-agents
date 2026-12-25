#!/usr/bin/env awk
## Takes -v wantSession and the rows of the spawned-sessions registry. Prints the thread of the row of that session, empty where the row names none, and exits 1 where no row carries the session.
$2 == wantSession {
	print ( $10 != "-" ? $10 : "" ) ;
	rowFound = 1 ;
	exit ;
}
END {
	exit ( rowFound ? 0 : 1 ) ;
}
