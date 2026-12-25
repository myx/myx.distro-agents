#!/usr/bin/env awk
## Takes -v helperName, -v ownerRel (the include that defines the helper), -v scanFile (the file read) and that same file as input.
## Prints the number of the first line that calls the helper with the owner include not on the way to it, and exits 1. Prints nothing and exits 0 where every call is reached.
## A guard at the start of a line anywhere in the file, or a guard indented inside the same function, puts the include on the way.
BEGIN {
	while ( ( getline lineBuf < scanFile ) > 0 ) {
		if ( index( lineBuf, ownerRel ) > 0 && lineBuf ~ /^(type|\.) / ) { fileScope = 1 ; } ;
	} ;
	close( scanFile ) ;
}
/^[A-Za-z_][A-Za-z0-9_]*\(\)/ { fnLine = NR ; fnGuard = 0 ; }
{
	if ( index( $0, ownerRel ) > 0 && $0 !~ /^[ \t]*#/ ) {
		if ( $0 ~ /^[ \t]+\. / || $0 ~ /^[ \t]+type / ) { fnGuard = 1 ; } ;
	} ;
}
/^[ \t]*#/ { next ; }
{
	lineText = $0 ;
	while ( match( lineText, "[A-Za-z_][A-Za-z0-9_]*" ) > 0 ) {
		wordName = substr( lineText, RSTART, RLENGTH ) ;
		lineText = substr( lineText, RSTART + RLENGTH ) ;
		if ( wordName != helperName ) { continue ; } ;
		if ( fileScope || fnGuard || fnLine == 0 ) { next ; } ;
		print NR ;
		exit 1 ;
	} ;
}
