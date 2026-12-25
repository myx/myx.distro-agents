#!/usr/bin/env awk
## Takes the JSON text of the harness tool mirror.
## Prints the name of each tool entry that opens `{"name":"<letters>"`, one a line, in the order they stand.
{
	while ( match( $0, /\{"name":"[A-Za-z]+"/ ) ) {
		toolName = substr( $0, RSTART + 9, RLENGTH - 10 ) ;
		print toolName ;
		$0 = substr( $0, RSTART + RLENGTH ) ;
	}
}
