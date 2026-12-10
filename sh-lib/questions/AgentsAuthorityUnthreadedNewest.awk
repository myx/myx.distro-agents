## Takes a conversation read, `<ts> | <account> | <text>` lines; -v acceptedAuthors=" <account> ... " and -v askTs=<ts of the ask>.
## Gives the newest ts of a message of an accepted author after the ask, or an empty line.
/^[0-9]+\.[0-9]+ \| / {
	split( $0, rowParts, " \\| " ) ;
	if ( index( acceptedAuthors, " " rowParts[2] " " ) > 0 && rowParts[1] != askTs && rowParts[1] > askTs ) { newestTs = rowParts[1] ; }
}
END { print newestTs ; }
