#!/usr/bin/env awk

# Takes an item, with MDAT_DECISIONS_LINE and MDAT_DECISIONS_MARKER. Prints it with the line added to its own section,
# or to a new marked one. Loaded after AgentsDecisionsOwn.awk.

{ docLine[NR] = $0 ; }
END {
	addLine = ENVIRON["MDAT_DECISIONS_LINE"] ; addMarker = ENVIRON["MDAT_DECISIONS_MARKER"] ;
	sectionAt = ( addMarker == "" ? 0 : decisionsOwn( NR, addMarker ) ) ;
	if ( sectionAt ) {
		sectionEnd = decisionsEnd( NR, sectionAt ) ;
		for ( rowAt = 1 ; rowAt <= NR ; rowAt++ ) {
			print docLine[rowAt] ;
			if ( rowAt == sectionEnd ) { if ( sectionEnd == sectionAt || docLine[sectionEnd] == addMarker ) { print "" ; } print addLine ; }
		}
	} else {
		docEnd = NR ; while ( docEnd > 0 && docLine[docEnd] ~ /^[ \t]*$/ ) { docEnd-- ; }
		for ( rowAt = 1 ; rowAt <= docEnd ; rowAt++ ) { print docLine[rowAt] ; }
		print "" ; print "## Decisions" ; print addMarker ; print "" ; print addLine ;
	}
}
