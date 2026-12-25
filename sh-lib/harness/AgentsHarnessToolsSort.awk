# AgentsHarnessToolsSort.awk -- the tool declarations of the floor in the order of their names: the one order every
# member's request opens its `tools` with, so that block is byte for byte the same in all of them and a marker can stand at its
# end. Reads the array on stdin and writes it again, each declaration as it was, only in another order.
#   -v wireShape=array  the Messages wire's array: one line `[{"name":"A",...},{"name":"B",...}]`, split where one declaration ends
#                   and the next begins, `},{"name":"` (a quote inside a string is escaped, so those bytes stand nowhere else)
#   -v wireShape=lines  the chat wire's array: a line `[`, one declaration a line, each but the last ending with a comma, a line `]`
# Names compare byte by byte (run it under LC_ALL=C). A declaration that has no name where one is expected is kept where it is,
# in front: nothing is dropped, and the output has as many declarations as the input.
BEGIN { recCount = 0 ; }
wireShape == "lines" {
	if ( $0 == "[" || $0 == "]" ) { next ; }
	recLine = $0 ; sub( /,$/, "", recLine ) ;
	recList[ ++recCount ] = recLine ; next ;
}
wireShape == "array" { wholeText = wholeText $0 ; }
END {
	if ( wireShape == "array" ) {
		arrayText = wholeText ;
		sub( /^\[/, "", arrayText ) ; sub( /\]$/, "", arrayText ) ;
		recDelim = "},{\"name\":\"" ;
		while ( ( delimAt = index( arrayText, recDelim ) ) > 0 ) {
			recList[ ++recCount ] = substr( arrayText, 1, delimAt ) ;
			arrayText = "{\"name\":\"" substr( arrayText, delimAt + length( recDelim ) ) ;
		}
		recList[ ++recCount ] = arrayText ;
	}
	for ( recIndex = 1 ; recIndex <= recCount ; recIndex ++ ) {
		keyList[ recIndex ] = "" ;
		if ( match( recList[ recIndex ], /"name":"[^"]*"/ ) ) { keyList[ recIndex ] = substr( recList[ recIndex ], RSTART + 8, RLENGTH - 9 ) ; }
	}
	# insertion sort, stable: equal names keep their order
	for ( recIndex = 2 ; recIndex <= recCount ; recIndex ++ ) {
		curRec = recList[ recIndex ] ; curKey = keyList[ recIndex ] ; slotIndex = recIndex - 1 ;
		while ( slotIndex >= 1 && keyList[ slotIndex ] > curKey ) { recList[ slotIndex + 1 ] = recList[ slotIndex ] ; keyList[ slotIndex + 1 ] = keyList[ slotIndex ] ; slotIndex -- ; }
		recList[ slotIndex + 1 ] = curRec ; keyList[ slotIndex + 1 ] = curKey ;
	}
	if ( wireShape == "array" ) {
		printf "[" ;
		for ( recIndex = 1 ; recIndex <= recCount ; recIndex ++ ) { printf "%s%s", ( recIndex > 1 ? "," : "" ), recList[ recIndex ] ; }
		printf "]\n" ;
	} else {
		print "[" ;
		for ( recIndex = 1 ; recIndex <= recCount ; recIndex ++ ) { print recList[ recIndex ] ( recIndex < recCount ? "," : "" ) ; }
		print "]" ;
	}
}
