## Takes the month files of a channel and -v floorTs; gives each message after the floor once, whatever its local tag
## repeats, a long one from its body file.
function secOf( tsText ) { sub( /\..*$/, "", tsText ) ; return ( tsText == "" ? 0 : tsText + 0 ) ; }
function fracOf( tsText ) { if ( tsText !~ /\./ ) { return "000000" ; } ; sub( /^[^.]*\./, "", tsText ) ; return substr( tsText "000000", 1, 6 ) ; }
function pastFloor( heldAt ) { return ( secOf( heldFirst[heldAt] ) > secOf( floorTs ) || ( secOf( heldFirst[heldAt] ) == secOf( floorTs ) && fracOf( heldFirst[heldAt] ) > fracOf( floorTs ) ) ) ; }
FNR == 1 { monthDir = FILENAME ; sub( /\/[^\/]*$/, "", monthDir ) ; }
{
	heldCount++ ;
	heldLine[heldCount] = $0 ; heldDir[heldCount] = monthDir ; heldFirst[heldCount] = $1 ;
	heldWho[heldCount] = $0 ; sub( /^[^|]*\| /, "", heldWho[heldCount] ) ; sub( / \| .*/, "", heldWho[heldCount] ) ;
	heldTag[heldCount] = "" ; heldText[heldCount] = "" ;
	openAt = index( $0, "[local: " ) ;
	if ( openAt > 0 ) {
		restText = substr( $0, openAt + 8 ) ; closeAt = index( restText, "]" ) ;
		if ( closeAt > 0 ) {
			heldTag[heldCount] = substr( restText, 1, closeAt - 1 ) ;
			heldText[heldCount] = substr( restText, closeAt + 2 ) ;
			if ( $1 ~ /^[0-9]+\.[0-9]+$/ ) { linkedTs[$1] = 1 ; }
			if ( heldText[heldCount] != "" && ! ( heldTag[heldCount] in tagText ) ) { tagText[heldTag[heldCount]] = heldCount ; }
		}
	}
}
END {
	for ( heldAt = 1 ; heldAt <= heldCount ; heldAt++ ) {
		if ( ! pastFloor( heldAt ) ) { continue ; }
		if ( heldTag[heldAt] == "" ) { if ( heldFirst[heldAt] in linkedTs ) { continue ; } ; textAt = "" ; }
		else {
			if ( heldTag[heldAt] in servedTags ) { continue ; }
			servedTags[heldTag[heldAt]] = 1 ;
			if ( heldText[heldAt] == "" ) { textAt = tagText[heldTag[heldAt]] ; if ( textAt == "" ) { continue ; } ; }
			else { textAt = heldAt ; }
		}
		fromAt = ( textAt == "" ? heldAt : textAt ) ;
		if ( index( heldLine[fromAt], " [body: " heldFirst[fromAt] ".body.txt]" ) ) {
			bodyPath = heldDir[fromAt] "/" heldFirst[fromAt] ".body.txt" ;
			while ( ( getline bodyLine < bodyPath ) > 0 ) { print bodyLine ; }
			close( bodyPath ) ;
			continue ;
		}
		if ( heldTag[heldAt] == "" || textAt == heldAt ) { outLine = heldLine[heldAt] ; }
		else { outLine = heldFirst[heldAt] " | " heldWho[heldAt] " | [local: " heldTag[heldAt] "] " heldText[textAt] ; }
		gsub( /\037/, "\n", outLine ) ; print outLine ;
	}
}
