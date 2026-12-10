## Takes the staged names, a line `=`, then the paths to commit; with commitStoreRoot and commitRepoRoot in the
## environment. Gives the repository-relative name of each path that is staged, once.
! pathsListed && $0 == "=" { pathsListed = 1 ; next ; }
! pathsListed { stagedName[$0] = 1 ; next ; }
{
	relativePath = $0 ;
	if ( index( relativePath, ENVIRON["commitStoreRoot"] ) == 1 ) { relativePath = substr( relativePath, length( ENVIRON["commitStoreRoot"] ) + 1 ) ; }
	else if ( index( relativePath, ENVIRON["commitRepoRoot"] ) == 1 ) { relativePath = substr( relativePath, length( ENVIRON["commitRepoRoot"] ) + 1 ) ; }
	if ( ( relativePath in stagedName ) && ! ( relativePath in printedName ) ) { printedName[ relativePath ] = 1 ; print relativePath ; }
}
