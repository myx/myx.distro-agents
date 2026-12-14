## Takes board item files and -v wantName=<bare item name>; gives the bare names of the items whose frontmatter `blocked-by` names it, one a line.
FNR == 1 { inHead = ( $0 == "---" ) ; next ; }
inHead && $0 == "---" { inHead = 0 ; next ; }
inHead && index( $0, "blocked-by: " ) == 1 {
	nameCount = split( substr( $0, 13 ), nameList, "," ) ;
	for ( nameAt = 1 ; nameAt <= nameCount ; nameAt++ ) {
		oneName = nameList[nameAt] ;
		gsub( /^[ \t]+|[ \t]+$/, "", oneName ) ;
		sub( /\.md$/, "", oneName ) ;
		if ( oneName != wantName ) { continue ; }
		itemName = FILENAME ;
		sub( /^.*\//, "", itemName ) ;
		sub( /\.md$/, "", itemName ) ;
		print itemName ;
	}
}
