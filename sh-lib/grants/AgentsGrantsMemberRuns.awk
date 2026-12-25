## Takes the spawned-sessions registry, -v memberName and -v spawnedDir (the sandboxes folder); gives `run TAB <run id, the name of its record and store> TAB <item> TAB <coworking session, or ->` for each run of
## that member that works an item. The coworking session reads `-` where one of these very runs started it.
$5 == memberName && $18 != "-" {
	## A restarted run keeps its session's own name for its record and store, its spawn id being new: the record that exists names the run.
	recordPath = spawnedDir "/" $1 "/" $8 ".spawn.md" ;
	spawnId = ( ( getline recordProbe < recordPath ) >= 0 ) ? $8 : $2 ; close( recordPath ) ;
	itemName = $18 ; sessionId = $2 ;
	runList[++runCount] = spawnId ; runItem[spawnId] = itemName ; runSession[spawnId] = sessionId ;
}
END {
	for ( runIndex = 1 ; runIndex <= runCount ; runIndex++ ) {
		spawnId = runList[runIndex] ; sessionId = runSession[spawnId] ;
		cowSession = ( ( sessionId in runItem ) && runItem[sessionId] == runItem[spawnId] ) ? "-" : sessionId ;
		print "run\t" spawnId "\t" runItem[spawnId] "\t" cowSession ;
	}
}
