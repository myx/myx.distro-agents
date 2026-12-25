#!/usr/bin/env awk
## Takes -v armWord and the text of a shell router that holds `case` arms.
## Prints the one `$MDLT_ORIGIN/....include` path the arm `armWord` loads where its body is that one load and one `return $?` and nothing else, else nothing.
FNR == 1 { inArm = 0 ; }
{
	lineText = $0 ;
	if ( inArm == 0 && lineText ~ /^[[:space:]]*--[A-Za-z0-9*-]+\)[[:space:]]*$/ ) {
		armLabel = lineText ;
		sub( /^[[:space:]]*/, "", armLabel ) ;
		sub( /\)[[:space:]]*$/, "", armLabel ) ;
		loadCount = 0 ;
		returnCount = 0 ;
		otherCount = 0 ;
		loadPath = "" ;
		inArm = 1 ;
		next ;
	} ;
	if ( inArm == 1 ) {
		if ( lineText ~ /^[[:space:]]*;;[[:space:]]*$/ ) {
			if ( armLabel == armWord && loadCount == 1 && returnCount == 1 && otherCount == 0 ) { print loadPath ; } ;
			inArm = 0 ;
			next ;
		} ;
		if ( lineText ~ /^[[:space:]]*$/ ) { next ; } ;
		if ( lineText ~ /^[[:space:]]*return \$\?[[:space:]]*$/ ) { returnCount++ ; next ; } ;
		if ( match( lineText, /\$MDLT_ORIGIN[^"]*\.include/ ) ) { loadCount++ ; loadPath = substr( lineText, RSTART, RLENGTH ) ; next ; } ;
		otherCount++ ;
		next ;
	} ;
}
