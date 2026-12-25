#!/usr/bin/env awk
## Takes -v wantBlock (a block number) and a session chat file.
## Prints the body of that block, after its header line, with the blank lines at its end left out.
/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ {
	headerCount++ ;
	inBlock = ( headerCount == wantBlock ) ;
	if ( inBlock ) { next ; } ;
}
inBlock { bodyLines[++lineCount] = $0 ; }
END {
	while ( lineCount > 0 && bodyLines[lineCount] == "" ) { lineCount-- ; } ;
	for ( lineAt = 1 ; lineAt <= lineCount ; lineAt++ ) { print bodyLines[lineAt] ; } ;
}
