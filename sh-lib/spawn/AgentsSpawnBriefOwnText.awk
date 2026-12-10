#!/usr/bin/env awk

# Takes a spawn brief without the block the tooling prepared (from SPAWN-PREPARE-BRIEF: to its closing line).
# -v textMode=print prints those lines; textMode=items prints each board item name they hold. Run items under LC_ALL=C.

! inBlock && index( $0, "SPAWN-PREPARE-BRIEF: " ) == 1 { inBlock = 1 ; heldText = "" ; }

inBlock {
	heldText = heldText $0 "\n" ;
	if ( $0 == "When done, hand back and Wait until dismissed." ) { inBlock = 0 ; heldText = "" ; } ;
	next ;
}

{ ownLine( $0 ) ; }

## A block that never closed was no block of the tooling: its lines count after all.
END {
	if ( inBlock ) {
		blockTotal = split( heldText, blockLines, "\n" ) ;
		for ( blockAt = 1 ; blockAt < blockTotal ; blockAt++ ) { ownLine( blockLines[blockAt] ) ; } ;
	} ;
}

function ownLine( textLine,    wordTotal, wordList, wordAt ) {
	if ( textMode == "print" ) { print textLine ; return ; } ;
	wordTotal = split( textLine, wordList, /[^A-Za-z0-9._-]+/ ) ;
	for ( wordAt = 1 ; wordAt <= wordTotal ; wordAt++ ) {
		if ( wordList[wordAt] ~ /^[a-z]+-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9]([0-9][0-9])?Z-/ ) { print wordList[wordAt] ; } ;
	} ;
}
