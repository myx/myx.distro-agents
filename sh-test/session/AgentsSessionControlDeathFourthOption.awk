#!/usr/bin/env awk
## Takes the tooling note template; prints the word of the fourth line of the code block under `## options`.
$0 == "## options" { inBlock = 1 ; next ; }
inBlock && substr( $0, 1, 3 ) == "```" { if ( ++fenceCount == 2 ) { exit ; } ; next ; }
inBlock && fenceCount == 1 { if ( ++optionCount == 4 ) { sub( /:.*$/, "" ) ; print ; exit ; } ; }
