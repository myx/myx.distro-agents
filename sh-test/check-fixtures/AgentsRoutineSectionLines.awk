#!/usr/bin/env awk

# Takes a routine file, with wantHeading set by -v. Prints the lines of the section whose heading line is wantHeading, the heading left out, up to the next heading.

$0 == wantHeading { takingFlag = 1 ; next ; }
takingFlag && /^#/ { exit ; }
takingFlag { print ; }
