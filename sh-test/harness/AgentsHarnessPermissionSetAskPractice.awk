## Takes the tool declarations; gives the practice of RequestPermission’s, from its first numbered line to the sentence
## that ends it, a numbered step a line.
index( $0, "\"name\":\"RequestPermission\"" ) {
	textFrom = index( $0, "How to ask: (1) " ) ; textUpTo = index( $0, " The details follow." ) ;
	if ( textFrom && textUpTo > textFrom ) {
		practiceText = substr( $0, textFrom + 12, textUpTo - textFrom - 12 ) ;
		for ( lineNo = 2 ; lineNo <= 9 ; lineNo++ ) { gsub( " \\(" lineNo "\\) ", "\n(" lineNo ") ", practiceText ) ; }
		print practiceText ;
	}
	exit ;
}
