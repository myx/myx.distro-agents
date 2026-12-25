## Takes the body of a post or of an edit; gives the JSON string of its first `text`, as sent.
{
	textAt = index( $0, "\"text\":\"" ) ;
	if ( ! textAt ) { next ; }
	textRest = substr( $0, textAt + 8 ) ; textEnd = 0 ;
	textMarks[1] = "\",\"thread_ts\":" ; textMarks[2] = "\",\"ts\":" ; textMarks[3] = "\",\"blocks\":" ;
	for ( markNo = 1 ; markNo <= 3 ; markNo++ ) { markAt = index( textRest, textMarks[markNo] ) ; if ( markAt > 0 && ( textEnd == 0 || markAt < textEnd ) ) { textEnd = markAt ; } ; }
	if ( textEnd > 0 ) { print substr( textRest, 1, textEnd - 1 ) ; }
	exit ;
}
