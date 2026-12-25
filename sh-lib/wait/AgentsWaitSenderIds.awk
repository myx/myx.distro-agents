#!/usr/bin/env awk
## Takes the lines of a wait arrival rendering. Prints the account id of each sender of a message head, `<ts> | U... |` lines, once and at most eight of them.
/^[0-9]+\.[0-9]+ \| U[A-Z0-9]+ \|/ && ! ( $3 in senderSeen ) {
	senderSeen[$3] ;
	if ( ++senderCount <= 8 ) {
		print $3 ;
	} ;
}
