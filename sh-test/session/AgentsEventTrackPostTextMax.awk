## For AgentsEventTrackPostCheck: the longest text of one kind, in UTF-16 characters as Slack counts.
## Takes: wantKind=section|context|subtitle, then rigFlat's lines.
( wantKind == "section" && /^blocks\.[0-9]+\.(child_blocks\.[0-9]+\.)?text\.text=/ ) || ( wantKind == "context" && /^blocks\.[0-9]+\.(child_blocks\.[0-9]+\.)?elements\.[0-9]+\.text=/ ) || ( wantKind == "subtitle" && /^blocks\.[0-9]+\.subtitle\.text=/ ) {
	nodeText = substr( $0, index( $0, "=" ) + 1 ) ;
	gsub( /\\n/, "\n", nodeText ) ; gsub( /[\200-\277]/, "", nodeText ) ; astralCount = gsub( /[\360-\367]/, "", nodeText ) ;
	if ( length( nodeText ) + 2 * astralCount > mostLength ) { mostLength = length( nodeText ) + 2 * astralCount ; } ;
}
END { print mostLength + 0 ; }
