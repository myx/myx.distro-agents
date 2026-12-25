## Takes the Help.<Name>.include of a command and -v helpPath, the help file of that command.
## Gives each `📘 syntax:` line the include echoes, once and in order, that the help file does not hold as a line of its own.
BEGIN { while ( ( getline helpLine < helpPath ) > 0 ) { heldMap[helpLine] = 1 ; } ; }
/^[ \t]*echo "📘 syntax: / {
	syntaxText = $0 ; sub( /^[ \t]*echo "/, "", syntaxText ) ; sub( /"[^"]*$/, "", syntaxText ) ;
	if ( ! ( syntaxText in heldMap ) && ! ( syntaxText in seenMap ) ) { seenMap[syntaxText] = 1 ; print syntaxText ; }
}
