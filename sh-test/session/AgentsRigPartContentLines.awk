#!/usr/bin/env awk
## Takes a document file.
## Prints each of its lines that is not in its front matter, not a heading and not blank.
NR == 1 && $0 == "---" { frontFlag = 1 ; next ; }
frontFlag { if ( $0 == "---" ) { frontFlag = 0 ; } ; next ; }
/^#+ / { next ; }
$0 == "" { next ; }
{ print ; }
