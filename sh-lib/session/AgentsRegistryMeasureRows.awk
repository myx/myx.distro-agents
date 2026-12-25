#!/usr/bin/env awk
## Takes the spawned-sessions registry and, from the environment, MDAT_REGISTRY_RUNNING, _OPEN, _BACKSLASH_OPEN, _STARTING,
## _RECORDS, _HOST, _FILTER, _COLUMNS and _AGENTS; prints `A<any row>`, then `R ` rows and `D ` rows, live and state measured.
## A run of this host is alive by the one rule: a process of the list runs as it,
## or the process its record names as the one its launch started is still that same
## process. The second half is what AgentsToolsRunRecorded answers for
## one record, read here for every record of them and compared against one ps.
function deadNames( sessionId, runId,   deadFile, deadLine, deadFields, deadCount ) {
	if ( sessionId == "" || sessionId == "-" || runId == "" || runId == "-" ) return 0 ;
	if ( ! ( sessionId in deadRead ) ) {
		deadRead[sessionId] = 1 ; deadRuns[sessionId] = " " ;
		deadFile = agentsDir "/sessions/" sessionId "/control/dead" ;
		while ( ( getline deadLine < deadFile ) > 0 ) {
			sub( /^[ \t]+/, "", deadLine ) ;
			deadCount = split( deadLine, deadFields, /[ \t]+/ ) ;
			if ( deadCount >= 1 && deadFields[1] != "" ) { deadRuns[sessionId] = deadRuns[sessionId] deadFields[1] " " ; }
		}
		close( deadFile ) ;
	}
	return index( deadRuns[sessionId], " " runId " " ) > 0 ;
}
## Whether control/closed of the session names the run: its ending was ordered.
function closedNames( sessionId, runId,   closedFile, closedLine, closedFields, closedCount ) {
	if ( sessionId == "" || sessionId == "-" ) return 0 ;
	if ( runId == "" || runId == "-" ) runId = sessionId ;
	if ( ! ( sessionId in closedRead ) ) {
		closedRead[sessionId] = 1 ; closedRuns[sessionId] = " " ;
		closedFile = agentsDir "/sessions/" sessionId "/control/closed" ;
		while ( ( getline closedLine < closedFile ) > 0 ) {
			sub( /^[ \t]+/, "", closedLine ) ;
			closedCount = split( closedLine, closedFields, /[ \t]+/ ) ;
			if ( closedCount >= 1 && closedFields[1] != "" ) { closedRuns[sessionId] = closedRuns[sessionId] closedFields[1] " " ; }
		}
		close( closedFile ) ;
	}
	return index( closedRuns[sessionId], " " runId " " ) > 0 ;
}
## WHAT A LIVE RUN IS DOING, from its own mark: `thinking`, `tool`, `waiting`, `ready`, `idling` or `busy`.
## A run whose mark is missing or unreadable is thinking, never a stale word.
function activityOf( rowSpawn,   actPath, actLine, actWord ) {
	if ( rowSpawn == "" || rowSpawn == "-" || rowSpawn ~ /\// ) return "thinking" ;
	actPath = agentsDir "/sessions/" rowSpawn "/activity" ;
	actLine = "" ;
	if ( ( getline actLine < actPath ) < 0 ) { close( actPath ) ; return "thinking" ; }
	close( actPath ) ;
	actWord = actLine ;
	sub( /^[^ ]* [^ ]* /, "", actWord ) ;
	if ( actWord == "tool Wait" ) return "ready" ;
	if ( actWord ~ /^tool (AskQuestion|ConfirmReadback|EscalateDecision|RequestPermission|ProposeApprove)$/ ) return "waiting" ;
	if ( actWord == "idle" ) return "idling" ;
	if ( actWord == "busy" ) return "busy" ;
	if ( actWord ~ /^tool / ) return "tool" ;
	return "thinking" ;
}
## WHETHER A RUN IS PARKED, by the file the harness left under the id it holds, and by
## the same file under the session id the record also carries, which a coworking member differs in.
function parkedOf( rowSpawn, rowSession,   parkedAt, parkedKey, parkedLine ) {
	for ( parkedAt = 1 ; parkedAt <= 2 ; parkedAt++ ) {
		parkedKey = ( parkedAt == 1 ) ? rowSpawn : rowSession ;
		if ( parkedKey == "" || parkedKey == "-" || parkedKey ~ /\// ) continue ;
		if ( ! ( parkedKey in parkedSeen ) ) {
			parkedSeen[parkedKey] = "no" ;
			parkedLine = "" ;
			if ( ( getline parkedLine < ( agentsDir "/sessions/" parkedKey "/parked" ) ) >= 0 ) { parkedSeen[parkedKey] = "yes" ; }
			close( agentsDir "/sessions/" parkedKey "/parked" ) ;
		}
		if ( parkedSeen[parkedKey] == "yes" ) return 1 ;
	}
	return 0 ;
}
## WHETHER A LIVE RUN IS HELD BY A PAUSE, by the flag under the id it holds and under the
## session id its record also carries, the same two the park mark is looked for at.
function pausedOf( rowSpawn, rowSession,   pausedAt, pausedKey, pausedLine ) {
	for ( pausedAt = 1 ; pausedAt <= 2 ; pausedAt++ ) {
		pausedKey = ( pausedAt == 1 ) ? rowSpawn : rowSession ;
		if ( pausedKey == "" || pausedKey == "-" || pausedKey ~ /\// ) continue ;
		if ( ! ( pausedKey in pausedSeen ) ) {
			pausedSeen[pausedKey] = "no" ;
			pausedLine = "" ;
			if ( ( getline pausedLine < ( agentsDir "/sessions/" pausedKey "/paused" ) ) >= 0 ) { pausedSeen[pausedKey] = "yes" ; }
			close( agentsDir "/sessions/" pausedKey "/paused" ) ;
		}
		if ( pausedSeen[pausedKey] == "yes" ) return 1 ;
	}
	return 0 ;
}
## A RUN THE CONSOLE ENDED IS FINISHED, NEVER FAILED: the kill writes the two kill marks on the
## record before it signals, and the shell that closes it leaves the word a start that died on its own leaves.
## The mark decides, and it is read from the record the store of this row holds.
function killedOf( killedTracking, runId, sessionId,   killedPath, killedLine, killedFence, killedHit ) {
	if ( killedTracking == "" || killedTracking == "-" ) return 0 ;
	if ( runId == "" || runId == "-" ) runId = sessionId ;
	if ( runId == "" || runId == "-" ) return 0 ;
	if ( ( killedTracking "/" runId ) in killedSeen ) return killedSeen[killedTracking "/" runId] ;
	killedHit = 0 ; killedFence = 0 ;
	killedPath = agentsDir "/spawned/" killedTracking "/" runId ".spawn.md" ;
	while ( ( getline killedLine < killedPath ) > 0 ) {
		if ( killedLine == "---" ) { if ( ++killedFence > 1 ) break ; continue ; }
		if ( killedFence == 1 && killedLine ~ /^killed-(by|at): ./ ) { killedHit = 1 ; break ; }
	}
	close( killedPath ) ;
	killedSeen[killedTracking "/" runId] = killedHit ;
	return killedHit ;
}
## The state a row comes to, exactly as AgentsToolsRunDeriveStateFromSet gives it.
function derivedOf( rowStatus, rowLive, rowSession, rowSpawn ) {
	## A run not running that control/closed names is finished, before any other mark is read.
	if ( rowLive != "running" && closedNames( rowSession, rowSpawn ) ) { return "finished" ; }
	## A parked run is neither running nor finished, unless it is live: the liveness
	## check comes first, and the mark is looked for at both of the two ids the run carries.
	if ( rowLive != "running" && parkedOf( rowSpawn, rowSession ) ) { return "parked" ; }
	## A run a pause holds reads `paused` whatever its activity word says.
	if ( rowLive == "running" && pausedOf( rowSpawn, rowSession ) ) { return "paused" ; }
	if ( rowLive != "running" && rowStatus == "spawn-failed" && killedOf( trackingName, rowSpawn, sessionId ) ) { return "finished" ; }
	if ( rowStatus == "spawn-starting" ) { return "starting" ; }
	if ( rowStatus == "spawn-failed" || rowStatus == "spawn-succeeded" ) {
		if ( rowLive == "running" ) return activityOf( rowSpawn ) ;
		if ( deadNames( rowSession, rowSpawn ) ) return "failed" ;
		return ( rowStatus == "spawn-failed" ) ? "failed" : "finished" ;
	}
	if ( rowStatus == "spawn-ended-without-close" ) {
		if ( rowLive == "running" ) return activityOf( rowSpawn ) ;
		return deadNames( rowSession, rowSpawn ) ? "failed" : "finished" ;
	}
	if ( rowLive == "remote" ) return "unclosed" ;
	if ( rowLive == "running" ) return activityOf( rowSpawn ) ;
	## A RUN WITH NO LIVE PROCESS NEVER READS waiting: an open ask of the session does not make a dead run wait,
	## it leaves the run unclosed, and the ask stands on the session. The open-ask sets stay for the session row.
	return "unclosed" ;
}
## The routine a run started from: the first record of its spawn, and the first
## `routine: ` line of that record frontmatter, as the awk this replaces read it.
function routineOf( rowSpawn,   recordPath, recordLine, fenceCount ) {
	if ( rowSpawn == "" || rowSpawn == "-" ) return "" ;
	if ( rowSpawn in routineSeen ) return routineSeen[rowSpawn] ;
	routineSeen[rowSpawn] = "" ;
	recordPath = recordByName[rowSpawn ".spawn.md"] ;
	if ( recordPath != "" ) {
		fenceCount = 0 ;
		while ( ( getline recordLine < recordPath ) > 0 ) {
			if ( recordLine == "---" ) { if ( ++fenceCount > 1 ) break ; continue ; }
			if ( fenceCount == 1 && index( recordLine, "routine: " ) == 1 ) { routineSeen[rowSpawn] = substr( recordLine, 10 ) ; break ; }
		}
		close( recordPath ) ;
	}
	return routineSeen[rowSpawn] ;
}
BEGIN {
	runSet = ENVIRON["MDAT_REGISTRY_RUNNING"] ;
	openSet = ENVIRON["MDAT_REGISTRY_OPEN"] ;
	backslashSet = ENVIRON["MDAT_REGISTRY_BACKSLASH_OPEN"] ;
	startingKeys = " " ENVIRON["MDAT_REGISTRY_STARTING"] ;
	startingAsked = ( ENVIRON["MDAT_REGISTRY_STARTING"] != " " ) ;
	## The records indexed once by file name, the first of a name standing: a row looks its record up, never scans them.
	pathTotal = split( ENVIRON["MDAT_REGISTRY_RECORDS"], pathList, "\n" ) ;
	for ( pathAt = 1 ; pathAt <= pathTotal ; pathAt++ ) {
		recordBase = pathList[pathAt] ; sub( /.*\//, "", recordBase ) ;
		if ( recordBase != "" && ! ( recordBase in recordByName ) ) { recordByName[recordBase] = pathList[pathAt] ; }
	}
	thisHost = ENVIRON["MDAT_REGISTRY_HOST"] ;
	filterSession = ENVIRON["MDAT_REGISTRY_FILTER"] ;
	statusFilter = ENVIRON["MDAT_REGISTRY_STATUS"] ;
	storedColumns = ENVIRON["MDAT_REGISTRY_COLUMNS"] ;
	agentsDir = ENVIRON["MDAT_REGISTRY_AGENTS"] ;
}
{
	if ( NF == 0 ) next ;
	if ( statusFilter != "" && $6 != statusFilter ) next ;
	anyRow = 1 ;
	trackingName = $1 ; sessionId = $2 ; parentRun = $3 ; rowHost = $4 ; ownerName = $5 ;
	rowStatus = $6 ; exitCode = $7 ; rowSpawn = $8 ; agentLog = $9 ; sessionThread = $10 ;
	workspaceName = ( NF >= 11 ) ? $11 : "" ;
	startedAt = ( NF >= 12 ) ? $12 : "" ; resolvedAt = ( NF >= 13 ) ? $13 : "" ; sessionComment = ( NF >= 14 ) ? $14 : "" ;
	stateWord = ( NF >= 15 ) ? $15 : "" ; stateAt = ( NF >= 16 ) ? $16 : "" ; refusedCount = ( NF >= 17 ) ? $17 : "" ;
	## More words than columns: a sandbox folder named with a space. Its words stay
	## together as they always did, so no reader takes it for a row of thirteen columns.
	## The registry stores eighteen columns: the last, the item a run was spawned by, is not measured here.
	if ( NF > 18 ) {
		workspaceName = workspaceName " " startedAt " " resolvedAt " " sessionComment " " stateWord " " stateAt " " refusedCount ;
		for ( extraAt = 18 ; extraAt <= NF ; extraAt++ ) { workspaceName = workspaceName " " $extraAt ; }
	}
	if ( rowSpawn == "-" ) { rowLive = "unknown" ; }
	else if ( rowHost == "-" ) { rowLive = "unknown" ; }
	else if ( rowHost != thisHost ) { rowLive = "remote" ; }
	else if ( rowSpawn == "" ) { rowLive = "running" ; }
	else { rowLive = ( index( runSet, "\n" rowSpawn "\n" ) > 0 ) ? "running" : "gone" ; }
	## A row whose launch never wrote its record has no session id but its tracking name, which the list shows and a close names.
	derivedState = derivedOf( rowStatus, rowLive, ( sessionId == "-" || sessionId == "" ) ? trackingName : sessionId, rowSpawn ) ;
	if ( derivedState == "unclosed" && startingAsked ) {
		if ( index( startingKeys, " work-duty." ownerName " " ) > 0 ) { derivedState = "starting" ; }
		else {
			startingRoutine = routineOf( rowSpawn ) ;
			if ( startingRoutine != "" && startingRoutine !~ /[.]work-duty[.]routine[.]md$/ && index( startingKeys, " " startingRoutine " " ) > 0 ) { derivedState = "starting" ; }
		}
	}
	if ( derivedState == "unclosed" && stateWord == "starting" ) { derivedState = "starting" ; }
	if ( filterSession != "" && sessionId != filterSession ) next ;
	if ( storedColumns == "16" ) { statedColumns = " " ( ( stateWord == "" ) ? "-" : stateWord ) " " ( ( stateAt == "" ) ? "-" : stateAt ) ; }
	else if ( storedColumns == "17" ) { statedColumns = " " ( ( stateWord == "" ) ? "-" : stateWord ) " " ( ( stateAt == "" ) ? "-" : stateAt ) " " ( ( refusedCount == "" ) ? "-" : refusedCount ) ; }
	else { statedColumns = "" ; }
	printRow[++rowTotal] = "R " trackingName " " sessionId " " parentRun " " rowHost " " ownerName " " rowStatus " " exitCode " " rowSpawn " " agentLog " " sessionThread " " workspaceName " " rowLive " " derivedState ;
	printDated[++datedTotal] = "D " trackingName " " sessionId " " parentRun " " rowHost " " ownerName " " rowStatus " " exitCode " " rowSpawn " " agentLog " " sessionThread " " workspaceName " " rowLive " " derivedState " " ( ( startedAt == "" ) ? "-" : startedAt ) " " ( ( resolvedAt == "" ) ? "-" : resolvedAt ) " " ( ( sessionComment == "" ) ? "-" : sessionComment ) statedColumns ;
}
## One line a row, its first word the block it belongs to: the thirteen words, or the
## same row with the columns the manager list reads after them.
END {
	print "A" ( anyRow ? "true" : "false" ) ;
	for ( rowAt = 1 ; rowAt <= rowTotal ; rowAt++ ) { print printRow[rowAt] ; }
	for ( datedAt = 1 ; datedAt <= datedTotal ; datedAt++ ) { print printDated[datedAt] ; }
}
