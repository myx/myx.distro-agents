## Takes open board items and -v runNames (the closing run's spawn id and session id, spaces apart); gives `<state> TAB <item> TAB <field> TAB <kept text>` for each item
## whose condition, status or execution-receipt names the run by its id or its first eight characters and waits on it. A status line keeps the sentences that do
## not hold the item on the run; the other two fields give an empty kept text. Reads each item to the end of its frontmatter alone.
function namesRun( fieldText , runAt ) {
	for ( runAt = 1 ; runAt <= runCount ; runAt++ ) {
		if ( index( fieldText, runId[runAt] ) ) { return 1 ; }
		if ( index( fieldText, runHead[runAt] ) ) { return 1 ; }
	}
	return 0 ;
}
function holdsItem( fieldKind, sentenceText ) {
	if ( fieldKind == "execution-receipt" ) { return ( index( sentenceText, "spawn:" ) == 1 ) ; }
	sub( /^[[:space:]]+/, "", sentenceText ) ;
	if ( fieldKind == "condition" ) { return ( sentenceText !~ /^([Mm][Ee][Tt]|[Nn][Oo][Nn][Ee]):/ ) ; }
	return ( tolower( sentenceText ) ~ /hold|live run/ ) ;
}
BEGIN { runCount = split( runNames, runId, " " ) ; for ( runAt = 1 ; runAt <= runCount ; runAt++ ) { runHead[runAt] = substr( runId[runAt], 1, 8 ) ; } ; }
FNR == 1 { fenceCount = 0 ; }
$0 == "---" { fenceCount++ ; if ( fenceCount > 1 ) { nextfile ; } next ; }
fenceCount == 1 && ( index( $0, "condition: " ) == 1 || index( $0, "status: " ) == 1 || index( $0, "execution-receipt: " ) == 1 ) {
	fieldKind = substr( $0, 1, index( $0, ": " ) - 1 ) ;
	fieldValue = substr( $0, index( $0, ": " ) + 2 ) ;
	if ( ! namesRun( fieldValue ) ) { next ; }
	itemName = FILENAME ; sub( /^.*\//, "", itemName ) ;
	itemState = FILENAME ; sub( /\/[^\/]*$/, "", itemState ) ; sub( /^.*\//, "", itemState ) ;
	keptText = "" ;
	if ( fieldKind == "status" ) {
		## A sentence ends at a dot and a space, never at a dot alone: the dots of a stamp sit inside it.
		sentenceCount = split( fieldValue, sentenceList, /[.] / ) ;
		for ( sentenceAt = 1 ; sentenceAt <= sentenceCount ; sentenceAt++ ) {
			if ( sentenceList[sentenceAt] == "" ) { continue ; }
			if ( namesRun( sentenceList[sentenceAt] ) && holdsItem( fieldKind, sentenceList[sentenceAt] ) ) { continue ; }
			keptText = keptText ( keptText == "" ? "" : ". " ) sentenceList[sentenceAt] ;
		}
		if ( keptText == "" ) { next ; }
	} else if ( ! holdsItem( fieldKind, fieldValue ) ) { next ; }
	printf "%s\t%s\t%s\t%s\n", itemState, itemName, fieldKind, keptText ;
}
