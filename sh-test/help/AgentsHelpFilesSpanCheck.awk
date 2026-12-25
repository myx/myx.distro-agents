#!/usr/bin/env awk
## Takes the `--spans` output of the manual renderer: each row is its text, a TAB and its spans `<byte offset>+<bytes>+<look>` separated by commas.
## Prints `<reason><TAB><row text>` for each row that has no TAB between text and spans, or a span that is not offset+bytes+look, has a look the renderer lacks, or lies beyond its text.
{
	cutIndex = 0 ;
	for ( charAt = length( $0 ) ; charAt > 0 ; charAt-- ) { if ( substr( $0, charAt, 1 ) == "\t" ) { cutIndex = charAt ; break ; } ; } ;
	if ( cutIndex == 0 ) { print "no TAB between the text and its spans\t" $0 ; next ; }
	lineText = substr( $0, 1, cutIndex - 1 ) ; spanText = substr( $0, cutIndex + 1 ) ;
	if ( spanText == "" ) { next ; }
	spanCount = split( spanText, entryList, "," ) ;
	for ( spanAt = 1 ; spanAt <= spanCount ; spanAt++ ) {
		if ( entryList[ spanAt ] !~ /^[0-9]+[+][0-9]+[+][a-z0-9]+$/ ) { print "span " entryList[ spanAt ] " is not offset+bytes+look\t" lineText ; break ; } ;
		split( entryList[ spanAt ], partList, "+" ) ;
		if ( index( " h1 h2 h3 strong em code quote rule meta item head link ", " " partList[ 3 ] " " ) == 0 ) { print "span " entryList[ spanAt ] " has a look the renderer does not have\t" lineText ; break ; } ;
		if ( partList[ 1 ] + partList[ 2 ] > length( lineText ) ) { print "span " entryList[ spanAt ] " is beyond its " length( lineText ) " bytes\t" lineText ; break ; } ;
	} ;
}
