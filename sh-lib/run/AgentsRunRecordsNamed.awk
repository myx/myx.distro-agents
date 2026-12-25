## Takes spawn record paths, one a line; gives `<record name> <pid> <start>` of the first `run-process: <pid> <start>` line of the frontmatter of each
## record that names one. A record that names none, or a pid that is no number, gives nothing.
{
	recordPath = $0 ; if ( recordPath == "" ) { next ; }
	recordName = recordPath ; sub( /.*\//, "", recordName ) ; sub( /[.]spawn[.]md$/, "", recordName ) ;
	fenceCount = 0 ; recordLine = "" ; runPid = "" ; runStart = "" ;
	while ( ( getline recordLine < recordPath ) > 0 ) {
		if ( recordLine == "---" ) { if ( ++fenceCount > 1 ) { break ; } continue ; }
		if ( fenceCount == 1 && index( recordLine, "run-process: " ) == 1 ) {
			recordLine = substr( recordLine, 14 ) ;
			runPid = recordLine ; sub( / .*$/, "", runPid ) ;
			runStart = substr( recordLine, length( runPid ) + 2 ) ;
			break ;
		}
	}
	close( recordPath ) ;
	if ( runPid !~ /^[0-9]+$/ || runStart == "" ) { next ; }
	print recordName, runPid, runStart ;
}
