## Takes with awk -F TAB lines `row TAB <workspace> TAB <link kind> TAB <member folder>` for each copy of one member, and lines `<epoch> <path>` of what changed in those folders (the newest of each); gives
## each row that holds the newest copy as `<workspace> TAB <link kind> TAB <folder>`, or every row where a copy cannot be dated, so the rules of the home choose among them as they always have.
## A path belongs to the longest folder that begins it.
$1 == "row" { rowCount++ ; rowMap[rowCount] = $2 "\t" $3 "\t" $4 ; dirMap[rowCount] = $4 ; knownMap[$4] = 1 ; next ; }
{
	gapIndex = index( $0, " " ) ; whenEpoch = substr( $0, 1, gapIndex - 1 ) ; pathText = substr( $0, gapIndex + 1 )
	if ( whenEpoch !~ /^[0-9]+$/ ) next
	foundFlag = 0
	for ( knownDir in knownMap ) if ( substr( pathText, 1, length( knownDir ) + 2 ) == knownDir "/." && ( !foundFlag || length( knownDir ) > length( hitDir ) ) ) { hitDir = knownDir ; foundFlag = 1 ; }
	if ( foundFlag && ( !( hitDir in lastMap ) || whenEpoch + 0 > lastMap[hitDir] ) ) lastMap[hitDir] = whenEpoch + 0
}
END {
	for ( rowIndex = 1 ; rowIndex <= rowCount ; rowIndex++ ) {
		if ( !( dirMap[rowIndex] in lastMap ) ) undatedFlag = 1
		else if ( lastMap[dirMap[rowIndex]] > newestEpoch ) newestEpoch = lastMap[dirMap[rowIndex]]
	}
	for ( rowIndex = 1 ; rowIndex <= rowCount ; rowIndex++ ) if ( undatedFlag || lastMap[dirMap[rowIndex]] == newestEpoch ) print rowMap[rowIndex]
}
