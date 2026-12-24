## The board items, the sessions and the inbox items that record a scope, through the product map, in ONE pass. With a contact AND a product the product must be one the contact holds (contact, then product, then item).
## Takes the rows of the product map (`product <id> <name> ...`, `projprod <project> <product>` and `prodcontact <product> <contact> <tier>`, the first file, a pipe) and then the item files, as many as given. The variables:
## `productWanted` (keep one product), `contactWanted` and `tierNeeded` (keep the products the contact holds at that tier or higher), `readText` (yes: read the text too), `rowLabel` (the word that opens a row, ITEM where
## empty), `stateKey` and `nameKey` (a front matter key that gives the state and the name, where the folder and the file name do not), `withMember` (yes: the name is `<folder two up>/<file>`), `scopedOnly` (yes: no row for
## one that records no scope, and one row for a name that stands twice). Prints a row for each one kept, `<rowLabel>: <state>` TAB `<name>` TAB `<products, comma separated, or ->` TAB `<projects, comma separated, or ->`
## TAB `<yes where it names a project selector, which is not expanded, else no>`.
## It names projects with `mdsc-select-projects` (a list) and the old `projects:` line, and products with the old `products:` line and the key `item-products`. The products of a project are the map’s. The state is the folder of the file.
## With `-v readText=yes` the text after the front matter is read too: a product whose id, or whose name, stands in it as a word (case ignored, a letter or digit on either side makes it no word) is a mention.
## The row gets a sixth field with the mentions, or `-`, and the filters count a mention as the product. The names come from the `product` rows of the map.
function rankOf( tierWord ) {
	if ( tierWord == "tier-contact" ) return 2 ;
	if ( tierWord == "tier-client" ) return 3 ;
	if ( tierWord == "tier-admin" ) return 4 ;
	if ( tierWord == "tier-owner" ) return 5 ;
	return 1 ;
}
function addWord( listText, newWord ) {
	if ( newWord == "" ) return listText ;
	if ( ( "," listText "," ) ~ ( "," newWord "," ) ) return listText ;
	return listText ( listText == "" ? "" : "," ) newWord ;
}
function wordsInto( sourceText, listText,   splitCount, splitList, splitAt ) {
	splitCount = split( sourceText, splitList, /[ ,]+/ ) ;
	for ( splitAt = 1 ; splitAt <= splitCount ; splitAt++ ) listText = addWord( listText, splitList[ splitAt ] ) ;
	return listText ;
}
function sortedList( listText,   splitCount, splitList, splitAt, heldWord, backAt ) {
	splitCount = split( listText, splitList, "," ) ;
	for ( splitAt = 2 ; splitAt <= splitCount ; splitAt++ ) { heldWord = splitList[ splitAt ] ; backAt = splitAt - 1 ; while ( backAt >= 1 && splitList[ backAt ] > heldWord ) { splitList[ backAt + 1 ] = splitList[ backAt ] ; backAt-- ; } splitList[ backAt + 1 ] = heldWord ; }
	listText = "" ;
	for ( splitAt = 1 ; splitAt <= splitCount ; splitAt++ ) listText = listText ( splitAt == 1 ? "" : "," ) splitList[ splitAt ] ;
	return listText ;
}
function hasWord( haystackText, needleWord,   startAt, foundAt, beforeChar, afterChar, needleSize ) {
	needleSize = length( needleWord ) ; startAt = 1 ;
	while ( ( foundAt = index( substr( haystackText, startAt ), needleWord ) ) > 0 ) {
		foundAt += startAt - 1 ;
		beforeChar = ( foundAt == 1 ) ? "" : substr( haystackText, foundAt - 1, 1 ) ;
		afterChar = substr( haystackText, foundAt + needleSize, 1 ) ;
		if ( beforeChar !~ /[a-z0-9]/ && afterChar !~ /[a-z0-9]/ ) return 1 ;
		startAt = foundAt + 1 ;
	}
	return 0 ;
}
function flushItem(   splitCount, splitList, splitAt, keepItem, viaCount, viaAt, viaList, keyedProducts, heldProducts, anyHeld ) {
	if ( itemName == "" ) return ;
	keyedProducts = itemProducts ;
	splitCount = split( itemProjects, splitList, "," ) ;
	for ( splitAt = 1 ; splitAt <= splitCount ; splitAt++ ) {
		viaCount = split( projectProducts[ splitList[ splitAt ] ], viaList, "," ) ;
		for ( viaAt = 1 ; viaAt <= viaCount ; viaAt++ ) keyedProducts = addWord( keyedProducts, viaList[ viaAt ] ) ;
	}
	heldProducts = keyedProducts ;
	splitCount = split( textMentions, splitList, "," ) ;
	for ( splitAt = 1 ; splitAt <= splitCount ; splitAt++ ) heldProducts = addWord( heldProducts, splitList[ splitAt ] ) ;
	keepItem = 1 ;
	if ( productWanted != "" && ( "," heldProducts "," ) !~ ( "," productWanted "," ) ) keepItem = 0 ;
	if ( contactWanted != "" && productWanted != "" ) {
		if ( ! ( productWanted in mayHoldSet ) ) keepItem = 0 ;
	} else if ( contactWanted != "" ) {
		anyHeld = 0 ;
		splitCount = split( heldProducts, splitList, "," ) ;
		for ( splitAt = 1 ; splitAt <= splitCount ; splitAt++ ) if ( splitList[ splitAt ] in mayHoldSet ) anyHeld = 1 ;
		if ( ! anyHeld ) keepItem = 0 ;
	}
	if ( scopedOnly == "yes" && keyedProducts == "" && itemProjects == "" && ! hasSelector ) keepItem = 0 ;
	if ( keepItem && nameKey != "" ) { if ( itemName in nameSeen ) keepItem = 0 ; else nameSeen[ itemName ] = 1 ; }
	if ( keepItem ) {
		printf "%s: %s\t%s\t%s\t%s\t%s", ( rowLabel == "" ? "ITEM" : rowLabel ), itemState, itemName, ( keyedProducts == "" ? "-" : sortedList( keyedProducts ) ), ( itemProjects == "" ? "-" : itemProjects ), ( hasSelector ? "yes" : "no" ) ;
		if ( readText == "yes" ) printf "\t%s", ( textMentions == "" ? "-" : sortedList( textMentions ) ) ;
		printf "\n" ;
	}
	itemName = "" ; itemProducts = "" ; itemProjects = "" ; hasSelector = 0 ; textMentions = "" ;
}
BEGIN { FS = "\t" ; rankNeeded = rankOf( tierNeeded ) ; }
FILENAME ~ /^\/dev\/fd\// {
	if ( $1 == "projprod" ) projectProducts[ $2 ] = addWord( projectProducts[ $2 ], $3 ) ;
	else if ( $1 == "prodcontact" && contactWanted != "" && $3 == contactWanted && rankOf( $4 ) >= rankNeeded ) mayHoldSet[ $2 ] = 1 ;
	else if ( $1 == "product" ) { productIdList[ ++productCount ] = $2 ; productNameOf[ $2 ] = tolower( $3 ) ; }
	next ;
}
FNR == 1 {
	flushItem() ;
	frontCount = 0 ;
	pathCount = split( FILENAME, pathWordList, "/" ) ;
	itemState = pathWordList[ pathCount - 1 ] ;
	itemName = pathWordList[ pathCount ] ; sub( /\.md$/, "", itemName ) ;
	if ( withMember == "yes" ) itemName = pathWordList[ pathCount - 2 ] "/" itemName ;
	if ( stateKey != "" ) itemState = "-" ;
}
frontCount == 1 && stateKey != "" && index( $0, stateKey ": " ) == 1 { itemState = substr( $0, length( stateKey ) + 3 ) ; }
frontCount == 1 && nameKey != "" && index( $0, nameKey ": " ) == 1 { itemName = substr( $0, length( nameKey ) + 3 ) ; }
$0 == "---" && frontCount < 2 { frontCount++ ; next ; }
frontCount >= 2 && readText == "yes" {
	lowerText = tolower( $0 ) ;
	for ( productAt = 1 ; productAt <= productCount ; productAt++ ) {
		wantedId = productIdList[ productAt ] ;
		if ( ( "," textMentions "," ) ~ ( "," wantedId "," ) ) continue ;
		if ( hasWord( lowerText, wantedId ) || ( productNameOf[ wantedId ] != "" && productNameOf[ wantedId ] != wantedId && hasWord( lowerText, productNameOf[ wantedId ] ) ) ) textMentions = addWord( textMentions, wantedId ) ;
	}
	next ;
}
frontCount != 1 { next ; }
/^(projects|mdsc-select-projects): / { lineText = $0 ; sub( /^[a-z-]+: /, "", lineText ) ; itemProjects = wordsInto( lineText, itemProjects ) ; }
/^(products|item-products): / { lineText = $0 ; sub( /^[a-z-]+: /, "", lineText ) ; itemProducts = wordsInto( lineText, itemProducts ) ; }
/^mdsc-project-selector: / { lineText = $0 ; sub( /^mdsc-project-selector: */, "", lineText ) ; if ( lineText != "" ) hasSelector = 1 ; }
END { flushItem() ; }
