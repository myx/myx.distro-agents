#!/usr/bin/env awk
## Takes -v wantText (`own`, `native`, or empty for every tag stripped) and the spawn brief template.
## Prints the block from its SPAWN-PREPARE-BRIEF line to its closing line, the tags stripped and the other harness's lines dropped.
/^SPAWN-PREPARE-BRIEF: / { inBlock = 1 ; print ; next ; }
!inBlock { next ; }
$0 == "When done, hand back and Wait until dismissed." { print ; exit ; }
wantText == "" { sub( /^\[(own|native|lock|scan)\] /, "" ) ; print ; next ; }
/^\[native\] / { if ( wantText == "native" ) { sub( /^\[native\] /, "" ) ; print ; } ; next ; }
/^\[own\] / { if ( wantText == "own" ) { sub( /^\[own\] /, "" ) ; print ; } ; next ; }
{ sub( /^\[(lock|scan)\] /, "" ) ; print ; }
