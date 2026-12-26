#!/usr/bin/env awk
## Takes the lines of wait rendering files. Prints the newest ts of each file's message heads, `<ts> | ...` lines, and nothing for a file with none. With -v newestKeyed=1 each is `<file><tab><ts>`.
/^[0-9]+\.[0-9]+ \| / {
	if ( ! ( FILENAME in newestTs ) || $1 + 0 > newestTs[ FILENAME ] + 0 ) {
		newestTs[ FILENAME ] = $1 ;
	} ;
}
END {
	for ( newestFile in newestTs ) {
		print ( newestKeyed ? newestFile "\t" : "" ) newestTs[ newestFile ] ;
	} ;
}
