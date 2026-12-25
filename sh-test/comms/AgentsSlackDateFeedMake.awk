#!/usr/bin/env awk
## Takes nothing.
## Prints 400 tool lines of a tracking feed, each stamped `2030-01-01T00:<minute>:<second>Z`, and after every seventh one a verdict line.
BEGIN {
	for ( rowIndex = 1 ; rowIndex <= 400 ; rowIndex++ ) {
		printf "2030-01-01T00:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%03d.md -> ok 10B/1L 1ms\n", int( rowIndex / 60 ), rowIndex % 60, rowIndex ;
		if ( rowIndex % 7 == 0 ) { printf "2030-01-01T00:%02d:%02dZ VERDICT item=rig-item-%03d by=magic-tester text=\"accepted\"\n", int( rowIndex / 60 ), rowIndex % 60, rowIndex ; } ;
	} ;
}
