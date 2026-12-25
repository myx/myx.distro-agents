#!/usr/bin/env awk
## Takes the posted bodies, a line each, and -v wantText; gives `<channel> <thread or -> <whom the author line names>`
## of every post holding the text, tracking boxes aside.
index( $0, wantText ) == 0 || index( $0, "\"channel\":\"CRIGTRACK\"" ) > 0 { next ; }
{
	noteChannel = "-" ; noteThread = "-" ; noteWhom = "-" ;
	if ( match( $0, /"channel":"[^"]*"/ ) ) { noteChannel = substr( $0, RSTART + 11, RLENGTH - 12 ) ; }
	if ( match( $0, /"thread_ts":"[^"]*"/ ) ) { noteThread = substr( $0, RSTART + 13, RLENGTH - 14 ) ; }
	arrowAt = index( $0, "→ " ) ;
	if ( arrowAt > 0 ) { noteRest = substr( $0, arrowAt + length( "→ " ) ) ; noteEnd = index( noteRest, ".\\n" ) ; if ( noteEnd > 0 ) { noteWhom = substr( noteRest, 1, noteEnd - 1 ) ; } ; }
	print noteChannel, noteThread, noteWhom ;
}
