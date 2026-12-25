## Takes a session's run record; gives one row `<the routine on top> TAB <when it came into force, or -> TAB <frames still open below it> TAB <push and rewind moves that named the routine on top>`.
## A frame's instant is its last move line's `at:` (the move lines `routine-stack-<verb>: <name> at: <time> by: ...`), else the record's own `started-at`. The routine on top is `-` where the record has no `current` frame.
function instantOf( movedLine,   atPos, instantText ) { atPos = index( movedLine, " at: " ) ; if ( atPos == 0 ) { return "" ; } ; instantText = substr( movedLine, atPos + 5 ) ; sub( / by: .*/, "", instantText ) ; return instantText ; }
$0 == "---" { if ( ++dashCount == 2 ) { exit ; } ; next ; }
dashCount != 1 { next ; }
index( $0, "routine-stack: " ) == 1 { frameRows[++frameCount] = substr( $0, 16 ) ; next ; }
index( $0, "started-at: " ) == 1 && startedAt == "" { startedAt = substr( $0, 13 ) ; next ; }
index( $0, "routine-stack-" ) == 1 {
	verbName = $1 ; sub( /:$/, "", verbName ) ; sub( /^routine-stack-/, "", verbName )
	movedName[++moveCount] = $2 ; movedVerb[moveCount] = verbName ; movedAt[moveCount] = instantOf( $0 )
}
END {
	topName = "-" ; openCount = 0
	for ( frameAt = 1 ; frameAt <= frameCount ; frameAt++ ) {
		if ( frameRows[frameAt] ~ /:current$/ ) { topName = frameRows[frameAt] ; sub( /:current$/, "", topName ) ; }
		if ( frameRows[frameAt] ~ /:open$/ ) openCount++
	}
	repeatCount = 0 ; whenText = ""
	for ( moveAt = 1 ; moveAt <= moveCount ; moveAt++ ) {
		if ( movedName[moveAt] != topName || topName == "-" ) continue
		if ( movedVerb[moveAt] == "push" || movedVerb[moveAt] == "rewind" ) repeatCount++
		whenText = movedAt[moveAt]
	}
	if ( whenText == "" ) whenText = startedAt
	printf "%s\t%s\t%d\t%d\n", topName, ( whenText == "" ? "-" : whenText ), openCount, repeatCount
}
