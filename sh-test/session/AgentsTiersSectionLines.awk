#!/usr/bin/env awk
## Takes -v wantHeading (a `###` heading) and a skillset file.
## Prints the section under that heading, to the next heading of its level or a higher one.
$0 == wantHeading { insideSection = 1 ; print ; next ; }
insideSection && /^#(#(#)?)? / { exit ; }
insideSection { print ; }
