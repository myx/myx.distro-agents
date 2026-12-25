## Takes on standard input a line `<last write, epoch> <path>` for each record, then a line `=`, and the record files as arguments, with -v keyList (the keys asked, space separated), -v ageBound, -v nowEpoch and -v startedList (the started record paths, space separated).
## Gives `<sandbox> TAB <record name> TAB <last write> TAB <value>...` for each record: the first value of each key asked in its front matter, empty where it has none. A record closed more than ageBound seconds ago and not started is not read.
function flushRecord() {
	if ( recordPath == "" ) { return ; }
	recordName = recordPath ; sub( /.*\//, "", recordName ) ; sub( /\.spawn\.md$/, "", recordName ) ;
	sandboxName = recordPath ; sub( /\/[^\/]*$/, "", sandboxName ) ; sub( /.*\//, "", sandboxName ) ;
	rowLine = sandboxName "\t" recordName "\t" ( recordPath in writtenAt ? writtenAt[recordPath] : "" ) ;
	for ( loopIndex = 1 ; loopIndex <= keyCount ; loopIndex++ ) { rowLine = rowLine "\t" ( loopIndex in keyValue ? keyValue[loopIndex] : "" ) ; }
	print rowLine ;
	split( "", keyValue ) ; recordPath = "" ;
}
BEGIN {
	keyCount = split( keyList, keyName, " " ) ;
	startedCount = split( startedList, startedPath, " " ) ;
	for ( loopIndex = 1 ; loopIndex <= startedCount ; loopIndex++ ) { isStarted[ startedPath[loopIndex] ] = 1 ; }
}
! statRead {
	if ( $0 == "=" ) {
		statRead = 1 ;
		for ( loopIndex = 1 ; loopIndex < ARGC ; loopIndex++ ) { if ( ARGV[loopIndex] in droppedPaths ) { delete ARGV[loopIndex] ; } ; }
	} else {
		loopIndex = index( $0, " " ) ;
		filePath = substr( $0, loopIndex + 1 ) ;
		writtenAt[ filePath ] = substr( $0, 1, loopIndex - 1 ) ;
		if ( ageBound != "" && ! ( filePath in isStarted ) && nowEpoch - writtenAt[ filePath ] > ageBound ) { droppedPaths[ filePath ] = 1 ; }
	}
	next ;
}
FNR == 1 { flushRecord() ; recordPath = FILENAME ; fenceCount = 0 ; }
$0 == "---" { if ( ++fenceCount > 1 ) { flushRecord() ; nextfile ; } ; next ; }
fenceCount != 1 { next ; }
{ for ( loopIndex = 1 ; loopIndex <= keyCount ; loopIndex++ ) { if ( !( loopIndex in keyValue ) && index( $0, keyName[loopIndex] ": " ) == 1 ) { keyValue[loopIndex] = substr( $0, length( keyName[loopIndex] ) + 3 ) ; } } }
END { flushRecord() ; }
