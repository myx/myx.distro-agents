#!/usr/bin/env awk

# Takes posts, one a line, with RIG_TRACK_TEXTS and RIG_TRACK_TEXT_<n> in the environment. Prints how often the first
# text stands in the lines that hold every one of them.

{
	for ( textAt = 1 ; textAt <= ENVIRON["RIG_TRACK_TEXTS"] + 0 ; textAt++ ) { if ( ! index( $0, ENVIRON["RIG_TRACK_TEXT_" textAt] ) ) { next ; } ; } ;
	postRest = $0 ; firstText = ENVIRON["RIG_TRACK_TEXT_1"] ;
	while ( ( textPos = index( postRest, firstText ) ) > 0 ) { hitCount++ ; postRest = substr( postRest, textPos + length( firstText ) ) ; } ;
}

END { printf "%d", hitCount ; }
