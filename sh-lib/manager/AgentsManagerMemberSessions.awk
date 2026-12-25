## Takes with awk -F TAB the dispatcher's session rows (`session ...` and `run ...` rows), with -v wantMember and -v wantGrants (the sessions its grants name, spaced); gives each session row that is one the member has a run in or
## its grants name, each followed by the member's own run rows of it, the live sessions first.
BEGIN { heldTotal = split( wantGrants, heldList, " " ) ; for ( heldAt = 1 ; heldAt <= heldTotal ; heldAt++ ) { wantSet[heldList[heldAt]] = 1 ; } ; }
$1 == "session" { sessionRow[$2] = $0 ; sessionOf[++sessionTotal] = $2 ; next ; }
$1 == "run" && $4 == wantMember { sessionRuns[$2] = sessionRuns[$2] $0 "\n" ; if ( $6 == "running" ) { sessionLive[$2] = 1 ; } ; }
END {
	for ( livePass = 1 ; livePass >= 0 ; livePass-- ) {
		for ( sessionAt = 1 ; sessionAt <= sessionTotal ; sessionAt++ ) {
			sessionId = sessionOf[sessionAt] ;
			if ( !( sessionId in wantSet ) && !( sessionId in sessionRuns ) ) { continue ; }
			if ( ( ( sessionId in sessionLive ) ? 1 : 0 ) != livePass ) { continue ; }
			print sessionRow[sessionId] ; printf "%s", sessionRuns[sessionId] ;
		}
	}
}
