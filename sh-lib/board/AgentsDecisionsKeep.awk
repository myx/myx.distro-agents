#!/usr/bin/env awk

# Takes the stored item (MDAT_KEEP_STORED), then the new body, with -v keepMode, keepLabel, cmdName and marker. Prints the
# body to store; refuses, before any stdout, a decision line that was never recorded, changed, or (edit) dropped.
# Loaded after AgentsDecisionsOwn.awk.

{ if ( FILENAME == ENVIRON["MDAT_KEEP_STORED"] ) { storedLine[++storedCount] = $0 ; } else { bodyLine[++bodyCount] = $0 ; } ; }
END {
	bodyEnd = bodyCount ;
	while ( bodyEnd > 0 && bodyLine[bodyEnd] ~ /^[ \t]*$/ ) { bodyEnd-- ; }
	if ( bodyEnd == 0 ) { exit 0 ; }
	if ( storedCount > 0 ) {
		for ( rowAt = 1 ; rowAt <= storedCount ; rowAt++ ) { docLine[rowAt] = storedLine[rowAt] ; }
		storedStart = decisionsOwn( storedCount, ownMarker ) ;
	}
	if ( storedStart > 0 ) {
		storedLast = decisionsEnd( storedCount, storedStart ) ;
		for ( rowAt = storedStart ; rowAt <= storedLast ; rowAt++ ) { keptLine[++keptCount] = docLine[rowAt] ; }
		for ( rowAt = storedStart + 1 ; rowAt <= storedLast ; rowAt++ ) { if ( docLine[rowAt] ~ /^- / ) { recordedLines[++recordedCount] = struckBase( docLine[rowAt] ) ; recordedTimes[ recordedLines[recordedCount] ]++ ; } ; }
	}
	if ( bodyCount > 0 ) {
		for ( rowAt = 1 ; rowAt <= bodyCount ; rowAt++ ) { docLine[rowAt] = bodyLine[rowAt] ; }
		bodyStart = decisionsOwn( bodyCount, ownMarker ) ;
	}
	if ( bodyStart > 0 ) {
		bodyLast = decisionsEnd( bodyCount, bodyStart ) ;
		for ( rowAt = bodyStart + 1 ; rowAt <= bodyLast ; rowAt++ ) { if ( docLine[rowAt] ~ /^- / ) { carriedLines[++carriedCount] = struckBase( docLine[rowAt] ) ; carriedTimes[ carriedLines[carriedCount] ]++ ; } ; }
	}
	## A body brings no unrecorded decision line and changes no recorded one; only the writer and the mark of a strike do.
	allowLine = ENVIRON["MDAT_DECISIONS_LINE"] ; allowMark = ENVIRON["MDAT_DECISIONS_MARK"] ;
	for ( carryAt = 1 ; carryAt <= carriedCount ; carryAt++ ) {
		if ( ( carriedLines[carryAt] in recordedTimes ) || ( allowLine != "" && ( carriedLines[carryAt] == allowLine || carriedLines[carryAt] == "- " allowLine ) ) ) { continue ; }
		printf "⛔ ERROR: %s: %s: this write brings a decision line that was never recorded, so nothing was written. A decision lands only through its confirmed readback: --record-decision <item> --kind <kind> --text <its text> --with <the one it was made with>. The line: %s\n", cmdName, keepLabel, carriedLines[carryAt] > "/dev/stderr" ;
		forgedCount++ ;
	}
	if ( bodyStart > 0 ) {
		for ( rowAt = 1 ; rowAt <= keptCount ; rowAt++ ) {
			if ( keptLine[rowAt] !~ /^- / ) { continue ; }
			keptBase = struckBase( keptLine[rowAt] ) ;
			for ( carryAt = bodyStart + 1 ; carryAt <= bodyLast ; carryAt++ ) {
				if ( bodyLine[carryAt] !~ /^- / || bodyLine[carryAt] == keptLine[rowAt] || struckBase( bodyLine[carryAt] ) != keptBase ) { continue ; }
				if ( allowMark != "" && substr( bodyLine[carryAt], length( bodyLine[carryAt] ) - length( allowMark ) + 1 ) == allowMark ) { continue ; }
				printf "⛔ ERROR: %s: %s: this write changes a recorded decision, so nothing was written. A decision is struck only through --record-decision <item> --strike <line> --reason <why> --with <party>. The line: %s\n", cmdName, keepLabel, keptLine[rowAt] > "/dev/stderr" ;
				forgedCount++ ;
			}
		}
	}
	if ( keepMode == "edit" ) {
		for ( rowAt = 1 ; rowAt <= recordedCount ; rowAt++ ) {
			if ( carriedTimes[ recordedLines[rowAt] ] + 0 >= recordedTimes[ recordedLines[rowAt] ] ) { continue ; }
			printf "⛔ ERROR: %s: %s: this write would drop a recorded decision, so nothing was written: %s\n", cmdName, keepLabel, recordedLines[rowAt] > "/dev/stderr" ;
			droppedCount++ ;
		}
	}
	if ( forgedCount > 0 || droppedCount > 0 ) { exit 1 ; }
	if ( recordedCount == 0 ) {
		for ( rowAt = 1 ; rowAt <= bodyCount ; rowAt++ ) { print bodyLine[rowAt] ; }
		exit 0 ;
	}
	for ( carryAt = 1 ; carryAt <= carriedCount ; carryAt++ ) {
		if ( ! ( carriedLines[carryAt] in recordedTimes ) ) { extraLines[++extraCount] = carriedLines[carryAt] ; }
	}
	if ( bodyStart > 0 ) {
		for ( rowAt = 1 ; rowAt < bodyStart ; rowAt++ ) { print bodyLine[rowAt] ; }
		## A carried struck line wins over the stored copy it strikes: the mark is the newer truth.
		for ( rowAt = 1 ; rowAt <= keptCount ; rowAt++ ) {
			keptOut = keptLine[rowAt] ;
			if ( keptLine[rowAt] ~ /^- / ) {
				keptBase = struckBase( keptLine[rowAt] ) ;
				for ( carryAt = bodyStart + 1 ; carryAt <= bodyLast ; carryAt++ ) {
					if ( bodyLine[carryAt] !~ /^- / ) { continue ; }
					if ( struckBase( bodyLine[carryAt] ) == keptBase && bodyLine[carryAt] != keptLine[rowAt] ) { keptOut = bodyLine[carryAt] ; }
				}
			}
			print keptOut ;
		}
		for ( rowAt = 1 ; rowAt <= extraCount ; rowAt++ ) { print extraLines[rowAt] ; }
		for ( rowAt = bodyLast + 1 ; rowAt <= bodyCount ; rowAt++ ) { print bodyLine[rowAt] ; }
		exit 0 ;
	}
	bodyEnd = bodyCount ;
	while ( bodyEnd > 0 && bodyLine[bodyEnd] ~ /^[ \t]*$/ ) { bodyEnd-- ; }
	for ( rowAt = 1 ; rowAt <= bodyEnd ; rowAt++ ) { print bodyLine[rowAt] ; }
	print "" ;
	for ( rowAt = 1 ; rowAt <= keptCount ; rowAt++ ) { print keptLine[rowAt] ; }
	for ( rowAt = 1 ; rowAt <= extraCount ; rowAt++ ) { print extraLines[rowAt] ; }
}
