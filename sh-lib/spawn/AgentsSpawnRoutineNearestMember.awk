## Takes the member directory rows (awk -F'\t', the member name first) and -v wantWord; gives the name nearest the word by edit distance, the first
## of equals. Exits 1 where no row names a member.
function editDistance( wordOne, wordTwo,    lenOne, lenTwo, rowAt, colAt, subCost, prevRow, curRow ) {
	lenOne = length( wordOne ) ; lenTwo = length( wordTwo ) ;
	for ( colAt = 0 ; colAt <= lenTwo ; colAt++ ) { prevRow[colAt] = colAt ; }
	for ( rowAt = 1 ; rowAt <= lenOne ; rowAt++ ) {
		curRow[0] = rowAt ;
		for ( colAt = 1 ; colAt <= lenTwo ; colAt++ ) {
			subCost = ( substr( wordOne, rowAt, 1 ) == substr( wordTwo, colAt, 1 ) ) ? 0 : 1 ;
			curRow[colAt] = prevRow[colAt] + 1 ;
			if ( curRow[colAt - 1] + 1 < curRow[colAt] ) { curRow[colAt] = curRow[colAt - 1] + 1 ; }
			if ( prevRow[colAt - 1] + subCost < curRow[colAt] ) { curRow[colAt] = prevRow[colAt - 1] + subCost ; }
		}
		for ( colAt = 0 ; colAt <= lenTwo ; colAt++ ) { prevRow[colAt] = curRow[colAt] ; }
	}
	return prevRow[lenTwo] ;
}
$1 != "" { editCount = editDistance( wantWord, $1 ) ; if ( bestName == "" || editCount < bestCount ) { bestName = $1 ; bestCount = editCount ; } ; }
END { if ( bestName == "" ) { exit 1 ; } ; print bestName ; }
