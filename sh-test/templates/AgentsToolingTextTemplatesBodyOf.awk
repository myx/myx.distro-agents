#!/usr/bin/env awk
## Takes the body file of a posted or edited Slack message. Prints the JSON string of its `text` field as sent, up to the next field of the body (`thread_ts`, `ts` or `blocks`), without its first line, the author line.
{
	textAt = index( $0, "\"text\":\"" ) ;
	if ( ! textAt ) { next ; }
	restText = substr( $0, textAt + 8 ) ;
	endAt = 0 ;
	markList[1] = "\",\"thread_ts\":" ; markList[2] = "\",\"ts\":" ; markList[3] = "\",\"blocks\":" ;
	for ( markNo = 1 ; markNo <= 3 ; markNo++ ) {
		markAt = index( restText, markList[markNo] ) ;
		if ( markAt > 0 && ( endAt == 0 || markAt < endAt ) ) { endAt = markAt ; }
	}
	if ( endAt > 0 ) { restText = substr( restText, 1, endAt - 1 ) ; }
	headEnd = index( restText, "\\n" ) ;
	print ( headEnd ? substr( restText, headEnd + 2 ) : restText ) ;
	exit ;
}
