#!/usr/bin/env awk
## Takes shell files.
## Prints `<file>: <function>` for each function whose whole body is one call that passes "$@" on to another command, in the one-line form or the multi-line form.
FNR == 1 { heldName = "" ; }
/^[ \t]*[A-Za-z_][A-Za-z0-9_]*\(\)[ \t]*\{[ \t]*[A-Za-z_][A-Za-z0-9_]* "\$@"[ \t]*;?[ \t]*\}[ \t]*$/ {
	funcName = $0 ;
	sub( /^[ \t]*/, "", funcName ) ;
	sub( /\(\).*/, "", funcName ) ;
	print FILENAME ": " funcName ;
	next ;
}
/^[ \t]*[A-Za-z_][A-Za-z0-9_]*\(\)[ \t]*\{[ \t]*(#.*)?$/ {
	heldName = $0 ;
	sub( /^[ \t]*/, "", heldName ) ;
	sub( /\(\).*/, "", heldName ) ;
	bodyCount = 0 ;
	onlyFlag = 0 ;
	next ;
}
heldName != "" && /^[ \t]*\}[ \t]*$/ {
	if ( bodyCount == 1 && onlyFlag ) { print FILENAME ": " heldName ; } ;
	heldName = "" ;
	next ;
}
heldName != "" {
	lineText = $0 ;
	sub( /^[ \t]+/, "", lineText ) ;
	sub( /[ \t]+$/, "", lineText ) ;
	if ( lineText == "" || lineText ~ /^#/ ) { next ; } ;
	bodyCount++ ;
	onlyFlag = ( bodyCount == 1 && lineText ~ /^[A-Za-z_][A-Za-z0-9_]* "\$@"$/ ) ;
}
