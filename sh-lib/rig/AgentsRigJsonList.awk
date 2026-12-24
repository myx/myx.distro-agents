## AgentsRigJsonList.awk -- the lines of a file as the inside of a JSON array of strings: `"line","line"`, an empty line skipped, a trailing CR dropped.
## Run as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigJsonList.awk <file>`.
{
	sub( /\r$/, "" )
	if ( $0 == "" ) { next ; }
	printf "%s\"", listSeparator ; emitText( $0 ) ; printf "\""
	listSeparator = ","
}
