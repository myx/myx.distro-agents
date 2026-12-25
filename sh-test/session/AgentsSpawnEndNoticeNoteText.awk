#!/usr/bin/env awk
## Takes the posted bodies, a line each, and -v wantText; gives the text of the first post holding it, after its author
## line, as it was sent; tracking boxes aside.
index( $0, wantText ) == 0 || index( $0, "\"channel\":\"CRIGTRACK\"" ) > 0 { next ; }
{
	textAt = index( $0, "\"text\":\"" ) ; if ( ! textAt ) { next ; }
	textRest = substr( $0, textAt + 8 ) ; textEnd = 0 ;
	textMarks[1] = "\",\"thread_ts\":" ; textMarks[2] = "\",\"blocks\":" ; textMarks[3] = "\",\"metadata\":" ;
	for ( markNo = 1 ; markNo <= 3 ; markNo++ ) { markAt = index( textRest, textMarks[markNo] ) ; if ( markAt > 0 && ( textEnd == 0 || markAt < textEnd ) ) { textEnd = markAt ; } ; }
	if ( textEnd > 0 ) { textRest = substr( textRest, 1, textEnd - 1 ) ; }
	headEnd = index( textRest, "\\n" ) ; print ( headEnd ? substr( textRest, headEnd + 2 ) : textRest ) ; exit ;
}
