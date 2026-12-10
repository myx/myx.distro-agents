## Takes a record; the environment's agentsAuthoritySetPairs holds `<name><TAB><value>` lines. Gives the record with each named
## frontmatter header set to its value, one it lacks added before the closing fence.
BEGIN {
	pairCount = split( ENVIRON["agentsAuthoritySetPairs"], pairLines, "\n" ) ;
	for ( pairAt = 1 ; pairAt <= pairCount ; pairAt++ ) {
		if ( pairLines[pairAt] == "" ) { continue ; }
		tabAt = index( pairLines[pairAt], "\t" ) ;
		headName = substr( pairLines[pairAt], 1, tabAt - 1 ) ;
		headValue[headName] = substr( pairLines[pairAt], tabAt + 1 ) ;
		headOrder[++headCount] = headName ;
	}
}
$0 == "---" && ++dashCount == 2 {
	for ( pairAt = 1 ; pairAt <= headCount ; pairAt++ ) { if ( ! ( headOrder[pairAt] in headDone ) ) { print headOrder[pairAt] ": " headValue[headOrder[pairAt]] ; } }
	print ; next ;
}
dashCount == 1 {
	for ( pairAt = 1 ; pairAt <= headCount ; pairAt++ ) {
		if ( index( $0, headOrder[pairAt] ": " ) == 1 ) { print headOrder[pairAt] ": " headValue[headOrder[pairAt]] ; headDone[headOrder[pairAt]] = 1 ; next ; }
	}
}
{ print ; }
