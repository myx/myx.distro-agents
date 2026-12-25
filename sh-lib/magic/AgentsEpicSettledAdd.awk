#!/usr/bin/env awk

# Takes the environment EPIC_LINE, -v spanFirst, -v spanLast and an epic file. Gives the file with EPIC_LINE after the `Status:` line of the feature span, or before the span ends where it has none.
BEGIN { line = ENVIRON["EPIC_LINE"] ; placed = 0 ; }
{
	if ( NR > spanFirst && NR <= spanLast && $0 ~ /^Status: / ) { print $0 ; print "" ; print line ; placed = 1 ; next ; }
	if ( NR == spanLast && ! placed ) { print "" ; print line ; placed = 1 ; }
	print ;
}
