## For the checks of the asking tools: the text a post or an edit carries, as sent.
## Takes: the request body. Gives: its "text" value, still JSON-escaped, cut at the field that follows it.
{
	textAt = index($0, "\"text\":\"")
	if ( ! textAt ) { next ; }
	lineRest = substr($0, textAt + 8)
	cutAt = 0
	endMarks[1] = "\",\"thread_ts\":"
	endMarks[2] = "\",\"ts\":"
	endMarks[3] = "\",\"blocks\":"
	for ( markNo = 1 ; markNo <= 3 ; markNo++ ) {
		markAt = index(lineRest, endMarks[markNo])
		if ( markAt > 0 && ( cutAt == 0 || markAt < cutAt ) ) { cutAt = markAt ; }
	}
	if ( cutAt > 0 ) { print substr(lineRest, 1, cutAt - 1) ; }
	exit
}
