#!/usr/bin/env awk

# Takes one pending record, with -v fieldName. Prints that front matter field, else `none`.

$0 == "---" { if ( ++fenceCount == 2 ) { exit ; } ; next ; }

fenceCount == 1 && index( $0, fieldName ": " ) == 1 { print substr( $0, length( fieldName ) + 3 ) ; fieldFound = 1 ; exit ; }

END { if ( ! fieldFound ) { print "none" ; } ; }
