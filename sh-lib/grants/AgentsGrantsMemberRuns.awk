## Takes the spawned-sessions registry, -v memberName and -v spawnedDir (the sandboxes folder); gives `run TAB <run id, the name of its record and store> TAB <item> TAB <coworking session, or ->` for each run of
## that member that works an item. The coworking session reads `-` where one of these very runs started it.
## A run's item is its record's `spawns:` item, else its `spawned-by:` item (AgentsGrantsItemRuns.awk); the registry's item column holds `spawned-by:` alone, so a run with `-` there is read from its own record.
function firstName( linkText ) {
	sub( /[ ,].*$/, "", linkText ) ; sub( /\.md$/, "", linkText ) ;
	return linkText ;
}
function recordItem( recordFile,    lineText, frontCount, spawnsName, byName ) {
	while ( ( getline lineText < recordFile ) > 0 ) {
		if ( lineText == "---" && ++frontCount == 2 ) { break ; }
		if ( index( lineText, "spawns: " ) == 1 ) { spawnsName = firstName( substr( lineText, 9 ) ) ; }
		else if ( index( lineText, "spawned-by: " ) == 1 ) { byName = firstName( substr( lineText, 13 ) ) ; }
	}
	close( recordFile ) ;
	return ( spawnsName != "" ) ? spawnsName : ( ( byName != "" ) ? byName : "-" ) ;
}
$5 == memberName {
	## A restarted run keeps its session's own name for its record and store, its spawn id being new: the record that exists names the run.
	recordPath = spawnedDir "/" $1 "/" $8 ".spawn.md" ;
	spawnId = ( ( getline recordProbe < recordPath ) >= 0 ) ? $8 : $2 ; close( recordPath ) ;
	itemName = $18 ; sessionId = $2 ;
	if ( itemName == "-" ) { itemName = recordItem( spawnedDir "/" $1 "/" spawnId ".spawn.md" ) ; }
	if ( itemName == "-" ) { next ; }
	runList[++runCount] = spawnId ; runItem[spawnId] = itemName ; runSession[spawnId] = sessionId ;
}
END {
	for ( runIndex = 1 ; runIndex <= runCount ; runIndex++ ) {
		spawnId = runList[runIndex] ; sessionId = runSession[spawnId] ;
		cowSession = ( ( sessionId in runItem ) && runItem[sessionId] == runItem[spawnId] ) ? "-" : sessionId ;
		print "run\t" spawnId "\t" runItem[spawnId] "\t" cowSession ;
	}
}
