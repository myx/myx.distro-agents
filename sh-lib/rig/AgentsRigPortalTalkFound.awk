## AgentsRigPortalTalkFound.awk -- the rows of AgentsToolsSessionChatFind as the frame `talk-found` of the rig portal: {query, entries, more}, each entry {device, member, since, text}. `more` is true where entries were left out for their number.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalTalkFound.awk`, with SEARCH_TEXT, the words searched, in the environment.
BEGIN {
	entryLimit = 30
	printf "{\"command\":\"talk-found\",\"arguments\":{\"query\":\"" ; emitText( ENVIRON["SEARCH_TEXT"] ) ; printf "\",\"entries\":["
}
NF && ++entryCount <= entryLimit {
	printf "%s{\"device\":\"", ( entryCount > 1 ? "," : "" ) ; emitText( $2 )
	printf "\",\"member\":\"" ; emitText( $3 )
	printf "\",\"since\":\"" ; emitText( $1 )
	## the text is the rest of the row, and may hold a TAB
	entryText = substr( $0, length( $1 ) + length( $2 ) + length( $3 ) + 4 )
	gsub( /\036/, "\n", entryText )
	printf "\",\"text\":\"" ; emitText( entryText ) ; printf "\"}"
}
END { printf "],\"more\":%s}}\n", ( entryCount > entryLimit ? "true" : "false" ) ; }
