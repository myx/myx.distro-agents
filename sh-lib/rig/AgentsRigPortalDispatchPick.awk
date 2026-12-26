## AgentsRigPortalDispatchPick.awk -- the board items one person may see. Takes the rows of `--product-items` (`ITEM: <state>`, name, products, projects); gives `count <state> <number>` for each state, then `show <stamp> <name> <state> <products>` for each item of the state wanted.
## DISPATCH_HELD in the environment lists the products the person holds, a line each. With `seesAll=yes` the list is not asked. An item of no product is shown to nobody else. Of the products of an item, the person is told the held ones.
## DISPATCH_AFTER in the environment is the name of the last item the person has. Only what sorts below it is shown, by stamp and then name, so an item that moved since breaks no page. Empty shows from the newest.
## Use as `LC_ALL=C awk -v wantState=<state or empty for all> -v seesAll=<yes or empty> -f AgentsRigPortalDispatchPick.awk`.
function sortKey( itemName ) { return ( match( itemName, /[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9]+/ ) ? substr( itemName, RSTART, RLENGTH ) : "-" ) "\t" itemName ; }
BEGIN {
	FS = "\t"
	heldCount = split( ENVIRON["DISPATCH_HELD"], heldList, "\n" )
	for ( heldIndex = 1 ; heldIndex <= heldCount ; heldIndex++ ) { if ( heldList[heldIndex] != "" ) { heldProducts[heldList[heldIndex]] = 1 ; } }
	if ( ENVIRON["DISPATCH_AFTER"] != "" ) { afterKey = sortKey( ENVIRON["DISPATCH_AFTER"] ) ; }
}
index( $1, "ITEM: " ) == 1 {
	itemState = substr( $1, 7 ) ; shownProducts = ""
	productCount = ( $3 == "-" ? 0 : split( $3, productList, "," ) )
	for ( productIndex = 1 ; productIndex <= productCount ; productIndex++ ) {
		if ( seesAll == "yes" || productList[productIndex] in heldProducts ) { shownProducts = shownProducts ( shownProducts == "" ? "" : "," ) productList[productIndex] ; }
	}
	if ( seesAll != "yes" && shownProducts == "" ) { next ; }
	stateCounts[itemState]++
	if ( wantState != "" && wantState != itemState ) { next ; }
	if ( afterKey != "" && sortKey( $2 ) >= afterKey ) { next ; }
	printf "show\t%s\t%s\t%s\n", sortKey( $2 ), itemState, shownProducts
}
END { for ( itemState in stateCounts ) { printf "count\t%s\t%d\n", itemState, stateCounts[itemState] ; } }
