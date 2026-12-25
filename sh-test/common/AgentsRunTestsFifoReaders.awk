#!/usr/bin/env awk
## Takes one shell file.
## Prints `<line><tab><fifo text>` for each background reader whose line names a fifo that the same file makes with mkfifo.
FNR == 1 { delete fifoList ; fifoCount = 0 ; }
{
	restText = $0 ;
	while ( match( restText, /mkfifo[[:space:]]+("[^"]*"|[^[:space:];|&]+)/ ) ) {
		segText = substr( restText, RSTART, RLENGTH ) ;
		sub( /^mkfifo[[:space:]]+/, "", segText ) ;
		gsub( /"/, "", segText ) ;
		fifoList[ ++fifoCount ] = segText ;
		restText = substr( restText, RSTART + RLENGTH ) ;
	} ;
	textList[ FNR ] = $0 ;
}
END {
	for ( lineAt = 1 ; lineAt <= FNR ; lineAt++ ) {
		lineText = textList[ lineAt ] ;
		if ( lineText ~ /^[[:space:]]*#/ ) { continue ; } ;
		if ( lineText !~ /&[[:space:]]*\)?[[:space:]]*$/ ) { continue ; } ;
		readerFlag = 0 ;
		if ( lineText ~ /exec[[:space:]]+0[[:space:]]*</ ) { readerFlag = 1 ; } ;
		if ( lineText ~ /(^|[^0-9&>])<[[:space:]]*"/ ) { readerFlag = 1 ; } ;
		if ( ! readerFlag ) { continue ; } ;
		for ( fifoAt = 1 ; fifoAt <= fifoCount ; fifoAt++ ) {
			if ( index( lineText, fifoList[ fifoAt ] ) ) { print lineAt "\t" fifoList[ fifoAt ] ; break ; } ;
		} ;
	} ;
}
