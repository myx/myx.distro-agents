## Takes with awk -F'\t' the run records' rows, a line `=`, then the paths of the pending items, one a line. Reads each item's frontmatter by getline, which answers a
## file moved away since the listing. Gives, for each item that names `approved-by`, one line split by \037: the item's name, its recheck-date, its handler-routine,
## 1 where a run's description names it (`Board item <name>`) else 0, and its condition.
BEGIN { keyWanted[ "approved-by" ] = 1 ; keyWanted[ "recheck-date" ] = 1 ; keyWanted[ "condition" ] = 1 ; keyWanted[ "handler-routine" ] = 1 ; }
! recordsListed { if ( $0 == "=" ) { recordsListed = 1 ; } else { runDescription[ ++descriptionCount ] = $8 ; } next ; }
{
	itemPath = $0 ; inFrontmatter = 0 ; split( "", keyValue ) ; split( "", keySeen ) ;
	while ( ( getline itemLine < itemPath ) > 0 ) {
		if ( inFrontmatter == 0 ) { if ( itemLine != "---" ) { break ; } inFrontmatter = 1 ; continue ; }
		if ( itemLine == "---" ) { break ; }
		for ( keyName in keyWanted ) { if ( ! ( keyName in keySeen ) && index( itemLine, keyName ": " ) == 1 ) { keySeen[ keyName ] = 1 ; keyValue[ keyName ] = substr( itemLine, length( keyName ) + 3 ) ; } ; }
	}
	close( itemPath ) ;
	if ( keyValue[ "approved-by" ] == "" ) { next ; }
	itemKey = itemPath ; sub( /.*\//, "", itemKey ) ; sub( /\.md$/, "", itemKey ) ;
	runNames = 0 ; for ( descriptionAt = 1 ; descriptionAt <= descriptionCount ; descriptionAt++ ) { if ( index( runDescription[ descriptionAt ], "Board item " itemKey ) ) { runNames = 1 ; break ; } ; }
	printf "%s\037%s\037%s\037%s\037%s\n", itemKey, keyValue[ "recheck-date" ], keyValue[ "handler-routine" ], runNames, keyValue[ "condition" ] ;
}
