## Takes `<ts> TAB <line>` rows sorted by ts (-F TAB) and -v monthDir, lineCap; gives each ts once, as that month's
## messages.txt holds it. A body file that already holds its text is left alone, so a re-merge rewrites no long message.
function putBody( bodyPath, wholeText,    heldText, oneLine ) {
	heldText = "" ;
	while ( ( getline oneLine < bodyPath ) > 0 ) { heldText = ( heldText == "" ? oneLine : heldText "\n" oneLine ) ; }
	close( bodyPath ) ;
	if ( heldText == wholeText ) { return ; }
	printf "%s\n", wholeText > bodyPath ; close( bodyPath ) ;
}
$1 == prevTs { next ; }
{
	prevTs = $1 ; keptLine = substr( $0, length( $1 ) + 2 ) ;
	if ( length( keptLine ) > lineCap ) {
		wholeText = keptLine ; gsub( /\037/, "\n", wholeText ) ; putBody( monthDir "/" $1 ".body.txt", wholeText ) ;
		keptLine = substr( keptLine, 1, lineCap ) " [body: " $1 ".body.txt]" ;
	}
	print keptLine ;
}
