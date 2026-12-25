#!/usr/bin/env awk
## Takes -v nowEpoch, -v afterSeconds and the store of duty dispatches, tab separated `<epoch> <thread> <member> <inquiry> <state> <day>`. Prints the dispatches still `open` after afterSeconds, oldest first as the store is sorted, under a count line, and nothing where there are none.
$5 == "open" && nowEpoch - $1 >= afterSeconds {
	staleCount++ ;
	staleLines = staleLines sprintf( "- %dm %s %s: %s\n", ( nowEpoch - $1 ) / 60, $3, $2, $4 ) ;
}
END {
	if ( staleCount ) {
		printf "UNANSWERED DUTY DISPATCHES: %d, shown this once; each reply is awaited in the thread shown\n%s", staleCount, staleLines ;
	} ;
}
