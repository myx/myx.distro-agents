#!/usr/bin/env awk

# Takes the tool declarations of the harness. Gives, one numbered line each, the practice its RequestPermission declaration carries between `How to ask: ` and ` The details follow.`; nothing where it carries none.
index( $0, "\"name\":\"RequestPermission\"" ) {
	practiceFrom = index( $0, "How to ask: (1) " ) ; practiceTo = index( $0, " The details follow." ) ;
	if ( practiceFrom && practiceTo > practiceFrom ) {
		practiceText = substr( $0, practiceFrom + 12, practiceTo - practiceFrom - 12 ) ;
		for ( practiceNo = 2 ; practiceNo <= 9 ; practiceNo++ ) { gsub( " \\(" practiceNo "\\) ", "\n(" practiceNo ") ", practiceText ) ; }
		print practiceText ;
	}
	exit ;
}
