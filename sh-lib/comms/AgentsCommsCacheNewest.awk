## Takes `<month> TAB <ts> ...` rows (-F TAB); gives the newest ts, an empty line for no row.
function secOf( tsText ) { sub( /\..*$/, "", tsText ) ; return ( tsText == "" ? 0 : tsText + 0 ) ; }
function fracOf( tsText ) { if ( tsText !~ /\./ ) { return "000000" ; } ; sub( /^[^.]*\./, "", tsText ) ; return substr( tsText "000000", 1, 6 ) ; }
{ if ( bestTs == "" || secOf( $2 ) > secOf( bestTs ) || ( secOf( $2 ) == secOf( bestTs ) && fracOf( $2 ) > fracOf( bestTs ) ) ) { bestTs = $2 ; } ; }
END { print bestTs ; }
