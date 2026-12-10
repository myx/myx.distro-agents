#!/usr/bin/env awk

# Takes an item, with -v cap and marker. Prints the lines of its own section, newest first, at most cap.
# Loaded after AgentsDecisionsOwn.awk.

{ docLine[NR] = $0 ; }
END {
	sectionAt = decisionsOwn( NR, ownMarker ) ;
	if ( ! sectionAt ) { exit ; }
	sectionEnd = decisionsEnd( NR, sectionAt ) ;
	for ( rowAt = sectionAt + 1 ; rowAt <= sectionEnd ; rowAt++ ) { if ( docLine[rowAt] ~ /^- / ) { foundLines[++foundTotal] = docLine[rowAt] ; } ; }
	for ( rowAt = foundTotal ; rowAt >= 1 && shownCount < shownCap + 0 ; rowAt-- ) { print foundLines[rowAt] ; shownCount++ ; }
}
