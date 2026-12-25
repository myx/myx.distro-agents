#!/usr/bin/env awk
## Takes -v wantThread, the functions of AgentsWaitSlackStampFunctions.awk and the resolved stream of a session chat, tab separated, thread in field 3 and ts in field 2. Prints the newest ts of that thread, and an empty line where it holds none.
$3 == wantThread && ( secOf( $2 ) > secOf( newestStamp ) || ( secOf( $2 ) == secOf( newestStamp ) && fracOf( $2 ) > fracOf( newestStamp ) ) ) {
	newestStamp = $2 ;
}
END {
	print newestStamp ;
}
