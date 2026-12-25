## Takes the found mentions of a member (`<ts> | <text>` a line, the conversation in ` [in <id>]`, a thread reply in ` [thread-reply of <ts>]`), with -v afterTs (the pointer) and -v coveredList
## (the conversations and threads another source of the wait reads, spaced and bordered by spaces); gives the lines strictly newer than the pointer that no other source covers,
## with a `# in <conversation>` line before the first of each run in one conversation and the ` [in ...]` word cut off.
match( $0, /^[0-9]+\.[0-9]+ \| / ) {
	split( $0, headField, " " ) ; keepLine = ( headField[1] + 0 > afterTs + 0 )
	if ( keepLine && match( $0, / \[in [A-Z0-9]+\]/ ) ) {
		convId = substr( $0, RSTART + 5, RLENGTH - 6 ) ; threadTs = ""
		if ( match( $0, /\[thread-reply of [0-9.]+\]/ ) ) { threadTs = substr( $0, RSTART + 17, RLENGTH - 18 ) ; }
		if ( index( coveredList, " " convId " " ) || ( threadTs != "" && index( coveredList, " " convId ":" threadTs " " ) ) ) { keepLine = 0 ; }
	}
	if ( keepLine && match( $0, / \[in [A-Z0-9]+\]/ ) ) {
		convWhere = substr( $0, RSTART + 5, RLENGTH - 6 ) ; $0 = substr( $0, 1, RSTART - 1 ) substr( $0, RSTART + RLENGTH )
		if ( convWhere != lastWhere ) { print "# in " convWhere ; lastWhere = convWhere ; }
	}
}
keepLine { print ; }
