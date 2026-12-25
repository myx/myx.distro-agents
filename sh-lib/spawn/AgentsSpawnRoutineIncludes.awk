## Takes one routine file; gives `<routine file name> TAB <section>` for each section its frontmatter `includes: <routine file>: <section>, <section>` line names.
FNR == 1 { inFront = ( $0 == "---" ) ; next ; }
inFront && $0 == "---" { exit ; }
inFront && index( $0, "includes: " ) == 1 {
	incLine = substr( $0, 11 ) ; colonAt = index( incLine, ": " ) ;
	if ( colonAt == 0 ) { next ; }
	routineName = substr( incLine, 1, colonAt - 1 ) ; restText = substr( incLine, colonAt + 2 ) ;
	partCount = split( restText, partList, "," ) ;
	for ( partAt = 1 ; partAt <= partCount ; partAt++ ) {
		sub( /^[ \t]+/, "", partList[partAt] ) ; sub( /[ \t]+$/, "", partList[partAt] ) ;
		if ( partList[partAt] != "" ) { print routineName "\t" partList[partAt] ; }
	}
}
