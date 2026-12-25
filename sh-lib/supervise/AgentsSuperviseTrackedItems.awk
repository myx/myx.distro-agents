## Takes the ids of the live runs, a line each, as the first input, then the running dispatch items; gives the name of the item each dispatch `tracks:` where
## the dispatch's name ends in the id of a live run.
NR == FNR { if ( $0 != "" ) { liveRun[ $0 ] = 1 ; } next ; }
FNR == 1 { fenceCount = 0 ; fileId = FILENAME ; sub( /.*-/, "", fileId ) ; sub( /\.md$/, "", fileId ) ; }
$0 == "---" { if ( ++fenceCount > 1 ) { nextfile ; } next ; }
fenceCount == 1 && index( $0, "tracks: " ) == 1 { trackedName = substr( $0, 9 ) ; sub( / .*/, "", trackedName ) ; sub( /\.md$/, "", trackedName ) ; if ( substr( fileId, 1, 8 ) in liveRun ) { print trackedName ; } nextfile ; }
