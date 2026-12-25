# AgentsBoardItemNamedNames.awk -- the inquiry names a board item's own body carries, one a line, from the
# places AgentsToolsInquiryCloseNamesIn reads: the `references`, `follows-up`, `groomed-from` and `from` frontmatter
# fields, then the body. Reads stdin, never a file. Each name is printed once, `.md` and a trailing dot stripped,
# and the empty stem `inquiry-` is never printed.
function scanText( bodyText,   offSet, atPos, tokLen, tokName, beforeChar ) {
	offSet = 0
	while ( match( substr( bodyText, offSet + 1 ), /inquiry-[A-Za-z0-9._-]*/ ) ) {
		atPos = offSet + RSTART ; tokLen = RLENGTH
		tokName = substr( bodyText, atPos, tokLen )
		beforeChar = ( atPos == 1 ) ? "" : substr( bodyText, atPos - 1, 1 )
		offSet = atPos + tokLen - 1
		if ( beforeChar ~ /[A-Za-z0-9._-]/ ) continue
		sub( /\.md$/, "", tokName ) ; sub( /[.]+$/, "", tokName )
		if ( tokName != "inquiry-" && !( tokName in seenName ) ) { seenName[tokName] = 1 ; print tokName ; }
	}
}
NR == 1 && $0 == "---" { frontOpen = 1 ; next ; }
frontOpen && $0 == "---" { frontOpen = 0 ; next ; }
frontOpen {
	fieldKey = $0 ; sub( /:.*/, "", fieldKey )
	if ( fieldKey == "references" || fieldKey == "follows-up" || fieldKey == "groomed-from" || fieldKey == "from" ) scanText( substr( $0, length( fieldKey ) + 2 ) )
	next
}
{ scanText( $0 ) ; }
