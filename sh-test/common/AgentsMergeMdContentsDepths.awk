#!/usr/bin/env awk
## Takes a merged markdown file that opens with a Contents section.
## Prints `<depth>:<caption>|` for each list item of that first section, the depth read from its indent rank, link marks and targets cut.
/^#+ / { headingCount++ ; if ( headingCount == 2 ) { exit ; } ; next ; }
headingCount == 1 && /^[ \t]*[-*+] / {
	indentWidth = match( $0, /[^ \t]/ ) - 1 ;
	captionText = $0 ;
	sub( /^[ \t]*[-*+] +/, "", captionText ) ;
	gsub( /[][]/, "", captionText ) ;
	sub( /\(.*$/, "", captionText ) ;
	itemCount++ ;
	indentMap[ itemCount ] = indentWidth ;
	captionMap[ itemCount ] = captionText ;
	widthSet[ indentWidth ] = 1 ;
}
END {
	for ( widthKey in widthSet ) {
		rankCount = 0 ;
		for ( otherWidth in widthSet ) { if ( otherWidth + 0 < widthKey + 0 ) { rankCount++ ; } ; } ;
		depthMap[ widthKey ] = rankCount ;
	} ;
	for ( itemPos = 1 ; itemPos <= itemCount ; itemPos++ ) { printf "%d:%s|", depthMap[ indentMap[ itemPos ] ], captionMap[ itemPos ] ; } ;
}
