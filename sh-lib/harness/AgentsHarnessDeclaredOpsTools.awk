#!/usr/bin/env awk

# Takes the tool declarations on stdin. Prints the name of each DistroAgents* tool they declare, once each.

{
	restText = $0 ;
	while ( match( restText, /"name":"DistroAgents[A-Za-z]*"/ ) ) {
		toolName = substr( restText, RSTART + 8, RLENGTH - 9 ) ;
		restText = substr( restText, RSTART + RLENGTH ) ;
		if ( ! nameSeen[toolName]++ ) { print toolName ; } ;
	} ;
}
