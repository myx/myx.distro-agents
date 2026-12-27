## AgentsRigPortalOutsideAsk.awk -- words as one query of Jira (JQL) or Confluence (CQL). Takes the words on stdin, in any number of lines. All the words are asked for, or any of them with joinWord=OR. Nothing for a text that holds no word.
## Use as `LC_ALL=C awk -v sourceName=jira|confluence [-v joinWord=OR] -f AgentsRigPortalOutsideAsk.awk`.
{
	## every sign goes, a quote and a backslash among them, so a text stays inside the quotes of its term
	gsub( /[[:punct:][:space:][:cntrl:]]+/, " " )
	lineCount = split( $0, lineWords, " " )
	for ( wordIndex = 1 ; wordIndex <= lineCount ; wordIndex++ ) { queryText = queryText ( termCount++ ? ( joinWord == "OR" ? " OR " : " AND " ) : "" ) "text ~ \"" lineWords[wordIndex] "\"" ; }
}
END {
	if ( ! termCount ) { exit ; }
	if ( joinWord == "OR" && termCount > 1 ) { queryText = "(" queryText ")" ; }
	print queryText ( sourceName == "jira" ? " ORDER BY updated DESC" : "" )
}
