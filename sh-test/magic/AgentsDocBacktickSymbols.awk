#!/usr/bin/env awk

# Takes a doc page. Prints each `Agents*` symbol the page names in backticks, one a line, as `<page line> S <symbol>`.

{
	partCount = split( $0, partList, "`" ) ;
	for ( partIdx = 1 ; partIdx <= partCount ; partIdx++ ) {
		if ( partList[partIdx] ~ /^Agents[A-Za-z0-9]+$/ ) { printf "%d S %s\n", NR, partList[partIdx] ; }
	}
}
