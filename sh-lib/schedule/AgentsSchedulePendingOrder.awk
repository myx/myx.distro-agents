## AgentsSchedulePendingOrder.awk -- the queue order of the pending board items, one row a file: `<tier> TAB <rank> TAB <stamp> TAB <path>`, which the caller sorts as C text.
## The rank puts the higher effective priority first inside a tier: the value kept for the item in `priorityFile` (rows `<item> TAB <value>`, written by the
## board dependency pass: own score plus what the item gates), else its own score, Profit / (Cost + Time + Dependencies), else 0. It is 999999 less that value.
## The tier is 0 for `mark: emergency`, 1 for `mark: urgent`, 2 for `mark: important` and 3 for any other, which is the rank
## AgentsTools.OpBoardQueue.exec.include gives the same four. The stamp is the UTC stamp in the file name, `<date>T<time>Z` with the time padded to six digits,
## which is the item's age; a name with none takes `~`, after every digit, so a tier's stamped items come first and the rest keep the order of their names. The files are the arguments.
function rowEmit(   rowScore, rowBase, rowItem) {
	rowItem = fileName ; sub( /\.md$/, "", rowItem ) ; rowBase = riceCost + riceTime + riceDeps ;
	rowScore = ( rowItem in keptScore ) ? keptScore[rowItem] : ( rowBase > 0 ? riceProfit / rowBase : 0 ) ;
	printf "%d\t%09.2f\t%s\t%s\n", tierNumber, 999999 - rowScore, stampText, filePath ;
}
BEGIN {
	if ( priorityFile != "" ) { while ( ( getline keptRow < priorityFile ) > 0 ) { split( keptRow, keptPart, "\t" ) ; keptScore[keptPart[1]] = keptPart[2] + 0 ; } ; }
}
FNR == 1 {
	if ( haveFile ) { rowEmit() ; }
	haveFile = 1 ; filePath = FILENAME ; fileName = FILENAME ; sub( /^.*\//, "", fileName ) ; stampText = "~" ; tierNumber = 3 ; insideHead = ( $0 == "---" ) ;
	riceProfit = 0 ; riceCost = 0 ; riceTime = 0 ; riceDeps = 0 ;
	if ( match( fileName, /[0-9]+T[0-9]+Z/ ) ) {
		split( substr( fileName, RSTART, RLENGTH - 1 ), stampPart, "T" ) ;
		stampText = stampPart[1] "T" stampPart[2] substr( "000000", length( stampPart[2] ) + 1 ) ;
	}
	if ( ! insideHead ) { nextfile ; }
	next ;
}
insideHead && $0 == "---" { nextfile ; }
insideHead && /^mark:/ { sub( /^mark: */, "" ) ; tierNumber = ( $0 == "emergency" ? 0 : ( $0 == "urgent" ? 1 : ( $0 == "important" ? 2 : 3 ) ) ) ; }
insideHead && index( $0, "rice-profit: " ) == 1 { riceProfit = substr( $0, 14 ) + 0 ; }
insideHead && index( $0, "rice-cost: " ) == 1 { riceCost = substr( $0, 12 ) + 0 ; }
insideHead && index( $0, "rice-time: " ) == 1 { riceTime = substr( $0, 12 ) + 0 ; }
insideHead && index( $0, "rice-dependencies: " ) == 1 { riceDeps = substr( $0, 20 ) + 0 ; }
END {
	if ( haveFile ) { rowEmit() ; }
}
