#!/usr/bin/env awk

# Takes the list file first, then the walks found, each a line `<file>|<function>`, with the field separator set to `|`. The list rows are `<file>|<function>|<walk count>|<reason>`.
# Prints a line for each walk missing from the list and for each row whose count differs from the walks found.

	FILENAME == ARGV[1] { if ( $0 == "" ) next ; wantRow[$1 "|" $2] = $3 + 0 ; reasonText[$1 "|" $2] = $4 ; next ; }
	{ gotCount[$0]++ ; }
	END {
		for ( keyName in gotCount ) { if ( ! ( keyName in wantRow ) ) print "NOT ON THE LIST: " keyName " (" gotCount[keyName] " walk(s))" ; }
		for ( keyName in wantRow ) { if ( ( keyName in gotCount ? gotCount[keyName] : 0 ) != wantRow[keyName] ) print "LIST: " keyName " holds " ( keyName in gotCount ? gotCount[keyName] : 0 ) " walk(s), the list says " wantRow[keyName] ; }
	}
