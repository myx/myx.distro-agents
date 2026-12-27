## AgentsRigPortalDispatchFrame.awk -- the picked rows (AgentsRigPortalDispatchPick.awk) and then the cards of the items shown (AgentsBoardItemCards.awk), as the frame `dispatch-items` of the rig portal: {state, counts, items, more}.
## counts {<state>: number}; items [{id, state, title, type, owner, date, products, waits, blockedBy, reviewBy, canOpen}]. An item can be opened with `seesAll=yes`, or where DISPATCH_OPEN in the environment, a product a line, names one of its products. `waits`, `blockedBy` and `reviewBy` are the team's own words, so they are given with `seesAll=yes` alone.
## Use as `LC_ALL=C awk -v wantState=<state or empty> -v seesAll=<yes or empty> -v shownLimit=<number> -f AgentsRigJsonEmit.awk -f AgentsRigPortalDispatchFrame.awk`.
function emitPair( pairName, pairValue ) { printf ",\"%s\":\"", pairName ; emitText( pairValue ) ; printf "\"" ; }
BEGIN {
	FS = "\t"
	openCount = split( ENVIRON["DISPATCH_OPEN"], openList, "\n" )
	for ( openIndex = 1 ; openIndex <= openCount ; openIndex++ ) { openProducts[openList[openIndex]] = 1 ; }
}
$1 == "count" { countStates[++countTotal] = $2 ; countNumbers[countTotal] = $3 ; next ; }
$1 == "show" { if ( ++shownTotal <= shownLimit ) { shownNames[shownTotal] = $3 ; shownStates[shownTotal] = $4 ; shownProducts[shownTotal] = $5 ; } next ; }
$1 == "card" { cardRows[$2] = $0 ; }
END {
	printf "{\"command\":\"dispatch-items\",\"arguments\":{\"state\":\"%s\",\"counts\":{", wantState
	for ( countIndex = 1 ; countIndex <= countTotal ; countIndex++ ) { printf "%s\"%s\":%d", ( countIndex > 1 ? "," : "" ), countStates[countIndex], countNumbers[countIndex] ; }
	printf "},\"items\":["
	for ( shownIndex = 1 ; shownIndex <= shownTotal && shownIndex <= shownLimit ; shownIndex++ ) {
		## an item that moved between the two reads has no card, and is left out
		if ( ! ( shownNames[shownIndex] in cardRows ) ) { continue ; }
		split( cardRows[shownNames[shownIndex]], cardFields, "\t" )
		printf "%s{\"id\":\"", ( emittedCount++ ? "," : "" ) ; emitText( shownNames[shownIndex] ) ; printf "\""
		emitPair( "state", shownStates[shownIndex] ) ; emitPair( "title", cardFields[3] ) ; emitPair( "type", cardFields[4] ) ; emitPair( "owner", cardFields[5] )
		emitPair( "date", cardFields[6] ) ; emitPair( "products", shownProducts[shownIndex] )
		emitPair( "waits", ( seesAll == "yes" ? cardFields[8] : "" ) ) ; emitPair( "blockedBy", ( seesAll == "yes" ? cardFields[9] : "" ) ) ; emitPair( "reviewBy", ( seesAll == "yes" ? cardFields[10] : "" ) )
		canOpen = ( seesAll == "yes" ) ; productCount = split( shownProducts[shownIndex], productList, "," )
		for ( productIndex = 1 ; productIndex <= productCount ; productIndex++ ) { if ( productList[productIndex] in openProducts ) { canOpen = 1 ; } }
		printf ",\"canOpen\":%s}", ( canOpen ? "true" : "false" )
	}
	printf "],\"more\":%s}}\n", ( shownTotal > shownLimit ? "true" : "false" )
}
