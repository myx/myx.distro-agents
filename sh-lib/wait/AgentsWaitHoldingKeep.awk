# AgentsWaitHoldingKeep.awk -- the rows of one conversation's rendering that a holding duty is handed: written by an allowed account, after the floor,
# not yet kept as seen, and in the team channel naming the member. The rendering is the input; the kept rows follow a `# in <conversation>` line.
# -v convId=<conversation id> -v idList=" <account> <account> " -v floorTs=<ts> -v teamOnly=1|0 -v memberId=<account> -v memberName=<name> -v seenDir=<folder of the member's seen claims>
/^[0-9]+\.[0-9]+ \| / {
	split( $0, rowField, " \\| " ) ;
	rowKeep = ( $1 + 0 > floorTs + 0 ) && index( idList, " " rowField[2] " " ) > 0 && ( ! teamOnly || index( $0, "<@" memberId ">" ) > 0 || index( $0, "@" memberName ) > 0 ) ;
	if ( rowKeep && seenDir != "" ) {
		seenPath = seenDir "/" $1 ;
		if ( ( getline seenLine < seenPath ) >= 0 ) { close( seenPath ) ; rowKeep = 0 ; }
	}
	if ( rowKeep && ! headerSaid ) { print "# in " convId ; headerSaid = 1 ; }
}
rowKeep { print ; }
