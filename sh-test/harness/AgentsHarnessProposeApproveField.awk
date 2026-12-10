#!/usr/bin/env awk
## Takes a pending record and -v wantKey; prints the value of that frontmatter key, `none` where the frontmatter has none.
$0 == "---" { if ( ++dashCount == 2 ) { exit ; } ; next ; }
dashCount == 1 && index( $0, wantKey ": " ) == 1 { print substr( $0, length( wantKey ) + 3 ) ; hasKey = 1 ; exit ; }
END { if ( ! hasKey ) { print "none" ; } ; }
