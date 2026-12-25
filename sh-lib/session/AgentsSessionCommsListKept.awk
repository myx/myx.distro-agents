#!/usr/bin/env awk
## Takes the environment COMMS_LIVE (the live session lines, a line each), then the kept list of sessions, then, as `-`, the sessions found live. Prints the kept lines whose session is live, then the found lines whose session the kept list does not name.
BEGIN {
	rowCount = split( ENVIRON["COMMS_LIVE"], liveRows, "\n" ) ;
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) {
		split( liveRows[rowAt], liveFields, " " ) ;
		isLive[liveFields[1]] = 1 ;
	} ;
}
FILENAME != "-" {
	isListed[$1] = 1 ;
	if ( $1 in isLive ) {
		print ;
	} ;
	next ;
}
NF > 1 && ! ( $1 in isListed ) {
	print ;
}
