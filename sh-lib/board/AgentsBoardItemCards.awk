## AgentsBoardItemCards.awk -- what a list shows of a board item. Takes item files; gives a row an item, a TAB between the fields: `card <name> <title> <type> <owner> <date> <epic> <condition> <blocked-by> <review-by> <session-id> <groomed-at> <review-since-epoch> <resolved-at>`.
## The title is the first `# ` heading of the text, else the name. The others are the first of their header in the front matter, empty where it has none. A TAB in a value reads as a blank.
function flushCard(   cardTitle ) {
	if ( cardName == "" ) { return ; }
	cardTitle = ( titleText == "" ? cardName : titleText )
	printf "card\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", cardName, cardTitle, cardFields["type"], cardFields["owner"], cardFields["date"], cardFields["epic"], cardFields["condition"], cardFields["blocked-by"], cardFields["review-by"], cardFields["session-id"], cardFields["groomed-at"], cardFields["review-since-epoch"], cardFields["resolved-at"] ;
}
FNR == 1 {
	flushCard()
	nameDepth = split( FILENAME, nameParts, "/" ) ; cardName = nameParts[nameDepth] ; sub( /\.md$/, "", cardName )
	split( "", cardFields ) ; titleText = "" ; inFront = ( $0 == "---" )
	if ( inFront ) { next ; }
}
inFront && $0 == "---" { inFront = 0 ; next ; }
inFront {
	if ( match( $0, /^(type|owner|date|epic|condition|blocked-by|review-by|session-id|groomed-at|review-since-epoch|resolved-at): +/ ) ) {
		fieldName = substr( $0, 1, index( $0, ":" ) - 1 )
		if ( ! ( fieldName in cardFields ) ) { cardFields[fieldName] = substr( $0, RLENGTH + 1 ) ; gsub( /\t/, " ", cardFields[fieldName] ) ; }
	}
	next ;
}
titleText == "" && index( $0, "# " ) == 1 { titleText = substr( $0, 3 ) ; gsub( /\t/, " ", titleText ) ; }
END { flushCard() ; }
