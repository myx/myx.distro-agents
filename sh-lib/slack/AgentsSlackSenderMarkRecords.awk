## Takes raw Slack JSON text and -v mapFile, a file of `<user id> TAB <record>` rows.
## Gives the text with `,"user_record":"<record>"` added after each `"user":"<id>"` member whose id has a row, the quotes and backslashes of a record left out.
BEGIN {
	while ( ( getline mapLine < mapFile ) > 0 ) {
		split( mapLine, mapParts, "\t" ) ;
		gsub( /["\\]/, "", mapParts[2] ) ;
		recordText[mapParts[1]] = mapParts[2] ;
	}
}
{
	outText = "" ; restText = $0 ;
	while ( match( restText, /"user":"U[A-Z0-9]+"/ ) ) {
		userId = substr( restText, RSTART + 8, RLENGTH - 9 ) ;
		outText = outText substr( restText, 1, RSTART + RLENGTH - 1 ) ;
		if ( userId in recordText ) { outText = outText ",\"user_record\":\"" recordText[userId] "\"" ; }
		restText = substr( restText, RSTART + RLENGTH ) ;
	}
	print outText restText ;
}
