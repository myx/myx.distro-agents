# AgentsDispatcherStatsRuns.awk -- F7.11: the runs row of the stats store, derived from the run records. -v listFile=<file> names the records to read, one path a line,
# so that no argument list limits it; -v tokenRowsFile=<file> names the token sums the session store reported, `<id><TAB><in><TAB><cache-read><TAB><cache-write><TAB><out>`
# a line, the running sum kept in the folder of a session's id: a run takes its own id's, and the record named after its session that session's too. One TAB-separated row for each record:
#   run session member routine status started-at resolved-at day workspace executing paying preset credential in cache-read cache-write out exit-code
# An empty or absent field is `-`, absent tokens are 0. The day is the date part of started-at as the record writes it. The run is the record's `spawn-id:`
# (its file name without .spawn.md where it has none). Nothing is read from anywhere else.

function base(path,    parts, count) { count = split(path, parts, "/") ; return parts[count] ; }
function dash(text) { return ( text == "" ) ? "-" : text ; }
function readTokens(path,    line, at) {
	while ( ( getline line < path ) > 0 ) {
		at = index( line, "\t" )
		if ( at == 0 ) { continue ; }
		tok[substr( line, 1, at - 1 )] = substr( line, at + 1 )
	}
	close( path )
}
function readRecord(path,    line, front, run, session, member, routine, status, started, resolved, workspace, executing, paying, preset, credential, exitCode, at, key, value, day, tokenText, first, ownWords, sessionWords) {
	front = 0 ; first = 1
	while ( ( getline line < path ) > 0 ) {
		if ( first ) { first = 0 ; if ( line == "---" ) { front = 1 ; } ; continue ; }
		if ( front != 1 ) { break ; }
		if ( line == "---" ) { break ; }
		at = index( line, ": " )
		if ( at == 0 ) { continue ; }
		key = substr( line, 1, at - 1 ) ; value = substr( line, at + 2 )
		if ( key == "spawn-id" ) { run = value ; }
		else if ( key == "session-id" ) { session = value ; }
		else if ( key == "owner" ) { member = value ; }
		else if ( key == "routine" ) { routine = value ; }
		else if ( key == "status" ) { status = value ; }
		else if ( key == "started-at" ) { started = value ; }
		else if ( key == "resolved-at" ) { resolved = value ; }
		else if ( key == "workspace" ) { workspace = value ; }
		else if ( key == "executing-workspace" ) { executing = value ; }
		else if ( key == "paying-workspace" ) { paying = value ; }
		else if ( key == "preset" ) { preset = value ; }
		else if ( key == "credential" ) { credential = value ; }
		else if ( key == "exit-code" ) { exitCode = value ; }
	}
	close( path )
	if ( run == "" ) { run = base( path ) ; sub( /\.spawn\.md$/, "", run ) ; }
	day = substr( started, 1, 10 ) ; if ( day !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ ) { day = "-" ; }
	tokenText = ( run in tok ) ? tok[run] : "0\t0\t0\t0"
	## A session's own sum is taken once, by the record named after the session: the one a refresh reads again when that sum moves.
	if ( session != "" && session != run && ( session in tok ) && base( path ) == session ".spawn.md" ) {
		split( tokenText, ownWords, "\t" ) ; split( tok[session], sessionWords, "\t" )
		tokenText = sprintf( "%.0f\t%.0f\t%.0f\t%.0f", ownWords[1] + sessionWords[1], ownWords[2] + sessionWords[2], ownWords[3] + sessionWords[3], ownWords[4] + sessionWords[4] )
	}
	printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", run, dash( session ), dash( member ), dash( routine ), dash( status ), dash( started ), dash( resolved ), day, dash( workspace ), dash( executing ), dash( paying ), dash( preset ), dash( credential ), tokenText, dash( exitCode )
}
BEGIN {
	if ( tokenRowsFile != "" ) { readTokens( tokenRowsFile ) ; }
	count = 0
	while ( ( getline path < listFile ) > 0 ) {
		if ( path == "" ) { continue ; }
		records[++count] = path
	}
	close( listFile )
	for ( at = 1 ; at <= count ; at++ ) { readRecord( records[at] ) ; }
	exit
}
