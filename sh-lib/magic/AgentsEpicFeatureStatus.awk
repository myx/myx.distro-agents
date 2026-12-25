#!/usr/bin/env awk

# Takes the environment EPIC_LINE, -v spanFirst, -v spanLast and an epic file. Gives the file with EPIC_LINE in place of the `Status:` line of the feature span, or at the end of the span where it has none.
BEGIN { newLine = ENVIRON["EPIC_LINE"] ; placed = 0 ; }
{
	if ( NR > spanFirst && NR <= spanLast && $0 ~ /^Status: / ) { print newLine ; placed = 1 ; next ; }
	print ;
	if ( NR == spanLast && ! placed ) { print newLine ; print "" ; placed = 1 ; }
}
