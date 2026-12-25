#!/usr/bin/env awk
## Takes the lines of a wait rendering file. Prints the tagged-row line for the ts of its last message head, `<ts> | ...` line, and nothing where it has none.
/^[0-9]+\.[0-9]+ \| / {
	newestStamp = $1 ;
}
END {
	if ( newestStamp != "" ) {
		print newestStamp " | tagged | (see the source that reads this conversation)" ;
	} ;
}
