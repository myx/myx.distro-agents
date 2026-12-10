## Takes (-F '|') the list `file|times|text|reason`, then shell files. Gives a line for every `$$` the list does not
## hold, and for every line of the list that stands another number of times than it says. Comment lines are not read.
FILENAME == ARGV[1] {
	if ( $0 == "" ) { next ; }
	if ( NF != 4 || $2 !~ /^[0-9]+$/ || $3 == "" || $4 == "" ) { print "LIST: not `file|times|text|reason`: " $0 ; next ; }
	listTotal++ ; listFile[listTotal] = $1 ; listWant[listTotal] = $2 + 0 ; listText[listTotal] = $3 ; listGot[listTotal] = 0 ;
	next ;
}
{
	lineText = $0 ; sub( /^[ \t]+/, "", lineText ) ;
	if ( substr( lineText, 1, 1 ) == "#" ) { next ; }
	gsub( /\\\$/, "", lineText ) ;
	if ( ! index( lineText, "$$" ) ) { next ; }
	## the longest text of the list first, so no name is taken for the start of a longer one
	do {
		bestAt = 0 ; bestLen = 0 ;
		for ( listAt = 1 ; listAt <= listTotal ; listAt++ ) {
			if ( listFile[listAt] == FILENAME && length( listText[listAt] ) > bestLen && index( lineText, listText[listAt] ) ) { bestAt = listAt ; bestLen = length( listText[listAt] ) ; }
		}
		if ( bestAt ) {
			textAt = index( lineText, listText[bestAt] ) ; listGot[bestAt]++ ;
			lineText = substr( lineText, 1, textAt - 1 ) " " substr( lineText, textAt + bestLen ) ;
		}
	} while ( bestAt ) ;
	if ( index( lineText, "$$" ) ) { print "NOT ON THE LIST: " FILENAME ":" FNR ": " $0 ; }
}
END {
	for ( listAt = 1 ; listAt <= listTotal ; listAt++ ) {
		if ( listGot[listAt] != listWant[listAt] ) { print "LIST: " listFile[listAt] " holds `" listText[listAt] "` " listGot[listAt] " time(s), the list says " listWant[listAt] ; }
	}
}
