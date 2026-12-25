#!/usr/bin/env awk

# Takes a routine file, with regionHeading and wantStep set by -v. Prints the numbered step wantStep of the region under that heading, its own line and its body, up to the next step.

$0 == regionHeading { inRegion = 1 ; next ; }

inRegion && /^# / { exit ; }

inRegion && /^[0-9]+\. / {
	if ( takingFlag ) { exit ; }
	stepNumber = $0 ; sub( /\..*/, "", stepNumber ) ;
	if ( stepNumber + 0 == wantStep + 0 ) { takingFlag = 1 ; print ; }
	next ;
}

takingFlag { print ; }
