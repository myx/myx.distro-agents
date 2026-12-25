## Takes a member's SKILL.md; gives the `description` header of its frontmatter on one line, folded lines joined, each run of blanks an `_`, or `-` where it has none.
$0 == "---" { if ( ++fenceCount > 1 ) { exit ; } next ; }
fenceCount != 1 { exit ; }
inText && ( $0 ~ /^[ \t]/ || $0 == "" ) {
	textLine = $0 ; gsub( /^[ \t]+|[ \t\r]+$/, "", textLine ) ;
	if ( textLine != "" ) { textAll = textAll ( textAll == "" ? "" : " " ) textLine ; }
	next ;
}
inText { exit ; }
index( $0, "description:" ) == 1 {
	textAll = substr( $0, 13 ) ; gsub( /^[ \t]+|[ \t\r]+$/, "", textAll ) ;
	if ( textAll ~ /^[>|][+-]?$/ ) { textAll = "" ; }
	inText = 1 ;
}
END { gsub( /[ \t\r]+/, "_", textAll ) ; print ( textAll == "" ? "-" : textAll ) ; }
