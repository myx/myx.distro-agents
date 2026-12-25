## Takes as its arguments board item files (the five active states), with -v activeRouteKey (the header of the route, `reports-to: `); opens each itself, so an item it cannot open is a `not-read` row and never stops the pass;
## gives a row an item, the fields apart by \x1c: state, file, `read`|`not-read`|`no-line`, recheck-date, last-round-at, condition, review-by, spawn-id and the route. Each field is the first of its header in the frontmatter.
BEGIN {
	for ( activeAt = 1 ; activeAt < ARGC ; activeAt++ ) {
		activeFile = ARGV[activeAt] ; activeDepth = split( activeFile, activePart, "/" )
		activeFlag = "no-line" ; activeLines = 0 ; activeFm = 0
		activeRecheck = "" ; activeLast = "" ; activeCondition = "" ; activeBy = "" ; activeSpawn = "" ; activeRoute = ""
		activeConditionSeen = 0 ; activeBySeen = 0 ; activeSpawnSeen = 0 ; activeRouteSeen = 0
		while ( ( activeGot = ( getline activeLine < activeFile ) ) > 0 ) {
			activeLines++
			if ( activeLines == 1 ) { activeFlag = "read" ; activeFm = ( activeLine == "---" ) ; continue ; }
			if ( ! activeFm ) break
			if ( activeLine == "---" ) break
			if ( index( activeLine, "recheck-date: " ) == 1 ) { activeRecheck = substr( activeLine, 15 ) ; continue ; }
			if ( index( activeLine, "last-round-at: " ) == 1 ) { activeLast = substr( activeLine, 16 ) ; continue ; }
			if ( ! activeConditionSeen && index( activeLine, "condition: " ) == 1 ) { activeConditionSeen = 1 ; activeCondition = substr( activeLine, 12 ) ; continue ; }
			if ( ! activeBySeen && index( activeLine, "review-by: " ) == 1 ) { activeBySeen = 1 ; activeBy = substr( activeLine, 12 ) ; continue ; }
			if ( ! activeSpawnSeen && index( activeLine, "spawn-id: " ) == 1 ) { activeSpawnSeen = 1 ; activeSpawn = substr( activeLine, 11 ) ; continue ; }
			if ( ! activeRouteSeen && index( activeLine, activeRouteKey ) == 1 ) { activeRouteSeen = 1 ; activeRoute = substr( activeLine, length( activeRouteKey ) + 1 ) ; continue ; }
		}
		if ( activeGot < 0 ) activeFlag = "not-read"
		close( activeFile )
		printf "%s\x1c%s\x1c%s\x1c%s\x1c%s\x1c%s\x1c%s\x1c%s\x1c%s\n", activePart[activeDepth - 1], activePart[activeDepth], activeFlag, activeRecheck, activeLast, activeCondition, activeBy, activeSpawn, activeRoute
	}
	exit
}
