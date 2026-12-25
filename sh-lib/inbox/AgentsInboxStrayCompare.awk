## Takes two inbox items; compares their bodies, each after its frontmatter; gives `SAME`, else `lines <up to three line numbers>[ and <n> more] differ among <n> and <n> body lines`.
FNR == 1 { fileNo++ ; inHdr = 0 ; if ( $0 == "---" ) { inHdr = 1 ; next ; } ; }
inHdr { if ( $0 == "---" ) { inHdr = 0 ; } ; next ; }
fileNo == 1 { firstList[++firstCount] = $0 ; next ; }
{ secondList[++secondCount] = $0 ; }
END {
	shownCount = 0 ;
	for ( lineNo = 1 ; lineNo <= firstCount || lineNo <= secondCount ; lineNo++ ) {
		if ( firstList[lineNo] == secondList[lineNo] ) continue ;
		differingLine[++shownCount] = lineNo ;
	}
	if ( shownCount == 0 ) { printf "SAME\n" ; exit ; }
	printf "lines" ;
	for ( shownNo = 1 ; shownNo <= shownCount && shownNo <= 3 ; shownNo++ ) printf "%s%d", ( shownNo > 1 ? ", " : " " ), differingLine[shownNo]
	if ( shownCount > 3 ) printf " and %d more", shownCount - 3
	printf " differ among %d and %d body lines\n", firstCount, secondCount ;
}
