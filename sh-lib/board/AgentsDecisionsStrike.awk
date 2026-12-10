#!/usr/bin/env awk

# Takes an item, with MDAT_DECISIONS_BASE (the line), _MARK (the suffix), _MARKER and _CMD. Prints it with that line
# marked. Loaded after AgentsDecisionsOwn.awk.

{ docLine[NR] = $0 ; }
END {
	strikeBase = ENVIRON["MDAT_DECISIONS_BASE"] ; strikeMark = ENVIRON["MDAT_DECISIONS_MARK"] ; strikeMarker = ENVIRON["MDAT_DECISIONS_MARKER"] ;
	## A line named with its backfill suffix is the same line.
	strikeBase = struckBase( strikeBase ) ;
	sectionAt = ( strikeMarker == "" ? 0 : decisionsOwn( NR, strikeMarker ) ) ;
	if ( ! sectionAt ) { printf "⛔ ERROR: %s: no Decisions section, so no line was struck\n", ENVIRON["MDAT_DECISIONS_CMD"] > "/dev/stderr" ; exit 1 ; }
	sectionEnd = decisionsEnd( NR, sectionAt ) ;
	for ( rowAt = sectionAt + 1 ; rowAt <= sectionEnd ; rowAt++ ) {
		if ( docLine[rowAt] !~ /^- / ) { continue ; }
		if ( struckBase( docLine[rowAt] ) != strikeBase ) { continue ; }
		if ( docLine[rowAt] ~ / \[struck by [^]]*\]$/ ) { printf "⛔ ERROR: %s: that line is already struck\n", ENVIRON["MDAT_DECISIONS_CMD"] > "/dev/stderr" ; exit 1 ; }
		if ( index( strikeMark, " [confirmed by " ) == 1 && docLine[rowAt] ~ / \[confirmed by [^]]*\]$/ ) { printf "⛔ ERROR: %s: that line is already confirmed\n", ENVIRON["MDAT_DECISIONS_CMD"] > "/dev/stderr" ; exit 1 ; }
		docLine[rowAt] = docLine[rowAt] strikeMark ; strikeFound = 1 ;
	}
	if ( ! strikeFound ) { printf "⛔ ERROR: %s: no line of its Decisions is exactly that text, so nothing was struck\n", ENVIRON["MDAT_DECISIONS_CMD"] > "/dev/stderr" ; exit 1 ; }
	for ( rowAt = 1 ; rowAt <= NR ; rowAt++ ) { print docLine[rowAt] ; }
}
