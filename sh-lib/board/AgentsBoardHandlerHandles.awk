#!/usr/bin/env awk

# Takes -v wantText and a routine file. Exits 0 where its `# Summary` holds a line `Handles: <type>, <type>` that names wantText, else 1.
/^# / { inSummary = ( $0 == "# Summary" ) ; next ; }
inSummary && /^Handles: / {
	lineText = substr( $0, 10 ) ; partCount = split( lineText, partList, "," ) ;
	for ( partIndex = 1 ; partIndex <= partCount ; partIndex++ ) { gsub( /^[ \t]+|[ \t]+$/, "", partList[partIndex] ) ; if ( partList[partIndex] == wantText ) { hitFlag = 1 ; } ; } ;
}
END { exit hitFlag ? 0 : 1 ; }
