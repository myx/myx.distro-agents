## Takes the text of a Slack read: line-format heads `<ts> | <user> |`, or raw JSON holding `"user":"U..."` members.
## Gives each user id (U...) the text shows, once, in order of first sight.
{
	while ( match( $0, /^[0-9]+\.[0-9]+ \| U[A-Z0-9]+ \|/ ) ) {
		split( substr( $0, RSTART, RLENGTH ), headParts, " " ) ;
		if ( ! seenIds[headParts[3]]++ ) { print headParts[3] ; } ;
		$0 = substr( $0, RSTART + RLENGTH ) ;
	}
	while ( match( $0, /"user":"U[A-Z0-9]+"/ ) ) {
		userId = substr( $0, RSTART + 8, RLENGTH - 9 ) ;
		if ( ! seenIds[userId]++ ) { print userId ; } ;
		$0 = substr( $0, RSTART + RLENGTH ) ;
	}
}
