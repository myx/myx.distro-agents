# AgentsDispatcherStatsRoll.awk -- F7.11: the two summaries of the stats store, rolled from its runs rows (AgentsDispatcherStatsRuns.awk's columns), -v wantStore=:
#   routines  one row for each routine, the routine being the entity and its runs attached:
#             routine runs succeeded failed running last-run-at last-run-status last-succeeded-at in cache-read cache-write out members
#             WHEN IT LAST SUCCEEDED is not when it last ran: a routine failing every night still has a recent run. A run succeeded with
#             `spawn-succeeded`, failed with `spawn-failed`, is running with `spawn-started`; any other status counts in runs only.
#   tokens    one row for each day, member, routine, preset and credential: day member routine preset credential runs in cache-read cache-write out
# The order of the rows is the caller's (sort). Times are compared as written, to the minute.

function minuteStamp(stampText) { return substr( stampText, 1, 16 ) ; }
BEGIN { FS = "\t" ; OFS = "\t" ; }
{
	runId = $1 ; memberName = $3 ; routineName = $4 ; runStatus = $5 ; startedAt = $6 ; runDay = $8 ; presetName = $12 ; credentialName = $13
	inTokens = $14 + 0 ; cacheReadTokens = $15 + 0 ; cacheWriteTokens = $16 + 0 ; outTokens = $17 + 0
	if ( wantStore == "tokens" ) {
		rowKey = runDay OFS memberName OFS routineName OFS presetName OFS credentialName
		tRuns[rowKey]++ ; tIn[rowKey] += inTokens ; tCr[rowKey] += cacheReadTokens ; tCw[rowKey] += cacheWriteTokens ; tOut[rowKey] += outTokens
		next
	}
	rRuns[routineName]++ ; rIn[routineName] += inTokens ; rCr[routineName] += cacheReadTokens ; rCw[routineName] += cacheWriteTokens ; rOut[routineName] += outTokens
	if ( runStatus == "spawn-succeeded" ) { rOk[routineName]++ ; } else if ( runStatus == "spawn-failed" ) { rBad[routineName]++ ; } else if ( runStatus == "spawn-started" ) { rRun[routineName]++ ; }
	if ( startedAt != "-" && minuteStamp( startedAt ) >= rLast[routineName] ) { rLast[routineName] = minuteStamp( startedAt ) ; rLastStatus[routineName] = runStatus ; }
	if ( runStatus == "spawn-succeeded" && startedAt != "-" && minuteStamp( startedAt ) >= rLastOk[routineName] ) { rLastOk[routineName] = minuteStamp( startedAt ) ; }
	if ( index( "," rMembers[routineName] ",", "," memberName "," ) == 0 ) { rMembers[routineName] = rMembers[routineName] ( rMembers[routineName] == "" ? "" : "," ) memberName ; }
}
END {
	if ( wantStore == "tokens" ) {
		for ( rowKey in tRuns ) { print rowKey, tRuns[rowKey], tIn[rowKey], tCr[rowKey], tCw[rowKey], tOut[rowKey] ; }
		exit
	}
	for ( routineName in rRuns ) {
		print routineName, rRuns[routineName], rOk[routineName] + 0, rBad[routineName] + 0, rRun[routineName] + 0, ( rLast[routineName] == "" ? "-" : rLast[routineName] ), ( rLast[routineName] == "" ? "-" : rLastStatus[routineName] ), ( rLastOk[routineName] == "" ? "-" : rLastOk[routineName] ), rIn[routineName], rCr[routineName], rCw[routineName], rOut[routineName], rMembers[routineName]
	}
}
