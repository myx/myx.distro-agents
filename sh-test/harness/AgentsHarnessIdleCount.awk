#!/usr/bin/env awk

# Takes a file, with rigNeedle in the environment. Prints how many times the text stands in it. Run under LC_ALL=C.

BEGIN { needleText = ENVIRON["rigNeedle"] ; }

{
	lineRest = $0 ;
	while ( needleText != "" && ( foundAt = index( lineRest, needleText ) ) > 0 ) { hitCount++ ; lineRest = substr( lineRest, foundAt + length( needleText ) ) ; } ;
}

END { print hitCount + 0 ; }
