## Takes a member's basic.md; gives a row `bullet TAB <name> TAB <text>` for each `- **Name**: text` bullet, its continuation lines joined to the text, each run of blanks an `_`, `-` for no text.
function bulletOut() {
	if ( bulletName != "" ) {
		gsub( /[ \t\r]+/, "_", bulletName ) ;
		gsub( /^[ \t\r]+|[ \t\r]+$/, "", bulletText ) ; gsub( /[ \t\r]+/, "_", bulletText ) ;
		print "bullet\t" bulletName "\t" ( bulletText == "" ? "-" : bulletText ) ;
	}
	bulletName = "" ; bulletText = "" ;
}
/^- \*\*[^*]+\*\*:/ {
	bulletOut() ;
	bulletName = $0 ; sub( /^- \*\*/, "", bulletName ) ; sub( /\*\*:.*$/, "", bulletName ) ;
	bulletText = $0 ; sub( /^- \*\*[^*]+\*\*:[ \t]*/, "", bulletText ) ;
	next ;
}
bulletName != "" && /^[ \t]+[^ \t\r]/ { bulletLine = $0 ; sub( /^[ \t]+/, "", bulletLine ) ; bulletText = bulletText " " bulletLine ; next ; }
{ bulletOut() ; }
END { bulletOut() ; }
