#!/usr/bin/env awk

# Takes the environment STACK_FRAMES_NEW (frames, one a line) and STACK_MOVE_LINE, and a spawn record. Gives the record with its `routine-stack:` lines replaced by the new frames, and the move line, if any, last in the front matter.
function putFrames(   frameTotal, frameParts, partAt ) {
	if ( framesPlaced ) { return ; } ;
	frameTotal = split( ENVIRON["STACK_FRAMES_NEW"], frameParts, "\n" ) ;
	for ( partAt = 1 ; partAt <= frameTotal ; partAt++ ) { if ( frameParts[partAt] != "" ) { printf "routine-stack: %s\n", frameParts[partAt] ; } ; } ;
	framesPlaced = 1 ;
}
NR == 1 && $0 == "---" { inFront = 1 ; print ; next ; }
inFront && $0 == "---" { putFrames() ; if ( ENVIRON["STACK_MOVE_LINE"] != "" ) { print ENVIRON["STACK_MOVE_LINE"] ; } ; print ; inFront = 0 ; next ; }
inFront && index( $0, "routine-stack: " ) == 1 { putFrames() ; next ; }
{ print ; }
