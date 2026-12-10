#!/usr/bin/env awk

# Takes an item, with MDAT_READ_SINCE and MDAT_READ_MARKER. Prints the reads still owed in this review cycle, or nothing.
# Loaded after AgentsDecisionsOwn.awk.

## The records own UTC stamp as one sortable number, the minute being its finest part.
function stampKey( decisionLine,    stampText ) {
	stampText = decisionLine ; sub( /^- /, "", stampText ) ; sub( / .*/, "", stampText ) ;
	if ( stampText !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]Z$/ ) { return 0 ; }
	return ( substr( stampText, 1, 4 ) substr( stampText, 6, 2 ) substr( stampText, 9, 2 ) substr( stampText, 12, 2 ) substr( stampText, 15, 2 ) ) + 0 ;
}
{ docLine[NR] = $0 ; }
END {
	sinceKey = ENVIRON["MDAT_READ_SINCE"] + 0 ;
	sectionAt = decisionsOwn( NR, ENVIRON["MDAT_READ_MARKER"] ) ;
	if ( ! sectionAt ) { print "the conventions read and the code read" ; exit ; }
	sectionEnd = decisionsEnd( NR, sectionAt ) ;
	## The floor is the cycle start or a later return.
	for ( scanAt = sectionAt + 1 ; scanAt <= sectionEnd ; scanAt++ ) {
		if ( docLine[scanAt] !~ /^- [^ ]+ [^ ]+ verdict: returned: / ) { continue ; }
		returnKey = stampKey( docLine[scanAt] ) ;
		if ( returnKey > sinceKey ) { sinceKey = returnKey ; }
	}
	for ( scanAt = sectionAt + 1 ; scanAt <= sectionEnd ; scanAt++ ) {
		if ( docLine[scanAt] !~ /^- [^ ]+ [^ ]+ review: (conventions|code): / ) { continue ; }
		if ( stampKey( docLine[scanAt] ) < sinceKey ) { continue ; }
		readName = docLine[scanAt] ; sub( /^- [^ ]+ [^ ]+ review: /, "", readName ) ; sub( /:.*/, "", readName ) ;
		givenReads[readName] = 1 ;
	}
	owedText = ( givenReads["conventions"] ? "" : "the conventions read" ) ;
	if ( ! givenReads["code"] ) { owedText = owedText ( owedText == "" ? "" : " and " ) "the code read" ; }
	if ( owedText != "" ) { print owedText ; }
}
