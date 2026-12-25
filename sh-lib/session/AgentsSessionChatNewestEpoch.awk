#!/usr/bin/env awk
## Takes -v wantWhere and the resolved index of a session chat, tab separated, thread in field 3 and ts in field 2. Prints the whole seconds of the newest ts of that thread, and 0 where it holds none.
$3 == wantWhere {
	split( $2, tsPart, "." ) ;
	if ( ( tsPart[1] + 0 ) > newestAt ) {
		newestAt = tsPart[1] + 0 ;
	} ;
}
END {
	print newestAt + 0 ;
}
