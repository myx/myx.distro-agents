## Takes the arrivals files and then the store of duty dispatches `<epoch> TAB <thread> TAB <member> TAB <inquiry> TAB <state> TAB <day>`, with -v nowEpoch and -v storePath.
## Gives the store with the oldest unanswered dispatch of a member marked `answered <nowEpoch>` for each arrival line `[sender: <member>] ... [reply-to: slack:<thread>]` that names its thread. Exit 1 where it marked none.
FILENAME != storePath && /^[0-9]+\.[0-9]+ \| / && match( $0, /\[sender: [a-z][a-z0-9-]*\]/ ) {
	senderName = substr( $0, RSTART + 9, RLENGTH - 10 ) ;
	if ( match( $0, /\[reply-to: slack:[^]]+\]/ ) ) { wantCount[substr( $0, RSTART + 11, RLENGTH - 12 ) "\t" senderName]++ ; }
	next ;
}
FILENAME == storePath { if ( $5 !~ /^answered / && wantCount[$2 "\t" $3] > 0 ) { wantCount[$2 "\t" $3]-- ; $5 = "answered " nowEpoch ; markedCount++ ; } ; print ; }
END { exit ( markedCount ? 0 : 1 ) ; }
