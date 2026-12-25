#!/usr/bin/env awk
## Takes the open pending-reply records as files.
## Prints `<record id> TAB <session id>` for each record that is still reply-pending and names a session.
FNR == 1 { dashCount = 0 ; isOpen = 0 ; sessionId = "" ; }
$0 == "---" {
	dashCount++ ;
	if ( dashCount == 2 && isOpen && sessionId != "" ) { fileName = FILENAME ; sub( /^.*\//, "", fileName ) ; sub( /\.md$/, "", fileName ) ; printf "%s\t%s\n", fileName, sessionId ; } ;
	next ;
}
dashCount == 1 && $0 == "status: reply-pending" { isOpen = 1 ; }
dashCount == 1 && index( $0, "session-id: " ) == 1 { sessionId = substr( $0, 13 ) ; }
