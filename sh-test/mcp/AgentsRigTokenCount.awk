#!/usr/bin/env awk
## Takes text that holds tokens of the form `L<five digits>E`.
## Prints two numbers: how many distinct tokens it holds, and how many repeats of one already seen.
{
	scanText = $0 ;
	while ( match( scanText, /L[0-9][0-9][0-9][0-9][0-9]E/ ) ) {
		tokenText = substr( scanText, RSTART, RLENGTH ) ;
		if ( seenToken[ tokenText ]++ ) { dupCount++ ; } else { distinctCount++ ; } ;
		scanText = substr( scanText, RSTART + RLENGTH ) ;
	}
}
END { print distinctCount + 0, dupCount + 0 ; }
