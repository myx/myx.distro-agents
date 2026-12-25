#!/usr/bin/env awk
## Takes -v laterId and an events file, tab separated, the event id first.
## Prints `ordered` where the id `laterId` carries the sequence on past the newest other id, or takes a later millisecond at sequence nought, else `broken`.
BEGIN { FS = "\t" ; }
$1 == laterId {
	newMs = substr( $1, 1, 19 ) ;
	newSeq = substr( $1, 21, 6 ) + 0 ;
	next ;
}
{
	thisMs = substr( $1, 1, 19 ) ;
	if ( thisMs > lastMs ) { lastMs = thisMs ; } ;
	lastSeq = substr( $1, 21, 6 ) + 0 ;
}
END {
	if ( newMs == "" || lastMs == "" ) { print "broken" ; exit ; } ;
	if ( newMs == lastMs ) { print ( newSeq == lastSeq + 1 ? "ordered" : "broken" ) ; exit ; } ;
	print ( newMs > lastMs && newSeq == 0 ? "ordered" : "broken" ) ;
}
