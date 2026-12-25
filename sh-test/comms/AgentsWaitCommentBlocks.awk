#!/usr/bin/env awk
## Takes a shell file.
## Prints `<n> block(s), the first at line <line>` for its runs of two or more comment lines, or `0 block(s)` where it holds none; the shebang line and the editor marker line are not comments.
FNR == 1 && $0 ~ /^#!/ { runCount = 0 ; next ; }
FNR <= 2 && $0 == "# ^^^ for syntax checking in the editor only" { runCount = 0 ; next ; }
$0 ~ /^[[:space:]]*#/ {
	runCount++ ;
	if ( runCount == 2 ) {
		blockCount++ ;
		if ( firstLine == 0 ) { firstLine = FNR - 1 ; } ;
	} ;
	next ;
}
{ runCount = 0 ; }
END {
	if ( blockCount == 0 ) { print "0 block(s)" ; }
	else { printf "%d block(s), the first at line %d\n", blockCount, firstLine ; } ;
}
