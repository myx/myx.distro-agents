#!/usr/bin/env awk

# Takes an item, with -v recordLine. Prints it with that line as the one approved-record of its front matter.

NR == 1 && $0 == "---" { inFront = 1 ; print ; next ; }
inFront && $0 == "---" { if ( ! recordDone ) print recordLine ; recordDone = 1 ; inFront = 0 ; print ; next ; }
inFront && index( $0, "approved-record: " ) == 1 { if ( ! recordDone ) print recordLine ; recordDone = 1 ; next ; }
{ print ; }
