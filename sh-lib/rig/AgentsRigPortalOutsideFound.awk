## AgentsRigPortalOutsideFound.awk -- the rows of a Jira or a Confluence search as the frame `outside-found` of the rig portal: {source, query, isServed, entries}, each entry {id, name, note, since, link}. `isServed` is false where the rig has no such source.
## Takes the TAB rows of `--jira-issue-search` or `--confluence-page-search`, their header first.
## Use as `LC_ALL=C awk -F '\t' -v sourceName=jira|confluence -v siteHost=<host or empty> -f AgentsRigJsonEmit.awk -f AgentsRigPortalOutsideFound.awk`, with SEARCH_TEXT, the words searched, in the environment.
BEGIN {
	printf "{\"command\":\"outside-found\",\"arguments\":{\"source\":\"%s\",\"query\":\"", sourceName ; emitText( ENVIRON["SEARCH_TEXT"] )
	printf "\",\"isServed\":%s,\"entries\":[", ( siteHost != "" ? "true" : "false" )
}
NR > 1 && $1 != "" {
	## the reader of the answer writes a backslash as two, and a TAB or a line end as a backslash and a letter
	gsub( /\\\\/, "\036" ) ; gsub( /\\[tnr]/, " " )
	## joined, because the awks read a backslash in the replacement of gsub in two ways
	pieceCount = split( $0, rowPieces, "\036" ) ; rowText = rowPieces[1]
	for ( pieceIndex = 2 ; pieceIndex <= pieceCount ; pieceIndex++ ) { rowText = rowText "\\" rowPieces[pieceIndex] ; }
	$0 = rowText
	printf "%s{\"id\":\"", ( entryCount++ ? "," : "" ) ; emitText( $1 )
	printf "\",\"name\":\"" ; emitText( sourceName == "jira" ? $6 : $3 )
	printf "\",\"note\":\"" ; emitText( sourceName == "jira" ? $1 " · " $3 : $2 )
	printf "\",\"since\":\"" ; emitText( sourceName == "jira" ? $5 : $4 )
	printf "\",\"link\":\"" ; emitText( "https://" siteHost ( sourceName == "jira" ? "/browse/" $1 : "/wiki" $5 ) ) ; printf "\"}"
}
END { print "]}}" ; }
