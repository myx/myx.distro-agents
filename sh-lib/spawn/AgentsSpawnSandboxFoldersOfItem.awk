## Takes the spawn records, with -v wantStem (the board item's name without `.md`) and -v wantSpawn (its spawn-id, empty or `-` for none); gives the names of the sandbox folders linked to the item, a line
## each, a folder once for each link found: the record the item's spawn-id names, and a record whose `spawns:` or `spawned-by:` header names the item.
FNR == 1 {
	fmCount = 0 ;
	folderName = FILENAME ; sub( /\/[^\/]*$/, "", folderName ) ; sub( /^.*\//, "", folderName ) ;
	recordName = FILENAME ; sub( /^.*\//, "", recordName ) ;
	if ( wantSpawn != "" && wantSpawn != "-" && recordName == wantSpawn ".spawn.md" ) { print folderName ; }
}
$0 == "---" { fmCount++ ; next ; }
fmCount == 1 && ( index( $0, "spawns: " ) == 1 || index( $0, "spawned-by: " ) == 1 ) {
	linkText = $0 ; sub( /^[^:]*: /, "", linkText ) ;
	partCount = split( linkText, linkParts, / *, */ ) ;
	for ( partIndex = 1 ; partIndex <= partCount ; partIndex++ ) {
		linkStem = linkParts[partIndex] ; sub( /\.md$/, "", linkStem ) ;
		if ( linkStem == wantStem ) { print folderName ; break ; }
	}
}
