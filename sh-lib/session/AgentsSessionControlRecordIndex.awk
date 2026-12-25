#!/usr/bin/env awk

# Takes spawn record paths on standard input, a line each. Gives `<spawn id><TAB><path>` for each record whose first frontmatter block names a `spawn-id:`.
{
	indexPath = $0 ;
	if ( indexPath == "" ) { next ; }
	indexSpawn = "" ; indexFence = 0 ;
	while ( ( getline indexLine < indexPath ) > 0 ) {
		if ( indexLine == "---" ) { indexFence++ ; if ( indexFence >= 2 ) { break ; } continue ; }
		if ( indexFence == 1 && index( indexLine, "spawn-id: " ) == 1 ) { indexSpawn = substr( indexLine, 11 ) ; break ; }
	}
	close( indexPath ) ;
	if ( indexSpawn != "" ) { print indexSpawn "\t" indexPath ; }
}
