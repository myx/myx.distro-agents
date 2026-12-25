## Takes a formatted thread (a head `<ts> | <user> | <text>` for each message, its continuation lines after it), with -v maxCount (how many messages at most) and -v memberName; gives the newest messages, oldest first,
## after `(n older messages not shown)` where some are cut, `(no messages)` for none. A message tagged `[sender: <member>]` is marked `(own)` for the member, `(team: <name>)` for another member.
{ lineList[NR] = $0 ; if ( $0 ~ /^[0-9]+\.[0-9]+ \| / ) { headList[++headCount] = NR ; } ; }
END {
	if ( headCount == 0 ) { print "(no messages)" ; exit ; }
	fromIndex = ( headCount > maxCount ) ? headList[headCount - maxCount + 1] : headList[1]
	if ( headCount > maxCount ) { printf( "(%d older messages not shown)\n", headCount - maxCount ) ; }
	for ( lineIndex = fromIndex ; lineIndex <= NR ; lineIndex++ ) {
		lineText = lineList[lineIndex]
		if ( lineText ~ /^[0-9]+\.[0-9]+ \| / && match( lineText, /\[sender: [A-Za-z0-9_.-]+\]/ ) ) {
			senderName = substr( lineText, RSTART + 9, RLENGTH - 10 )
			lineText = ( senderName == memberName ? "(own) " : "(team: " senderName ") " ) lineText
		}
		print lineText
	}
}
