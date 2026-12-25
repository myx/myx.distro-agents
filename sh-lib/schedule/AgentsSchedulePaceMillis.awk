## Takes the context records of one run (`context.jsonl`), with -v floorMillis (the oldest moment counted, in ms by the record's own clock); gives the machinery time of each call, a line each: mach_ms, what the
## tooling spent around the call and not what the call itself ran, and dur_ms only where a record predates it.
{
	if ( ! match( $0, /"ms":[0-9]+/ ) ) { next ; } ; recordMillis = substr( $0, RSTART + 5, RLENGTH - 5 ) + 0 ; if ( recordMillis < floorMillis ) { next ; }
	## A Wait waits by design: its minutes are the pause it was asked for, not the machinery around a call. Its record is left out of the pace, as execute is.
	if ( index( $0, "\"tool\":\"Wait\"" ) ) { next ; }
	## A batch is its calls: each counted once at its own tooling time, and the batch itself counting nothing.
	if ( match( $0, /"calls_mach_ms":\[[0-9,]*\]/ ) ) {
		split( substr( $0, RSTART + 17, RLENGTH - 18 ), callMach, "," )
		for ( callAt = 1 ; callAt in callMach ; callAt++ ) if ( callMach[callAt] != "" ) print callMach[callAt]
		next
	}
	## A batch record of the older shape carries its whole span as one call: it is no call.
	if ( index( $0, "\"tool\":\"BatchTools\"" ) ) { next ; }
	if ( match( $0, /"mach_ms":[0-9]+/ ) ) { print substr( $0, RSTART + 10, RLENGTH - 10 ) ; next ; }
	if ( match( $0, /"dur_ms":[0-9]+/ ) ) { print substr( $0, RSTART + 9, RLENGTH - 9 ) ; }
}
