#!/usr/bin/env awk
## Takes the filled tool schemas, one tool a line, and `wantText`, the quoted name of one tool.
## Prints yes where that tool's line holds a "background" parameter, no where it does not, and no-such-tool where no line names it.
index( $0, wantText ) > 0 { foundFlag = 1 ; print ( index( $0, "\"background\":" ) ? "yes" : "no" ) ; exit ; }
END { if ( ! foundFlag ) { print "no-such-tool" ; } ; }
