#!/usr/bin/env awk

# Takes a doc page. Prints each citation of a source file in backticks, one a line, as `<page line> C <path> <number>`:
# the full `sh-lib/<path>:NN` or `sh-scripts/<path>:NN` form, and the bare `:NN` continuation bound to the path cited before it on the same line.

{
	partCount = split( $0, partList, "`" ) ;
	curPath = "" ;
	for ( partIdx = 1 ; partIdx <= partCount ; partIdx++ ) {
		partText = partList[partIdx] ;
		if ( partText ~ /^(sh-lib|sh-scripts)\/([A-Za-z0-9._\/-]+):[0-9]+$/ ) {
			pathText = partText ; sub( /:[0-9]+$/, "", pathText ) ; lineNum = partText ; sub( /^.*:/, "", lineNum ) ;
			curPath = pathText ; printf "%d C %s %s\n", NR, pathText, lineNum ; continue ;
		}
		if ( partText ~ /^:[0-9]+$/ && curPath != "" ) { printf "%d C %s %s\n", NR, curPath, substr( partText, 2 ) ; }
	}
}
