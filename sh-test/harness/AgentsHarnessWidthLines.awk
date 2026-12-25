#!/usr/bin/env awk
## Takes `capBytes` and `widthShift`.
## Prints 1500 lines of spaces, each int( capBytes / 1500 ) + widthShift bytes wide, and reads no input.
BEGIN { widthBytes = int( capBytes / 1500 ) + widthShift ; for ( lineNo = 1 ; lineNo <= 1500 ; lineNo++ ) { printf "%s\n", substr( sprintf( "%*s", widthBytes, "" ), 1, widthBytes ) ; } ; }
