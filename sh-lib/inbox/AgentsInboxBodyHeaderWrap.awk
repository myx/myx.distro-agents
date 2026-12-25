#!/usr/bin/env awk

# Takes an inbox item body. Gives it with its leading run of `name: value` header lines wrapped in a `---` block where the first line is a key the writer stamps or a scope key of the board items; any other body unchanged.
BEGIN { hdrKey = "^(type|from|date|owner|document-contract|mdsc-select-projects|mdsc-project-selector|item-products):" ; inHdr = 0 ; wrapDone = 0 ; }
NR == 1 && $0 !~ hdrKey { wrapDone = 1 ; }
wrapDone { print ; next ; }
inHdr == 0 { print "---" ; inHdr = 1 ; }
$0 ~ hdrKey { print ; next ; }
{ print "---" ; wrapDone = 1 ; if ( $0 != "" ) { print "" ; } ; print ; next ; }
END { if ( inHdr && !wrapDone ) { print "---" ; } ; }
