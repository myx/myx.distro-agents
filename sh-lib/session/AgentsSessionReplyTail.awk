#!/usr/bin/env awk
## Takes -v closingShape and the last lines of a kept reply. Prints its closing lines: the run of lines at its end that match closingShape, or its last line where there is none and that line is short.
{
	tailLine[ NR ] = $0 ;
}
END {
	fromLine = NR + 1 ;
	while ( fromLine > 1 && tailLine[ fromLine - 1 ] ~ closingShape ) {
		fromLine-- ;
	}
	if ( fromLine > NR && length( tailLine[ NR ] ) <= 512 ) {
		fromLine = NR ;
	}
	for ( lineNo = fromLine ; lineNo <= NR ; lineNo++ ) {
		print tailLine[ lineNo ] ;
	}
}
