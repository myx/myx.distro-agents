## Takes the spawned-sessions registry and -v memberName; gives `run TAB <spawn id> TAB <item> TAB <coworking session, or ->` for each run of
## that member that works an item. The coworking session reads `-` where one of these very runs started it.
$5 == memberName && $18 != "-" {
	spawnId = $8 ; itemName = $18 ; sessionId = $2 ;
	runList[++runCount] = spawnId ; runItem[spawnId] = itemName ; runSession[spawnId] = sessionId ;
}
END {
	for ( runIndex = 1 ; runIndex <= runCount ; runIndex++ ) {
		spawnId = runList[runIndex] ; sessionId = runSession[spawnId] ;
		cowSession = ( ( sessionId in runItem ) && runItem[sessionId] == runItem[spawnId] ) ? "-" : sessionId ;
		print "run\t" spawnId "\t" runItem[spawnId] "\t" cowSession ;
	}
}
