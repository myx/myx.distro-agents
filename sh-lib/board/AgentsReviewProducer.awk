## Takes the paths of spawn records, one a line. Gives the `routine:` of the newest `started-at:` record whose routine is no
## verify routine, or an empty line; only each record's front matter is read.
{
	recordPath = $0 ; startedAt = "" ; routineName = "" ; lineAt = 0 ;
	while ( ( getline recordLine < recordPath ) > 0 ) {
		if ( ++lineAt > 1 && recordLine == "---" ) { break ; }
		if ( index( recordLine, "started-at: " ) == 1 ) { startedAt = substr( recordLine, 13 ) ; }
		if ( index( recordLine, "routine: " ) == 1 ) { routineName = substr( recordLine, 10 ) ; }
	}
	close( recordPath ) ;
	if ( startedAt == "" || routineName == "" || routineName ~ /[.]verify[.]routine[.]md$/ ) { next ; }
	if ( ( startedAt "\t" routineName ) > newestRow ) { newestRow = startedAt "\t" routineName ; newestRoutine = routineName ; }
}
END { print newestRoutine ; }
