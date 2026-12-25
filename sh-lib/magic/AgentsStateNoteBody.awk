#!/usr/bin/env awk

# Takes a note. Gives its lines after the frontmatter, or all its lines where it has none.
NR == 1 && $0 == "---" { hasFront = 1 ; }
hasFront {
	if ( $0 == "---" ) { delimCount++ ; next ; } ;
	if ( delimCount >= 2 ) { print ; } ;
	next ;
}
{ print ; }
