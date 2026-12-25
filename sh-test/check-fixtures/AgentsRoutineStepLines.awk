#!/usr/bin/env awk

# Takes a routine file, with wantStep set by -v. Prints the numbered step wantStep of its `# Steps` region: the step's own line and the lines below it up to the next step.

/^# Steps$/ { inSteps = 1 ; next ; }
inSteps && /^# / { exit ; }
inSteps && /^[0-9]+\. / {
	if ( takingFlag ) { exit ; } ;
	stepNumber = $0 ;
	sub( /\..*/, "", stepNumber ) ;
	if ( stepNumber + 0 == wantStep + 0 ) { takingFlag = 1 ; print ; } ;
	next ;
}
takingFlag { print ; }
