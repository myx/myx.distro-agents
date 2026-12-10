#!/usr/bin/env awk
## Takes a run's spawn record and -v wantName="<header>: "; prints the value of the first such line of its frontmatter.
$0 == "---" { if ( ++fenceCount > 1 ) { exit ; } ; next ; }
fenceCount == 1 && index( $0, wantName ) == 1 { print substr( $0, length( wantName ) + 1 ) ; exit ; }
