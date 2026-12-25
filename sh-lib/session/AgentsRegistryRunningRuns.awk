#!/usr/bin/env awk
## Takes the spawned-sessions registry, -v thisHost and -v storeRoot (the sandbox root); prints `<launch pid> <run id>` for each
## run of this host whose row reads spawn-started and whose record names its launch. Whether the pid lives is the caller's.
function runProcessOf( recordPath,   recordLine, fenceCount ) {
	fenceCount = 0 ;
	while ( ( getline recordLine < recordPath ) > 0 ) {
		if ( recordLine == "---" ) { if ( ++fenceCount > 1 ) break ; continue ; }
		if ( fenceCount == 1 && index( recordLine, "run-process: " ) == 1 ) {
			recordLine = substr( recordLine, 14 ) ; close( recordPath ) ; return recordLine ;
		}
	}
	close( recordPath ) ;
	return "" ;
}
NF == 18 && $4 == thisHost && $6 == "spawn-started" && $8 != "" && $8 != "-" && ! ( $8 in runSeen ) {
	runSeen[$8] = 1 ;
	## A joined leg writes its run id into the record of the session it joined, so the record is the sandbox own
	## where it holds one, and the session one otherwise.
	launchLine = runProcessOf( storeRoot "/" $1 "/" $8 ".spawn.md" ) ;
	if ( launchLine == "" ) launchLine = runProcessOf( storeRoot "/" $1 "/" $1 ".spawn.md" ) ;
	if ( split( launchLine, launchParts, " " ) != 2 ) next ;
	if ( launchParts[1] !~ /^[0-9]+$/ ) next ;
	print launchParts[1], $8 ;
}
