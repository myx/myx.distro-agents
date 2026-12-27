## Takes the active set's session rows (13 words a row), a line `@@blocked`, then the blocked items' rows (`<item> TAB <blocked-on words>`); gives `<item> TAB <word> TAB live|ended TAB <state> TAB <fields 6, 7 and 8 of the run row>`
## for each run a blocked-on word names, by its spawn id (word 8) or its session id (word 2), each run once for an item. With blockRunLookupDone=true, a UUID-shaped
## word that names no row gives `<item> TAB <word> TAB outside the active set TAB - TAB - TAB - TAB -`; a word of any other shape is no run id.
$0 == "@@blocked" { onRows = 1 ; next ; }
! onRows && NF == 13 && $1 != "columns:" && $12 ~ /^(running|gone|remote|unknown)$/ { runBySpawn[$8] = $0 ; runBySession[$2] = $0 ; next ; }
! onRows || NF == 0 { next ; }
{
	split( $0, onField, "\t" ) ; wordCount = split( onField[2], onWord, " " ) ;
	for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) {
		if ( onWord[wordAt] in runBySpawn ) { runRow = runBySpawn[onWord[wordAt]] ; }
		else if ( onWord[wordAt] in runBySession ) { runRow = runBySession[onWord[wordAt]] ; }
		else {
			if ( blockRunLookupDone != "true" || onWord[wordAt] !~ /^[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]$/ ) { continue ; }
			if ( ( onField[1] SUBSEP onWord[wordAt] ) in outsideShown ) { continue ; }
			outsideShown[onField[1] SUBSEP onWord[wordAt]] = 1 ;
			printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n", onField[1], onWord[wordAt], "outside the active set", "-", "-", "-", "-" ;
			continue ;
		}
		if ( ( onField[1] SUBSEP runRow ) in rowShown ) { continue ; }
		rowShown[onField[1] SUBSEP runRow] = 1 ;
		split( runRow, runField, " " ) ;
		printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n", onField[1], onWord[wordAt], ( runField[12] == "running" || runField[13] == "waiting" ) ? "live" : "ended", runField[13], runField[6], runField[7], runField[8] ;
	}
}
