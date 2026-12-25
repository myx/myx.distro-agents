## Takes the frames of a session, `<routine>:<state>` a line, with -v verbName (push, replace, return, return-to or rewind) and -v wantName (the routine the move names); gives the frames after the move.
## Push and replace put a routine on top (a push leaves the frame below open, a replace marks it skipped), return and return-to make the named frame current and end every frame above it, rewind leaves every frame.
## Exits 1, giving nothing, where the verb is no move or a return names no frame below the top.
function splitFrame( frameLine,   nameText, stateText ) {
	stateText = frameLine ; sub( /^.*:/, "", stateText ) ; nameText = frameLine ; sub( /:[^:]*$/, "", nameText )
	frameName[++frameCount] = nameText ; frameState[frameCount] = stateText
}
function emitFrame( rowAt ) { printf "%s:%s\n", frameName[rowAt], frameState[rowAt] ; }
{ if ( $0 != "" ) splitFrame( $0 ) ; }
END {
	if ( verbName == "push" || verbName == "replace" ) {
		if ( frameCount > 0 ) { frameState[frameCount] = ( verbName == "push" ? "open" : "skipped" ) ; }
		frameName[++frameCount] = wantName ; frameState[frameCount] = "current"
	} else if ( verbName == "return" || verbName == "return-to" ) {
		targetAt = 0
		for ( frameAt = frameCount - 1 ; frameAt >= 1 ; frameAt-- ) { if ( verbName == "return" || frameName[frameAt] == wantName ) { targetAt = frameAt ; break ; } ; }
		if ( targetAt == 0 ) { exit 1 ; }
		for ( frameAt = targetAt + 1 ; frameAt <= frameCount ; frameAt++ ) { if ( frameState[frameAt] != "skipped" ) { frameState[frameAt] = "done" ; } ; }
		frameState[targetAt] = "current"
	} else if ( verbName != "rewind" ) {
		exit 1
	}
	for ( frameAt = 1 ; frameAt <= frameCount ; frameAt++ ) { emitFrame( frameAt ) ; }
}
