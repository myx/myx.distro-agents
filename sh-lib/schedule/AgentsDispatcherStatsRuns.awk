# AgentsDispatcherStatsRuns.awk -- F7.11: the runs row of the stats store, derived from the run records. -v listFile=<file> names the records to read, one path a line,
# so that no argument list limits it; -v tokenRowsFile=<file> names the token sums the session store reported, `<id><TAB><in><TAB><cache-read><TAB><cache-write><TAB><out>`
# a line, the running sum kept in the folder of a session's id: a run takes its own id's, and the record named after its session that session's too. One TAB-separated row for each record:
#   run session member routine status started-at resolved-at day workspace executing paying preset credential in cache-read cache-write out exit-code
# An empty or absent field is `-`, absent tokens are 0. The day is the date part of started-at as the record writes it. The run is the record's `spawn-id:`
# (its file name without .spawn.md where it has none). Nothing is read from anywhere else.

function baseName(filePath,    partList, entryCount) { entryCount = split(filePath, partList, "/") ; return partList[entryCount] ; }
function dashEmpty(fieldText) { return ( fieldText == "" ) ? "-" : fieldText ; }
function readTokens(filePath,    lineText, atPos) {
	while ( ( getline lineText < filePath ) > 0 ) {
		atPos = index( lineText, "\t" )
		if ( atPos == 0 ) { continue ; }
		tokenSums[substr( lineText, 1, atPos - 1 )] = substr( lineText, atPos + 1 )
	}
	close( filePath )
}
function readRecord(filePath,    lineText, frontState, runId, sessionId, memberName, routineName, runStatus, startedAt, resolvedAt, workspaceName, executingName, payingName, presetName, credentialName, exitCode, atPos, recordKey, recordValue, startDay, tokenText, firstFlag, ownWords, sessionWords) {
	frontState = 0 ; firstFlag = 1
	while ( ( getline lineText < filePath ) > 0 ) {
		if ( firstFlag ) { firstFlag = 0 ; if ( lineText == "---" ) { frontState = 1 ; } ; continue ; }
		if ( frontState != 1 ) { break ; }
		if ( lineText == "---" ) { break ; }
		atPos = index( lineText, ": " )
		if ( atPos == 0 ) { continue ; }
		recordKey = substr( lineText, 1, atPos - 1 ) ; recordValue = substr( lineText, atPos + 2 )
		if ( recordKey == "spawn-id" ) { runId = recordValue ; }
		else if ( recordKey == "session-id" ) { sessionId = recordValue ; }
		else if ( recordKey == "owner" ) { memberName = recordValue ; }
		else if ( recordKey == "routine" ) { routineName = recordValue ; }
		else if ( recordKey == "status" ) { runStatus = recordValue ; }
		else if ( recordKey == "started-at" ) { startedAt = recordValue ; }
		else if ( recordKey == "resolved-at" ) { resolvedAt = recordValue ; }
		else if ( recordKey == "workspace" ) { workspaceName = recordValue ; }
		else if ( recordKey == "executing-workspace" ) { executingName = recordValue ; }
		else if ( recordKey == "paying-workspace" ) { payingName = recordValue ; }
		else if ( recordKey == "preset" ) { presetName = recordValue ; }
		else if ( recordKey == "credential" ) { credentialName = recordValue ; }
		else if ( recordKey == "exit-code" ) { exitCode = recordValue ; }
	}
	close( filePath )
	if ( runId == "" ) { runId = baseName( filePath ) ; sub( /\.spawn\.md$/, "", runId ) ; }
	startDay = substr( startedAt, 1, 10 ) ; if ( startDay !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ ) { startDay = "-" ; }
	tokenText = ( runId in tokenSums ) ? tokenSums[runId] : "0\t0\t0\t0"
	## A session's own sum is taken once, by the record named after the session: the one a refresh reads again when that sum moves.
	if ( sessionId != "" && sessionId != runId && ( sessionId in tokenSums ) && baseName( filePath ) == sessionId ".spawn.md" ) {
		split( tokenText, ownWords, "\t" ) ; split( tokenSums[sessionId], sessionWords, "\t" )
		tokenText = sprintf( "%.0f\t%.0f\t%.0f\t%.0f", ownWords[1] + sessionWords[1], ownWords[2] + sessionWords[2], ownWords[3] + sessionWords[3], ownWords[4] + sessionWords[4] )
	}
	printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", runId, dashEmpty( sessionId ), dashEmpty( memberName ), dashEmpty( routineName ), dashEmpty( runStatus ), dashEmpty( startedAt ), dashEmpty( resolvedAt ), startDay, dashEmpty( workspaceName ), dashEmpty( executingName ), dashEmpty( payingName ), dashEmpty( presetName ), dashEmpty( credentialName ), tokenText, dashEmpty( exitCode )
}
BEGIN {
	if ( tokenRowsFile != "" ) { readTokens( tokenRowsFile ) ; }
	entryCount = 0
	while ( ( getline filePath < listFile ) > 0 ) {
		if ( filePath == "" ) { continue ; }
		recordPaths[++entryCount] = filePath
	}
	close( listFile )
	for ( atPos = 1 ; atPos <= entryCount ; atPos++ ) { readRecord( recordPaths[atPos] ) ; }
	exit
}
