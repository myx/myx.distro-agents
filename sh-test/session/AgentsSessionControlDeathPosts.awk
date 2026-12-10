#!/usr/bin/env awk
## Takes the posts the rig's Slack took and -v wantText, wantMore, wantNot; prints `<conversation> <thread> <whom>` for each
## post that holds wantText and wantMore and not wantNot, `-` for a part it does not have.
$1 != "chat.postMessage" || index( $0, wantText ) == 0 { next ; }
wantMore != "" && index( $0, wantMore ) == 0 { next ; }
wantNot != "" && index( $0, wantNot ) > 0 { next ; }
{
	noteChannel = "-" ; noteThread = "-" ; noteWhom = "-" ;
	if ( match( $0, /"channel":"[^"]*"/ ) ) { noteChannel = substr( $0, RSTART + 11, RLENGTH - 12 ) ; }
	if ( match( $0, /"thread_ts":"[^"]*"/ ) ) { noteThread = substr( $0, RSTART + 13, RLENGTH - 14 ) ; }
	arrowAt = index( $0, "→ " ) ;
	if ( arrowAt > 0 ) { noteRest = substr( $0, arrowAt + length( "→ " ) ) ; noteEnd = index( noteRest, ".\\n" ) ; if ( noteEnd > 0 ) { noteWhom = substr( noteRest, 1, noteEnd - 1 ) ; } ; }
	## the name alone, as the author line shows it between its marks
	nameAt = index( noteWhom, "*_" ) ; if ( nameAt > 0 ) { noteWhom = substr( noteWhom, nameAt + 2 ) ; nameEnd = index( noteWhom, "_*" ) ; if ( nameEnd > 0 ) { noteWhom = substr( noteWhom, 1, nameEnd - 1 ) ; } ; }
	print noteChannel, noteThread, noteWhom ;
}
