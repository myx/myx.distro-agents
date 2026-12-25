#!/usr/bin/env awk
## Takes an install file and `pinName`.
## Prints the value of its first `context-variable:<pinName>:define:` row, without the trailing spaces and backslash.
index( $0, "context-variable:" pinName ":define:" ) {
	pinValue = $0 ;
	sub( /^.*:define:/, "", pinValue ) ;
	sub( /[[:space:]\\]+$/, "", pinValue ) ;
	print pinValue ;
	exit ;
}
