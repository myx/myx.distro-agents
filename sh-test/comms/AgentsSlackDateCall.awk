#!/usr/bin/env awk
## Takes AgentsSlackDate.awk loaded before it, and RIG_CALL, RIG_A, RIG_B, RIG_C in the environment.
## Prints what the helper function named by RIG_CALL answers for those arguments: range, as, keep, fallbacks or cut.
BEGIN {
	callName = ENVIRON["RIG_CALL"] ; argOne = ENVIRON["RIG_A"] ; argTwo = ENVIRON["RIG_B"] ; argThree = ENVIRON["RIG_C"] ;
	if ( callName == "range" ) { print sldToken( argOne, argThree ) "\342\200\223" sldToken( argTwo, argThree ) ; }
	else if ( callName == "as" ) { print sldTokenAs( argOne, argTwo, argThree ) ; }
	else if ( callName == "keep" ) { print sldKeep( argOne ) ; }
	else if ( callName == "fallbacks" ) { print sldFallbacks( argOne ) ; }
	else if ( callName == "cut" ) {
		badCuts = 0 ;
		for ( capBytes = 1 ; capBytes <= length( argOne ) ; capBytes++ ) {
			keptBytes = sldCutAt( argOne, capBytes ) ;
			headText = substr( argOne, 1, keptBytes ) ;
			if ( keptBytes > capBytes || headText ~ /<!date[^>]*$/ ) { badCuts++ ; } ;
		} ;
		print badCuts ":" sldCutAt( argOne, argTwo + 0 ) ;
	} ;
	exit ;
}
