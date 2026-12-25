## Takes a line shaped as a JSON list of strings, `["a", "b"]`; gives its strings, one a line, their backslash escapes read: `\n` is a space, any other escaped character is itself.
{
	listText = $0 ; sub( /^[[:space:]]*\[[[:space:]]*/, "", listText ) ; sub( /[[:space:]]*\][[:space:]]*$/, "", listText )
	itemCount = 0 ; inStr = 0 ; curText = ""
	for ( charAt = 1 ; charAt <= length( listText ) ; charAt++ ) {
		charText = substr( listText, charAt, 1 )
		if ( inStr ) {
			if ( charText == "\\" && charAt < length( listText ) ) { charAt++ ; escText = substr( listText, charAt, 1 ) ; curText = curText ( escText == "n" ? " " : escText ) ; }
			else if ( charText == "\"" ) { inStr = 0 ; itemList[++itemCount] = curText ; curText = "" ; }
			else curText = curText charText
		} else if ( charText == "\"" ) inStr = 1
	}
	for ( charAt = 1 ; charAt <= itemCount ; charAt++ ) print itemList[charAt]
}
