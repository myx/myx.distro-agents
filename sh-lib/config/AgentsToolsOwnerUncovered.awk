#!/usr/bin/env awk

# Takes the granted directories, then `<member slot>|<member directory>` lines, with -F'|'. Prints each line
# whose directory is neither a granted one nor below one.

NR == FNR { if ( $0 != "" ) { grantReal[$0] = 1 ; } ; next ; }

$0 != "" {
	probePath = $2 ;
	while ( probePath != "" && ! ( probePath in grantReal ) ) { sub( /\/[^\/]*$/, "", probePath ) ; } ;
	if ( probePath == "" ) { print $0 ; } ;
}
