## Takes a rendering of Slack.
## Gives each spawn id named in a `[session: <id>]` mark, once and in order of first sight.
{
	while ( match( $0, /\[session: [A-Za-z0-9-]*\]/ ) ) {
		idText = substr( $0, RSTART + 10, RLENGTH - 11 ) ;
		if ( ! seenSet[idText]++ ) { print idText ; }
		$0 = substr( $0, RSTART + RLENGTH ) ;
	}
}
