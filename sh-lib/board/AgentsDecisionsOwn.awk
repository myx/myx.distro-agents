#!/usr/bin/env awk

# The Decisions section of an item, over line[1..n]: decisionsOwn(), decisionsEnd(), struckBase(), decisionsMarkState().
# Loaded with -f ahead of each program that reads or edits that section.

function struckBase( stateText ) {
	while ( sub( / \[(struck by|confirmed by|backfilled)( [^]]*)?\]$/, "", stateText ) ) { }
	return stateText ;
}
## A named strike or confirmation is handled, a backfill settled; a mark naming nobody settles nothing.
function decisionsMarkState( stateText,    markText, markParty ) {
	if ( stateText !~ /\]$/ ) { return "" ; }
	markText = stateText ; sub( /^.*\[/, "", markText ) ;
	if ( match( markText, /^(struck|confirmed) by [A-Za-z0-9_@.-]+/ ) ) {
		markParty = substr( markText, RSTART, RLENGTH ) ;
		return ( markParty ~ / by unknown$/ ? "" : "handled" ) ;
	}
	if ( markText ~ /^backfilled [^]]*: message [A-Za-z0-9:._-]+/ ) { return "settled" ; }
	return ( markText ~ /^backfilled [^]]*: ask [A-Za-z0-9:._-]+, (answered|settled) by [A-Za-z0-9_@.-]+/ ? "settled" : "" ) ;
}
function decisionsOwn( docTotal, ownMarker,    docAt, inFront, inFence, sawBrief, ownMarked, ownLegacy ) {
	inFront = 0 ; inFence = 0 ; sawBrief = 0 ; ownMarked = 0 ; ownLegacy = 0 ;
	for ( docAt = 1 ; docAt <= docTotal ; docAt++ ) {
		if ( docAt == 1 && docLine[docAt] == "---" ) { inFront = 1 ; continue ; }
		if ( inFront ) { if ( docLine[docAt] == "---" ) { inFront = 0 ; } continue ; }
		if ( docLine[docAt] ~ /^[ \t]*(```|~~~)/ ) { inFence = ! inFence ; continue ; }
		if ( inFence ) { continue ; }
		if ( docLine[docAt] ~ /^## Brief[ \t]*$/ ) { sawBrief = 1 ; continue ; }
		if ( docLine[docAt] !~ /^## Decisions[ \t]*$/ ) { continue ; }
		if ( docAt < docTotal && docLine[docAt + 1] == ownMarker ) { ownMarked = docAt ; }
		else if ( ! sawBrief ) { ownLegacy = docAt ; }
	}
	return ( ownMarked ? ownMarked : ownLegacy ) ;
}
function decisionsEnd( docTotal, endStart,    docAt, endLast ) {
	endLast = endStart ;
	for ( docAt = endStart + 1 ; docAt <= docTotal ; docAt++ ) {
		if ( docLine[docAt] ~ /^##? / ) { break ; }
		if ( docLine[docAt] !~ /^[ \t]*$/ ) { endLast = docAt ; }
	}
	return endLast ;
}
