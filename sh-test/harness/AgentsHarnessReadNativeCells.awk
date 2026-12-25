#!/usr/bin/env awk
## Takes the lines of a notebook read, each with its cat -n number.
## Prints `<yes|no> <yes|no>`: whether cell 1 is numbered before its code, and cell 2 after its output and before its own text.
{ sub( /^ *[0-9]+\t/, "" ) ; cellText = cellText "\n" $0 ; }
END {
	codeAt = index( cellText, "RIGNBCODE" ) ; outAt = index( cellText, "RIGNBOUT" ) ; markAt = index( cellText, "RIGNBMARK" )
	firstCell = codeAt > 0 && substr( cellText, 1, codeAt - 1 ) ~ /(^|[^0-9])1([^0-9]|$)/
	secondFrom = ( outAt > codeAt ) ? outAt : codeAt
	secondCell = codeAt > 0 && outAt > 0 && markAt > secondFrom && substr( cellText, secondFrom, markAt - secondFrom ) ~ /(^|[^0-9])2([^0-9]|$)/
	printf "%s %s", ( firstCell ? "yes" : "no" ), ( secondCell ? "yes" : "no" ) ;
}
