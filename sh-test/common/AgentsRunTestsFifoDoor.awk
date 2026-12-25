#!/usr/bin/env awk
## Takes one shell file and the fifo text in the environment variable RIG_WANT.
## Prints 1 where that file holds a writing end, `exec <number><>` or `exec <number>>`, on that fifo.
BEGIN { wantText = ENVIRON[ "RIG_WANT" ] ; }
$0 ~ /^[[:space:]]*#/ { next ; }
/exec[[:space:]]+[0-9]+[[:space:]]*(<>|>)/ && index( $0, wantText ) { foundFlag = 1 ; }
END { if ( foundFlag ) { print 1 ; } ; }
