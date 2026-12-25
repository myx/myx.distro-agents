## Takes Help.DistroAgentsTools.exec.include and -v outList, the option prefixes to leave out, space separated.
## Gives each `📘 syntax:` line of the tool once and in order, but those whose option starts with one of the prefixes.
BEGIN { outCount = split( outList, outParts, " " ) ; }
/^echo "📘 syntax: DistroAgentsTools\.fn\.sh \[?--/ {
	syntaxText = $0 ; sub( /^echo "/, "", syntaxText ) ; sub( /" >&2$/, "", syntaxText ) ;
	optionName = syntaxText ; sub( /^📘 syntax: DistroAgentsTools\.fn\.sh \[?/, "", optionName ) ;
	for ( outIndex = 1 ; outIndex <= outCount ; outIndex++ ) { if ( index( optionName, outParts[outIndex] ) == 1 ) { next ; } ; }
	if ( ! ( syntaxText in seenMap ) ) { seenMap[syntaxText] = 1 ; print syntaxText ; }
}
