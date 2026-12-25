#!/usr/bin/env awk
## Takes the lines of a wait rendering file. Prints the newest ts of its message heads, `<ts> | ...` lines, and nothing where it has none.
/^[0-9]+\.[0-9]+ \| / {
	if ( newestTs == "" || $1 + 0 > newestTs + 0 ) {
		newestTs = $1 ;
	} ;
}
END {
	if ( newestTs != "" ) {
		print newestTs ;
	} ;
}
