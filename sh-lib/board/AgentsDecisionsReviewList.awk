#!/usr/bin/env awk

# Takes a review plan, with -F'\t'. Prints each line as a person reads it: number, action, who, kind, day and words.

{
	rowLine = substr( $0, length( $1 ) + length( $2 ) + 3 ) ; split( rowLine, rowWord, " " ) ;
	rowWho = rowWord[3] ; if ( rowWho ~ /^[UW][0-9A-Z]+$/ ) { rowWho = "a Slack reply" ; }
	rowKind = rowWord[4] ; sub( /:$/, "", rowKind ) ;
	rowText = rowLine ; sub( /^- [^ ]+ [^ ]+ [^ ]+ /, "", rowText ) ;
	tailAt = index( rowText, " (" ) ; if ( tailAt ) { rowText = substr( rowText, 1, tailAt - 1 ) ; }
	if ( length( rowText ) > 200 ) { rowText = substr( rowText, 1, 197 ) ; sub( /[\300-\377][\200-\277]*$/, "", rowText ) ; rowText = rowText "..." ; }
	printf "%s. %s: %s, %s, %s\n> %s\n", $1, $2, rowWho, rowKind, substr( rowWord[2], 1, 10 ), rowText ;
}
