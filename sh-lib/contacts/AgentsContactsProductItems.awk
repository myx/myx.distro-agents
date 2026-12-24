## The board items of the team data through the product map, in ONE pass. With a contact AND a product the product must be one the contact holds (contact, then product, then item). Takes the rows of the
## product map (`product <id> <name> ...`, `projprod <project> <product>` and `prodcontact <product> <contact> <tier>`, the first file, a pipe) and then the item files, as many as given. The variables:
## `product` (keep one product), `contact` and `tier` (keep the products the contact holds at that tier or higher), `bytext` (yes: read the text too). Prints a row for each item kept,
## `ITEM: <state>` TAB `<item name>` TAB `<products, comma separated, or ->` TAB `<projects, comma separated, or ->` TAB `<yes where it names a project selector, which is not expanded, else no>`.
## An item names projects with `mdsc-select-projects` (a list) and the old `projects:` line, and products with the old `products:` line and the key `item-products`. The products of a project are the map’s. The state is the folder of the file.
## With `-v bytext=yes` the text of an item after its front matter is read too: a product whose id, or whose name, stands in it as a word (case ignored, a letter or digit on either side makes it no word) is a mention.
## The row gets a sixth field with the mentions, or `-`, and the filters count a mention as the product. The names come from the `product` rows of the map.
function rank( word ) {
	if ( word == "tier-contact" ) return 2 ;
	if ( word == "tier-client" ) return 3 ;
	if ( word == "tier-admin" ) return 4 ;
	if ( word == "tier-owner" ) return 5 ;
	return 1 ;
}
function addWord( list, word ) {
	if ( word == "" ) return list ;
	if ( ( "," list "," ) ~ ( "," word "," ) ) return list ;
	return list ( list == "" ? "" : "," ) word ;
}
function wordsInto( text, list,   count, parts, at ) {
	count = split( text, parts, /[ ,]+/ ) ;
	for ( at = 1 ; at <= count ; at++ ) list = addWord( list, parts[at] ) ;
	return list ;
}
function sorted( list,   count, parts, at, held, back ) {
	count = split( list, parts, "," ) ;
	for ( at = 2 ; at <= count ; at++ ) { held = parts[at] ; back = at - 1 ; while ( back >= 1 && parts[back] > held ) { parts[back + 1] = parts[back] ; back-- ; } parts[back + 1] = held ; }
	list = "" ;
	for ( at = 1 ; at <= count ; at++ ) list = list ( at == 1 ? "" : "," ) parts[at] ;
	return list ;
}
function hasWord( text, word,   start, at, before, after, size ) {
	size = length( word ) ; start = 1 ;
	while ( ( at = index( substr( text, start ), word ) ) > 0 ) {
		at += start - 1 ;
		before = ( at == 1 ) ? "" : substr( text, at - 1, 1 ) ;
		after = substr( text, at + size, 1 ) ;
		if ( before !~ /[a-z0-9]/ && after !~ /[a-z0-9]/ ) return 1 ;
		start = at + 1 ;
	}
	return 0 ;
}
function flush(   count, parts, at, kept, viaCount, viaAt, viaParts, keyed, held, any ) {
	if ( itemName == "" ) return ;
	keyed = products ;
	count = split( projects, parts, "," ) ;
	for ( at = 1 ; at <= count ; at++ ) {
		viaCount = split( projectProducts[ parts[at] ], viaParts, "," ) ;
		for ( viaAt = 1 ; viaAt <= viaCount ; viaAt++ ) keyed = addWord( keyed, viaParts[viaAt] ) ;
	}
	held = keyed ;
	count = split( mentions, parts, "," ) ;
	for ( at = 1 ; at <= count ; at++ ) held = addWord( held, parts[at] ) ;
	kept = 1 ;
	if ( product != "" && ( "," held "," ) !~ ( "," product "," ) ) kept = 0 ;
	if ( contact != "" && product != "" ) {
		if ( ! ( product in mayHold ) ) kept = 0 ;
	} else if ( contact != "" ) {
		any = 0 ;
		count = split( held, parts, "," ) ;
		for ( at = 1 ; at <= count ; at++ ) if ( parts[at] in mayHold ) any = 1 ;
		if ( ! any ) kept = 0 ;
	}
	if ( kept ) {
		printf "ITEM: %s\t%s\t%s\t%s\t%s", itemState, itemName, ( keyed == "" ? "-" : sorted( keyed ) ), ( projects == "" ? "-" : projects ), ( selector ? "yes" : "no" ) ;
		if ( bytext == "yes" ) printf "\t%s", ( mentions == "" ? "-" : sorted( mentions ) ) ;
		printf "\n" ;
	}
	itemName = "" ; products = "" ; projects = "" ; selector = 0 ; mentions = "" ;
}
BEGIN { FS = "\t" ; need = rank( tier ) ; }
FILENAME ~ /^\/dev\/fd\// {
	if ( $1 == "projprod" ) projectProducts[ $2 ] = addWord( projectProducts[ $2 ], $3 ) ;
	else if ( $1 == "prodcontact" && contact != "" && $3 == contact && rank( $4 ) >= need ) mayHold[ $2 ] = 1 ;
	else if ( $1 == "product" ) { productIds[ ++productCount ] = $2 ; productName[ $2 ] = tolower( $3 ) ; }
	next ;
}
FNR == 1 {
	flush() ;
	front = 0 ;
	pathParts = split( FILENAME, pathWords, "/" ) ;
	itemState = pathWords[ pathParts - 1 ] ;
	itemName = pathWords[ pathParts ] ; sub( /\.md$/, "", itemName ) ;
}
$0 == "---" && front < 2 { front++ ; next ; }
front >= 2 && bytext == "yes" {
	lowText = tolower( $0 ) ;
	for ( at = 1 ; at <= productCount ; at++ ) {
		wanted = productIds[at] ;
		if ( ( "," mentions "," ) ~ ( "," wanted "," ) ) continue ;
		if ( hasWord( lowText, wanted ) || ( productName[wanted] != "" && productName[wanted] != wanted && hasWord( lowText, productName[wanted] ) ) ) mentions = addWord( mentions, wanted ) ;
	}
	next ;
}
front != 1 { next ; }
/^(projects|mdsc-select-projects): / { line = $0 ; sub( /^[a-z-]+: /, "", line ) ; projects = wordsInto( line, projects ) ; }
/^(products|item-products): / { line = $0 ; sub( /^[a-z-]+: /, "", line ) ; products = wordsInto( line, products ) ; }
/^mdsc-project-selector: / { line = $0 ; sub( /^mdsc-project-selector: */, "", line ) ; if ( line != "" ) selector = 1 ; }
END { flush() ; }
