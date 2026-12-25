#!/usr/bin/env awk

# Takes `routine-lock-document:` lines, as the routine files give them. Gives each note name they declare, `note-<…>.md`, once, a line each.
{
	sub( /^routine-lock-document: */, "" ) ;
	lockCount = split( $0, lockValues, /[ ,]+/ ) ;
	for ( lockIdx = 1 ; lockIdx <= lockCount ; lockIdx++ ) {
		lockName = lockValues[lockIdx] ;
		sub( /.*:/, "", lockName ) ;
		if ( lockName ~ /^note-.*\.md$/ && !seenName[lockName]++ ) { print lockName ; } ;
	} ;
}
