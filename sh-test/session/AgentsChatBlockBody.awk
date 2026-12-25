#!/usr/bin/env awk
## Takes -v wantNo (a block number) and a session chat file.
## Prints the body of that block, without its header and without the blank lines at its end.
/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ { headerCount++ ; inBlock = ( headerCount == wantNo ) ; if ( inBlock ) { next ; } ; }
inBlock { blockLines[++lineCount] = $0 ; }
END { while ( lineCount > 0 && blockLines[lineCount] == "" ) { lineCount-- ; } for ( lineNo = 1 ; lineNo <= lineCount ; lineNo++ ) { print blockLines[lineNo] ; } ; }
