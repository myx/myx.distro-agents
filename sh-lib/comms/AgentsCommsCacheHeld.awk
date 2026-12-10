## Takes a month's messages.txt and -v monthDir; gives a row `<ts> TAB <line>` a message, a long one read back whole
## from its body file, its lines joined by \037.
{
	keptLine = $0 ; bodyPath = monthDir "/" $1 ".body.txt" ;
	if ( index( keptLine, " [body: " $1 ".body.txt]" ) ) { keptLine = "" ; while ( ( getline bodyLine < bodyPath ) > 0 ) { keptLine = ( keptLine == "" ? bodyLine : keptLine "\037" bodyLine ) ; } ; close( bodyPath ) ; }
	print $1 "\t" keptLine ;
}
