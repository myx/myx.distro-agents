## AgentsRigPortalAnswer.awk -- the entries of the knowledge lookup that answer a question, each as `<weight> TAB <entry>`. The caller sorts by the weight, the highest first.
## A section answers when it has a text of its own and holds at least half of the words, each met at the start of a word.
## More words weigh first, then those its heading holds, then a document before an item of the board or the vault, then the shorter text.
## Takes the JSON answer on stdin, one entry a line, and SEARCH_WORDS, a word a line in lower case, in the environment. Use as `LC_ALL=C awk -f AgentsRigPortalAnswer.awk`.
function plainText( jsonText ){
	gsub( /\\\\/, " ", jsonText ) ; gsub( /\\[nrt]/, " ", jsonText ) ; gsub( /[[:punct:][:space:]]+/, " ", jsonText )
	return " " tolower( jsonText )
}
BEGIN { wordCount = split( ENVIRON["SEARCH_WORDS"], searchWords, "\n" ) ; }
/^\{"source":"/ && match( $0, /"section":"([^"\\]|\\.)*"/ ) {
	headingText = plainText( substr( $0, RSTART + 11, RLENGTH - 12 ) )
	## after `,"snippet":"`, and the first line of a section with a heading is that heading
	bodyText = substr( $0, RSTART + RLENGTH + 12 )
	if ( headingText != " " ) { bodyText = index( bodyText, "\\n" ) ? substr( bodyText, index( bodyText, "\\n" ) ) : "" ; }
	bodyText = plainText( bodyText )
	if ( bodyText ~ /^ *$/ ) { next ; }
	heldCount = headingCount = 0
	for ( wordIndex = 1 ; wordIndex <= wordCount ; wordIndex++ ) {
		if ( index( headingText, " " searchWords[wordIndex] ) ) { heldCount++ ; headingCount++ ; }
		else if ( index( bodyText, " " searchWords[wordIndex] ) ) { heldCount++ ; }
	}
	if ( heldCount * 2 >= wordCount ) { printf "%d\t%s\n", heldCount * 10000000 + headingCount * 100000 + ( /"store":"docs"/ ? 50000 : 0 ) - length( bodyText ), $0 ; }
}
