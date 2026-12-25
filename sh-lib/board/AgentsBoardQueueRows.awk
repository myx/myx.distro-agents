## Takes with `-` first the due rows of AgentsToolsBoardStatesItemDue (`<file> \034 <answer> \034 <reason>`), then the waiting board items, with -v boardRoot and -v priorityFile
## (the effective priorities the dependency pass kept); gives one sortable row an item: tier rank, inverted score, age, then the name, state, tier word, whether this sweep
## visits it, why, and its session.
BEGIN { while ( ( getline keptRow < priorityFile ) > 0 ) { split( keptRow, keptPart, "\t" ) ; keptScore[keptPart[1]] = keptPart[2] + 0 ; } ; }
FILENAME == "-" { split( $0, dueField, "\034" ) ; if ( dueField[1] != "" ) { dueAnswer[dueField[1]] = dueField[2] ; dueWhy[dueField[1]] = dueField[3] ; } ; next ; }
FNR == 1 { headOpen = ( $0 == "---" ) ; itemFile[++fileCount] = FILENAME ; next ; }
headOpen && $0 == "---" { headOpen = 0 ; nextfile ; }
headOpen && /^mark: / { itemMark[FILENAME] = substr( $0, 7 ) ; }
headOpen && /^session-id: / { itemSession[FILENAME] = substr( $0, 13 ) ; }
headOpen && index( $0, "rice-profit: " ) == 1 { riceProfit[FILENAME] = substr( $0, 14 ) + 0 ; }
headOpen && ( index( $0, "rice-cost: " ) == 1 || index( $0, "rice-time: " ) == 1 ) { riceBase[FILENAME] += substr( $0, 12 ) + 0 ; }
headOpen && index( $0, "rice-dependencies: " ) == 1 { riceBase[FILENAME] += substr( $0, 20 ) + 0 ; }
END {
	for ( fileAt = 1 ; fileAt <= fileCount ; fileAt++ ) {
		filePath = itemFile[fileAt] ; itemName = filePath ; sub( /^.*\//, "", itemName ) ; sub( /\.md$/, "", itemName )
		itemState = substr( filePath, length( boardRoot ) + 1 ) ; sub( /\/.*$/, "", itemState )
		tierWord = ( filePath in itemMark ) ? itemMark[filePath] : "-"
		tierRank = ( tierWord == "emergency" ) ? 0 : ( tierWord == "urgent" ) ? 1 : ( tierWord == "important" ) ? 2 : 3
		itemAge = itemName ; if ( match( itemAge, /[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9]/ ) ) { itemAge = substr( itemAge, RSTART, RLENGTH ) ; } else { itemAge = "99999999T9999" ; }
		itemScore = ( itemName in keptScore ) ? keptScore[itemName] : ( riceBase[filePath] > 0 ? riceProfit[filePath] / riceBase[filePath] : 0 )
		printf "%d\t%09.2f\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", tierRank, 999999 - itemScore, itemAge, itemName, itemState, tierWord, ( filePath in dueAnswer ) ? dueAnswer[filePath] : "-", ( filePath in dueWhy && dueWhy[filePath] != "" ) ? dueWhy[filePath] : "-", ( filePath in itemSession ) ? itemSession[filePath] : "-"
	}
}
