## AgentsRigPortalStuckRows.awk -- the causes of a standstill that one person may see. Takes the rows of `--product-items` in the order of the names, of `--product-sessions`, of AgentsBoardItemCards.awk, of `--manager-session-list`, the blocks of `--read-pending-reply`, then a line `history` and the rows of `--run-history`, newest first.
## Gives a row a cause, a TAB between the fields: `row <holds> <minutes> <id> <kind> <name> <state> <since> <waits> <products> <device> <run>`, the last one only of a run.
## STUCK_HELD in the environment lists the products held, a line each, not asked with `seesAll=yes`; STUCK_ACCOUNT the account whose own questions are shown with their text, or empty.
## Use as `LC_ALL=C awk -v seesAll=<yes or empty> -f AgentsManagerDateMinutes.awk -f AgentsRigPortalStuckRows.awk`.
function plainValue( fieldText ) { return ( fieldText == "-" ? "" : fieldText ) ; }
## A registry writes a blank as `_`, and nothing as `-`.
function plainText( fieldText ) { if ( fieldText == "-" ) { return "" ; } gsub( "_", " ", fieldText ) ; return fieldText ; }
## Of the products listed, those the person is told, each once.
function shownProducts( productText,   productList, productTotal, productAt, shownText, shownSeen ) {
	productTotal = split( productText, productList, "," )
	for ( productAt = 1 ; productAt <= productTotal ; productAt++ ) {
		if ( productList[productAt] == "" || productList[productAt] == "-" || productList[productAt] in shownSeen ) { continue ; }
		shownSeen[productList[productAt]] = 1
		if ( seesAll == "yes" || productList[productAt] in heldProducts ) { shownText = shownText ( shownText == "" ? "" : "," ) productList[productAt] ; }
	}
	return shownText ;
}
## Marks in `reachSet` the items named, a line each, and every item that waits for one of them. Gives their number.
function reachCount( seedText,   walkList, walkTotal, walkAt, waiterList, waiterTotal, waiterAt ) {
	split( "", reachSet )
	walkTotal = split( seedText, walkList, "\n" )
	for ( walkAt = 1 ; walkAt <= walkTotal ; walkAt++ ) { reachSet[walkList[walkAt]] = 1 ; }
	for ( walkAt = 1 ; walkAt <= walkTotal ; walkAt++ ) {
		waiterTotal = split( itemWaiters[walkList[walkAt]], waiterList, "\n" )
		for ( waiterAt = 1 ; waiterAt <= waiterTotal ; waiterAt++ ) {
			if ( ! ( waiterList[waiterAt] in reachSet ) ) { reachSet[waiterList[waiterAt]] = 1 ; walkList[++walkTotal] = waiterList[waiterAt] ; }
		}
	}
	return walkTotal ;
}
## `sinceText` is seconds since 1970, or a date with blanks or `_` for them.
function addRow( rowKind, rowId, rowName, rowState, sinceText, rowWaits, rowProducts, rowDevice, rowHolds, rowRun,   sinceMinutes, sinceDate ) {
	if ( sinceText ~ /^[1-9][0-9]*$/ ) { sinceMinutes = int( sinceText / 60 ) ; } else { sinceDate = sinceText ; gsub( " ", "_", sinceDate ) ; sinceMinutes = dateMinutes( sinceDate ) ; gsub( "_", " ", sinceText ) ; }
	gsub( /\t/, " ", rowName )
	printf "row\t%d\t%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", rowHolds, sinceMinutes, rowId, rowKind, rowName, rowState, sinceText, rowWaits, rowProducts, rowDevice, rowRun ;
}
BEGIN {
	FS = "\t"
	heldTotal = split( ENVIRON["STUCK_HELD"], heldList, "\n" )
	for ( heldAt = 1 ; heldAt <= heldTotal ; heldAt++ ) { if ( heldList[heldAt] != "" ) { heldProducts[heldList[heldAt]] = 1 ; } }
}
$0 == "history" { inHistory = 1 ; next ; }
inHistory && $1 == "run" && $3 != "-" {
	groupKey = ( $5 == "-" ? "session " $3 : $4 " " $5 )
	## the state measured with the session decides: the status word of a death and of an ordered end may each say the other thing
	isFailed = ( runState[$2] == "failed" )
	if ( ! ( groupKey in groupSeen ) ) {
		groupSeen[groupKey] = 1
		if ( isFailed ) { groupOpen[groupKey] = 1 ; groupKeys[++groupTotal] = groupKey ; groupRun[groupKey] = $2 ; groupSession[groupKey] = $3 ; groupMember[groupKey] = plainValue( $4 ) ; groupRoutine[groupKey] = plainValue( $5 ) ; groupSince[groupKey] = plainValue( $7 ) ; }
	} else if ( groupKey in groupOpen ) {
		if ( isFailed ) { groupSince[groupKey] = plainValue( $7 ) ; } else { delete groupOpen[groupKey] ; }
	}
	next
}
index( $1, "ITEM: " ) == 1 {
	itemState[$2] = substr( $1, 7 ) ; itemProducts[$2] = $3 ; itemShown[$2] = shownProducts( $3 )
	if ( seesAll == "yes" || itemShown[$2] != "" ) { itemNames[++itemTotal] = $2 ; itemSeen[$2] = 1 ; }
	next
}
index( $1, "SESSION: " ) == 1 { sessionProducts[$2] = $3 ; next ; }
$1 == "card" { cardRows[$2] = $0 ; next ; }
$1 == "session" { sessionIds[++sessionTotal] = $2 ; sessionName[$2] = plainText( $3 ) ; sessionState[$2] = $4 ; sessionSince[$2] = ( $10 == "-" || $10 == "" ? plainText( $5 ) : $10 ) ; sessionTally[$2] = $8 ; next ; }
$1 == "run" { runSession[$3] = $2 ; runState[$3] = $7 ; next ; }
## a question is a block of `<name>: <text>` lines, and its last one is the question itself
index( $0, "PENDING-REPLY: " ) == 1 { split( "", askField ) ; askField["id"] = substr( $0, 16 ) ; next ; }
"id" in askField && match( $0, /^[a-z-]+: / ) {
	askField[substr( $0, 1, RLENGTH - 2 )] = substr( $0, RLENGTH + 1 )
	if ( index( $0, "question: " ) != 1 ) { next ; }
	askTotal++ ; askIds[askTotal] = askField["id"] ; askTexts[askTotal] = askField["question"] ; askAddressees[askTotal] = askField["address-to"] ; askSessions[askTotal] = askField["session-id"] ; askSinces[askTotal] = askField["asked-at"] ; askKinds[askTotal] = askField["kind"] ; askItems[askTotal] = askField["item"]
	sub( /\.md$/, "", askItems[askTotal] )
	split( "", askField )
}
END {
	## the items: who waits for whom, and which items belong to a session
	for ( itemAt = 1 ; itemAt <= itemTotal ; itemAt++ ) {
		itemName = itemNames[itemAt]
		split( cardRows[itemName], cardFields, "\t" )
		blockerTotal = split( cardFields[9], blockerList, /[, ]+/ )
		for ( blockerAt = 1 ; blockerAt <= blockerTotal ; blockerAt++ ) {
			blockerName = blockerList[blockerAt] ; sub( /\.md$/, "", blockerName )
			if ( ! ( blockerName in itemSeen ) ) { continue ; }
			itemWaiters[blockerName] = itemWaiters[blockerName] ( itemWaiters[blockerName] == "" ? "" : "\n" ) itemName
			if ( itemState[itemName] == "blocked" ) { namedByBlocked[blockerName] = 1 ; }
		}
		itemSession = plainValue( cardFields[11] )
		if ( itemSession in runSession ) { itemSession = runSession[itemSession] ; }
		if ( itemSession != "" ) { itemSessionOf[itemName] = itemSession ; sessionItems[itemSession] = sessionItems[itemSession] ( sessionItems[itemSession] == "" ? "" : "\n" ) itemName ; }
	}
	for ( askAt = 1 ; askAt <= askTotal ; askAt++ ) {
		askSession = plainValue( askSessions[askAt] )
		if ( askSession in runSession ) { askSession = runSession[askSession] ; }
		sessionAsks[askSession] = 1
		askItem = askItems[askAt]
		## a question about a review is the row of that review
		if ( askKinds[askAt] == "review" && askItem in itemSeen && itemState[askItem] == "review" ) { reviewAsked[askItem] = plainValue( askAddressees[askAt] ) ; continue ; }
		rowProducts = shownProducts( sessionProducts[askSession] "," itemProducts[askItem] )
		ownAsk = ( ENVIRON["STUCK_ACCOUNT"] != "" && askAddressees[askAt] == ENVIRON["STUCK_ACCOUNT"] )
		if ( seesAll != "yes" && rowProducts == "" && ! ownAsk ) { continue ; }
		addRow( "question", askIds[askAt], ( seesAll == "yes" || ownAsk ? askTexts[askAt] : "" ), "", plainValue( askSinces[askAt] ), ( seesAll == "yes" ? plainValue( askAddressees[askAt] ) : "" ), rowProducts, askSession, ( askItem in itemSeen ? reachCount( askItem ) : 0 ) )
	}
	## every review is a cause, and so is what no other cause holds. One that reaches an earlier one takes its place, so a circle keeps one row, and what hangs on it none
	for ( itemAt = 1 ; itemAt <= itemTotal ; itemAt++ ) {
		itemName = itemNames[itemAt]
		if ( ! ( itemName in cardRows ) || ( itemState[itemName] != "review" && ( itemName in isReached || ( itemState[itemName] != "blocked" && ( ! ( itemName in namedByBlocked ) || itemState[itemName] == "running" ) ) ) ) ) { continue ; }
		causeHolds[itemName] = reachCount( itemName ) - 1
		for ( reachName in reachSet ) {
			isReached[reachName] = 1
			if ( reachName != itemName && itemState[reachName] != "review" ) { delete causeHolds[reachName] ; }
		}
	}
	for ( itemName in causeHolds ) {
		isReview = ( itemState[itemName] == "review" )
		split( cardRows[itemName], cardFields, "\t" )
		if ( isReview ) {
			if ( itemName in itemSessionOf ) { sessionReviewed[itemSessionOf[itemName]] = 1 ; }
			rowSince = ( cardFields[13] ~ /^[0-9]+$/ ? cardFields[13] : plainValue( cardFields[14] ) )
			## who does not see all is told of nobody but themselves
			rowWaits = ( seesAll != "yes" && reviewAsked[itemName] != ENVIRON["STUCK_ACCOUNT"] ? "" : reviewAsked[itemName] )
			if ( seesAll == "yes" && plainValue( cardFields[10] ) != "" ) { rowWaits = cardFields[10] ; }
		} else {
			rowSince = plainValue( cardFields[12] )
			rowWaits = ( seesAll == "yes" ? plainValue( cardFields[8] ) : "" )
		}
		if ( rowSince == "" ) { rowSince = plainValue( cardFields[6] ) ; }
		addRow( ( isReview ? "review" : "item" ), itemName, cardFields[3], itemState[itemName], rowSince, rowWaits, itemShown[itemName], "", causeHolds[itemName] )
	}
	for ( sessionAt = 1 ; sessionAt <= sessionTotal ; sessionAt++ ) {
		sessionId = sessionIds[sessionAt] ; stateWord = sessionState[sessionId]
		if ( ! ( stateWord == "paused" || stateWord == "unclosed" || stateWord == "awaiting-review" || ( stateWord == "waiting" && sessionTally[sessionId] ~ /(^|,)waiting=/ ) ) ) { continue ; }
		if ( sessionId in sessionAsks || ( stateWord == "awaiting-review" && sessionId in sessionReviewed ) ) { continue ; }
		rowProducts = shownProducts( sessionProducts[sessionId] )
		if ( seesAll != "yes" && rowProducts == "" ) { continue ; }
		sessionRow[sessionId] = 1
		addRow( "session", sessionId, ( sessionName[sessionId] == "" ? sessionId : sessionName[sessionId] ), stateWord, sessionSince[sessionId], "", rowProducts, sessionId, reachCount( sessionItems[sessionId] ) )
	}
	for ( groupAt = 1 ; groupAt <= groupTotal ; groupAt++ ) {
		groupKey = groupKeys[groupAt] ; sessionId = groupSession[groupKey]
		if ( sessionId in sessionRow || sessionId in sessionAsks ) { continue ; }
		rowProducts = shownProducts( sessionProducts[sessionId] )
		if ( seesAll != "yes" && rowProducts == "" ) { continue ; }
		addRow( "run", sessionId, groupMember[groupKey], groupRoutine[groupKey], groupSince[groupKey], "", rowProducts, sessionId, reachCount( sessionItems[sessionId] ), groupRun[groupKey] )
	}
}
