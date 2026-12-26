#!/usr/bin/env awk

# Takes one pending-reply record as its file. Gives the value of the `select:` header in its frontmatter, and nothing where it holds none.
$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { exit ; } ; next ; }
dashCount == 1 && index( $0, "select: " ) == 1 { print substr( $0, 9 ) ; exit ; }
