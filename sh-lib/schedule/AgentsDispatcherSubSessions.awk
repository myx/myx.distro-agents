## Takes the spawn records and -v wantSession; gives the ids of the sub-sessions of that session, one a line: a session whose founding run was spawned by a run of the
## wanted session, read from the run tree of the records (parent-spawn-id) to any depth. The wanted session itself is not printed.
FNR == 1 { inFront = 0 ; recSession = "" ; recSpawn = "" ; recParent = "" ; }
$0 == "---" {
	inFront++ ;
	if ( inFront == 2 && recSpawn != "" ) { spawnSession[recSpawn] = recSession ; spawnParent[recSpawn] = recParent ; }
	next ;
}
inFront == 1 && index( $0, "session-id: " ) == 1 { recSession = substr( $0, 13 ) ; }
inFront == 1 && index( $0, "spawn-id: " ) == 1 { recSpawn = substr( $0, 11 ) ; }
inFront == 1 && index( $0, "parent-spawn-id: " ) == 1 { recParent = substr( $0, 18 ) ; }
END {
	for (spawnKey in spawnSession) if (spawnSession[spawnKey] == wantSession) rootMap[spawnKey] = 1 ;
	changedFlag = 1 ;
	while ( changedFlag ) {
		changedFlag = 0 ;
		for (spawnKey in spawnParent) if ( !( spawnKey in rootMap ) && ( spawnParent[spawnKey] in rootMap ) ) { rootMap[spawnKey] = 1 ; changedFlag = 1 ; }
	}
	printedMap[wantSession] = 1 ;
	for (spawnKey in rootMap) if ( spawnSession[spawnKey] != "" && !( spawnSession[spawnKey] in printedMap ) ) printedMap[spawnSession[spawnKey]] = 1 ;
	for (sessionKey in printedMap) if (sessionKey != wantSession) print sessionKey ;
}
