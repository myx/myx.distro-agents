## Takes a rendering of Slack, `<ts> | <user> | <text>` a message, and -v floorTs.
## Gives the messages after the floor, each with the lines under its head, and nothing of what stands at or before it.
function secOf( stampText ) { sub( /\..*$/, "", stampText ) ; return ( stampText == "" ? 0 : stampText + 0 ) ; }
function fracOf( stampText ) { if ( stampText !~ /\./ ) { return "000000" ; } sub( /^[^.]*\./, "", stampText ) ; return substr( stampText "000000", 1, 6 ) ; }
/^[0-9]+\.[0-9]+ \| / { keepFlag = ( secOf( $1 ) > secOf( floorTs ) || ( secOf( $1 ) == secOf( floorTs ) && fracOf( $1 ) > fracOf( floorTs ) ) ) ; }
keepFlag { print ; }
