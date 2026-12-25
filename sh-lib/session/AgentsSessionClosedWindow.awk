#!/usr/bin/env awk

# Takes -v pageSize, -v pageNumber and the tail of the closed index. Gives the lines of page pageNumber, newest first, pageSize to a page.
{ lineList[NR] = $0 ; }
END {
	lastIndex = NR - ( pageNumber * pageSize ) ;
	if ( lastIndex > NR ) { lastIndex = NR ; }
	firstIndex = lastIndex - pageSize + 1 ;
	if ( firstIndex < 1 ) { firstIndex = 1 ; }
	for ( lineIndex = lastIndex ; lineIndex >= firstIndex ; lineIndex-- ) { print lineList[lineIndex] ; }
}
