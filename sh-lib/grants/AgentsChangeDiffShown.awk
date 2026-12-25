## Takes one unified diff, -v maxLines, maxBytes and maxLine, and ENVIRON["shownFile"]; writes to that file the lines a prompt shows, up to
## the first line that would pass a limit, and gives `<lines of the diff> <lines shown>`.
{
	lineTotal++ ;
	if ( ! cutHere && shownLines < maxLines && length( $0 ) <= maxLine && shownBytes + length( $0 ) + 1 <= maxBytes ) { print > ENVIRON["shownFile"] ; shownLines++ ; shownBytes += length( $0 ) + 1 ; }
	else { cutHere = 1 ; }
}
END { print lineTotal + 0, shownLines + 0 ; }
