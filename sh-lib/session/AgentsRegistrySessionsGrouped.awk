#!/usr/bin/env awk
# Groups AgentsToolsRegistryRenderSpawnedSessions rows by session-id. -v filterState=<state|empty>.
$1 == "" { next ; }
{
	sessionId = $2 ; workspaceName = $11 ; hostName = $4 ; ownerName = $5 ; threadId = $10 ; stateName = $13
	if ( !(sessionId in sessionSeen) ) { sessionOrder[++orderTotal] = sessionId ; sessionSeen[sessionId] = 1 ; }
	rowCount[sessionId]++
	if ( workspaceOf[sessionId] == "" ) { workspaceOf[sessionId] = workspaceName ; }
	else if ( workspaceOf[sessionId] != workspaceName ) { workspaceOf[sessionId] = "mixed" ; }
	if ( hostOf[sessionId] == "" ) { hostOf[sessionId] = hostName ; }
	else if ( hostOf[sessionId] != hostName ) { hostOf[sessionId] = "mixed" ; }
	if ( threadId != "-" && threadOf[sessionId] == "" ) { threadOf[sessionId] = threadId ; }
	if ( index( "," ownerSeen[sessionId] "," , "," ownerName "," ) == 0 ) {
		ownerSeen[sessionId] = ( ownerSeen[sessionId] == "" ) ? ownerName : ownerSeen[sessionId] "," ownerName
	}
	if ( $12 == "running" ) { runningSeen[sessionId] = 1 ; }
	stateKey = sessionId SUBSEP stateName
	stateCount[stateKey]++
	if ( !(stateName in stateSeen) ) { stateOrder[++stateTotal] = stateName ; stateSeen[stateName] = 1 ; }
}
END {
	if ( orderTotal == 0 ) { print "**NOTE:** no spawned sessions -- the sandbox root exists and holds none" ; exit ; }
	printedTotal = 0
	for ( orderAt = 1 ; orderAt <= orderTotal ; orderAt++ ) {
		sessionId = sessionOrder[orderAt]
		# running keeps the sessions with a run that has a process here, and the ones with a waiting row too -- a waiting agent is still in flight.
		if ( filterState == "running" ) {
			if ( !( sessionId in runningSeen ) && !( (sessionId SUBSEP "waiting") in stateCount ) && !( (sessionId SUBSEP "ready") in stateCount ) ) { continue ; }
		} else if ( filterState != "" && !( (sessionId SUBSEP filterState) in stateCount ) ) { continue ; }
		printedTotal++
		stateTally = ""
		for ( stateAt = 1 ; stateAt <= stateTotal ; stateAt++ ) {
			stateNow = stateOrder[stateAt]
			stateKey = sessionId SUBSEP stateNow
			if ( stateKey in stateCount ) {
				stateTally = ( stateTally == "" ) ? stateNow "=" stateCount[stateKey] : stateTally "," stateNow "=" stateCount[stateKey]
			}
		}
		threadVal = ( threadOf[sessionId] == "" ) ? "-" : threadOf[sessionId]
		printf "%s %s %s %s %s %s %s\n", sessionId, workspaceOf[sessionId], hostOf[sessionId], ownerSeen[sessionId], rowCount[sessionId], threadVal, stateTally
	}
	if ( printedTotal == 0 ) { print "**NOTE:** no sessions match this view's own state filter -- other spawned sessions exist, filtered out here" ; }
}
