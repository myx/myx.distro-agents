#!/usr/bin/env awk

# Takes the turns.txt of one scenario, with nameList (file names, longest first, spaced), topicName, topicIndex and topicTotal set by -v.
# Prints each message as `<number>\t(about the <topic> files) <text>`, every file name in it with the topic in front, and the number it gets in the long scenario.

function renamedText( sourceText, nameWord,   outText, nameAt, beforeChar ) {
	outText = "" ;
	while ( ( nameAt = index( sourceText, nameWord ) ) > 0 ) {
		beforeChar = nameAt > 1 ? substr( sourceText, nameAt - 1, 1 ) : substr( outText, length( outText ), 1 ) ;
		outText = outText substr( sourceText, 1, nameAt - 1 ) ( beforeChar ~ /[A-Za-z0-9-]/ ? nameWord : topicName "-" nameWord ) ;
		sourceText = substr( sourceText, nameAt + length( nameWord ) ) ;
	} ;
	return outText sourceText ;
}

BEGIN { countValue = split( nameList, nameWord, " " ) ; }

{ for ( nameAt = 1 ; nameAt <= countValue ; nameAt++ ) { $0 = renamedText( $0, nameWord[nameAt] ) ; } ; printf "%d\t(about the %s files) %s\n", ( NR - 1 ) * topicTotal + topicIndex, topicName, $0 ; }
