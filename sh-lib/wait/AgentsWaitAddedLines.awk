#!/usr/bin/env awk
## Takes a baseline file and then a rendering file. Exits 0 where the rendering holds a line the baseline does not, and exits 1 where it holds none.
FILENAME == ARGV[1] {
	baseLines[$0] = 1 ;
	next ;
}
! ( $0 in baseLines ) {
	hasAdded = 1 ;
	exit ;
}
END {
	exit ! hasAdded ;
}
