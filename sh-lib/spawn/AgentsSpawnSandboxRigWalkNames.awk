#!/usr/bin/env awk

# Takes -v sinceEpoch, the environment RIG_NAMES (the folders of the spawn store, one a line), RIG_KEPT (the kept list of pid files) and RIG_STORE (the store path and a slash), and the record rows of the store (tab-separated: sandbox, then the epoch in the third field and the status in the fourth). Gives each folder name that has no record, or an open record (spawn-started, or an epoch of sinceEpoch or later), or a pid file in the kept list.
BEGIN {
	while ( ( getline keptLine < ENVIRON["RIG_KEPT"] ) > 0 ) {
		if ( index( keptLine, ENVIRON["RIG_STORE"] ) == 1 ) { keptName = substr( keptLine, length( ENVIRON["RIG_STORE"] ) + 1 ) ; sub( /\/.*/, "", keptName ) ; listedNames[keptName] = 1 ; } ;
	} ;
}
{ recordedNames[$1] = 1 ; if ( $4 == "spawn-started" || $3 + 0 >= sinceEpoch + 0 ) { openNames[$1] = 1 ; } ; }
END {
	dirCount = split( ENVIRON["RIG_NAMES"], dirName, "\n" ) ;
	for ( dirIndex = 1 ; dirIndex <= dirCount ; dirIndex++ ) {
		sub( /.*\//, "", dirName[dirIndex] ) ;
		if ( dirName[dirIndex] != "" && ( !( dirName[dirIndex] in recordedNames ) || ( dirName[dirIndex] in openNames ) || ( dirName[dirIndex] in listedNames ) ) ) { print dirName[dirIndex] ; } ;
	} ;
}
