## Takes, a line `=` between them: the index's paths, HEAD's paths, the ignored paths, then `present|gone<TAB>path` rows;
## with commitStoreRoot and commitRepoRoot in the environment. Gives `add|known|ignored<TAB>path`, each path once.
$0 == "=" && sectionNo < 3 { sectionNo++ ; next ; }
sectionNo == 0 { indexHeld[$0] = 1 ; next ; }
sectionNo == 1 { headHeld[$0] = 1 ; next ; }
sectionNo == 2 { ignoredPath[$0] = 1 ; next ; }
{
	pathState = substr( $0, 1, index( $0, "\t" ) - 1 ) ; storePath = substr( $0, index( $0, "\t" ) + 1 ) ;
	if ( storePath in seenPath ) { next ; }
	seenPath[ storePath ] = 1 ;
	relativePath = storePath ;
	if ( index( relativePath, ENVIRON["commitStoreRoot"] ) == 1 ) { relativePath = substr( relativePath, length( ENVIRON["commitStoreRoot"] ) + 1 ) ; }
	else if ( index( relativePath, ENVIRON["commitRepoRoot"] ) == 1 ) { relativePath = substr( relativePath, length( ENVIRON["commitRepoRoot"] ) + 1 ) ; }
	if ( pathState == "present" || ( relativePath in indexHeld ) ) {
		if ( ! ( relativePath in indexHeld ) && ( storePath in ignoredPath ) ) { print "ignored\t" storePath ; next ; }
		print "add\t" storePath ; next ;
	}
	if ( relativePath in headHeld ) { print "known\t" storePath ; }
}
