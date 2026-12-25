#!/usr/bin/env awk
## Takes -v wantField (a front-matter key) and a record file.
## Prints the first value of that key, or `-` where its front matter has none.
NR == 1 && $0 != "---" { exit ; }
$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { exit ; } ; next ; }
index( $0, wantField ": " ) == 1 { print substr( $0, length( wantField ) + 3 ) ; fieldFound = 1 ; exit ; }
END { if ( ! fieldFound ) { print "-" ; } ; }
