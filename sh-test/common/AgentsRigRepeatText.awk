#!/usr/bin/env awk
## Takes -v headText, -v pieceText, -v tailText and -v repeatCount.
## Prints headText, then pieceText repeatCount times, then tailText, and adds no line break.
BEGIN {
	printf "%s", headText ;
	for ( repeatAt = 0 ; repeatAt < repeatCount ; repeatAt++ ) { printf "%s", pieceText ; } ;
	printf "%s", tailText ;
}
