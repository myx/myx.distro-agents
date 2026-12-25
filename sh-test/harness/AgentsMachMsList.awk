#!/usr/bin/env awk
## Takes the meta of one tool record.
## Prints the numbers of its `calls_mach_ms` list, one a line, and nothing where the record carries none.
{ if ( ! match( $0, /"calls_mach_ms":\[[0-9,]*\]/ ) ) { exit ; } ; listText = substr( $0, RSTART + 17, RLENGTH - 18 ) ; partCount = split( listText, partList, "," ) ; for ( partAt = 1 ; partAt <= partCount ; partAt++ ) { if ( partList[partAt] != "" ) { print partList[partAt] ; } ; } ; }
