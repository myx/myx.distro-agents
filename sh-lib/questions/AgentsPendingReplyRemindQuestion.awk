#!/usr/bin/env awk
## Takes one pending-reply record as its file.
## Prints the question as it stands now: the body after its kind heading, up to the first formal field, 40 lines at most, and of a question asked again the latest revision.
dashCount < 2 {
	if ( $0 == "---" ) { dashCount++ ; }
	else if ( index( $0, "revisions: " ) == 1 ) { liveHead = "## Revision " substr( $0, 12 ) ; } ;
	next ;
}
liveHead != "" && $0 == liveHead { seenAsked = 1 ; bodyStarted = 0 ; bodyEnded = 0 ; lineCount = 0 ; next ; }
bodyEnded { next ; }
! seenAsked && $0 == "# Question asked" { seenAsked = 1 ; next ; }
! bodyStarted && /^# / { bodyStarted = 1 ; next ; }
/^\*\*/ { bodyEnded = 1 ; next ; }
{
	if ( ! bodyStarted && $0 !~ /^[ \t]*$/ ) { bodyStarted = 1 ; } ;
	if ( bodyStarted ) { lineList[++lineCount] = $0 ; } ;
}
END {
	firstAt = 1 ;
	while ( firstAt <= lineCount && lineList[firstAt] ~ /^[ \t]*$/ ) { firstAt++ ; } ;
	lastAt = lineCount ;
	while ( lastAt >= firstAt && lineList[lastAt] ~ /^[ \t]*$/ ) { lastAt-- ; } ;
	if ( lastAt - firstAt >= 40 ) { lastAt = firstAt + 39 ; } ;
	for ( lineNo = firstAt ; lineNo <= lastAt ; lineNo++ ) { print lineList[lineNo] ; } ;
}
