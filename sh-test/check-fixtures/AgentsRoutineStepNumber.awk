#!/usr/bin/env awk

# Takes a routine file, with wantName set by -v. Prints the number of the step in its `# Steps` region whose line names wantName in bold, or `none`.

/^# Steps$/ { inSteps = 1 ; next ; }
inSteps && /^# / { exit ; }
inSteps && /^[0-9]+\. \*\*/ {
	stepNumber = $0 ;
	sub( /\..*/, "", stepNumber ) ;
	if ( index( $0, "**" wantName "**" ) > 0 ) { print stepNumber ; foundFlag = 1 ; exit ; } ;
}

END { if ( ! foundFlag ) { print "none" ; } ; }
