#!/usr/bin/env awk

# Takes -v maxLines, -v maxBytes, -v maxLine and a diff. Gives its line count and the count of leading lines the change prompt keeps within those three bounds, as `<total> <shown>`.
{
	lineTotal++ ;
	if ( ! cutHere && shownLines < maxLines && length( $0 ) <= maxLine && shownBytes + length( $0 ) + 1 <= maxBytes ) { shownLines++ ; shownBytes += length( $0 ) + 1 ; }
	else { cutHere = 1 ; } ;
}
END { print lineTotal + 0, shownLines + 0 ; }
