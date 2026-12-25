#!/usr/bin/env awk

# Takes the environment EPIC_LINE, -v spanFirst, -v spanLast and an epic file. Gives the file without the lines of the feature span and with EPIC_LINE last, after a `## Done` heading added where the file has none.
BEGIN { line = ENVIRON["EPIC_LINE"] ; seenDone = 0 ; }
{
	if ( $0 == "## Done" ) { seenDone = 1 ; } ;
	if ( NR >= spanFirst && NR <= spanLast ) { next ; }
	print ;
}
END { if ( ! seenDone ) { print "" ; print "## Done" ; } ; print line ; }
