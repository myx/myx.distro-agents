#!/usr/bin/env awk
## Takes the text of a Slack post.
## Prints `<n>:<m>`: how many `<!date` openers it holds, and how many of them are whole tokens of the date helper's shape.
{
	restText = $0 ;
	while ( ( atIndex = index( restText, "<!date" ) ) > 0 ) {
		openedCount++ ;
		restText = substr( restText, atIndex ) ;
		if ( match( restText, /^<!date\^[0-9]+\^[^|<>^]+\|[0-9: -]+ UTC>/ ) ) { wholeCount++ ; } ;
		restText = substr( restText, 7 ) ;
	} ;
}
END { print openedCount + 0 ":" wholeCount + 0 ; }
