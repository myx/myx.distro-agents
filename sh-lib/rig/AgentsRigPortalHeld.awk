## AgentsRigPortalHeld.awk -- the products one contact holds at `leastTier` (tier-client where it is left out) or higher, a line each, or with `listKind=projects` the projects of those products. Takes the rows of `--all-contacts`, then of `--product-map`.
## For a product its own entry counts, even where it is lower than the team tier. With `roleGroup` as `product:<id>`, that product alone.
## Use as `LC_ALL=C awk -v contactId=<id> -v roleGroup=<group or empty> -v listKind=products|projects -v leastTier=<tier or empty> -f AgentsRigPortalHeld.awk`.
BEGIN {
	FS = "\t"
	split( "tier-moot tier-contact tier-client tier-admin tier-owner", tierWords, " " )
	for ( tierNumber in tierWords ) { tierRank[tierWords[tierNumber]] = tierNumber + 0 ; }
	rowKind = ( listKind == "projects" ? "projprod" : "product" )
}
$1 == "contact" && $2 == contactId {
	teamTier = $9
	scopeCount = split( $7, scopeEntries, "," )
	for ( scopeIndex = 1 ; scopeIndex <= scopeCount ; scopeIndex++ ) { if ( split( scopeEntries[scopeIndex], scopePair, "=" ) == 2 ) { ownTier[scopePair[1]] = scopePair[2] ; } }
	next
}
$1 == rowKind {
	productId = ( rowKind == "projprod" ? $3 : $2 )
	if ( roleGroup != "" && roleGroup != "product:" productId ) { next ; }
	if ( tierRank[( productId in ownTier ? ownTier[productId] : teamTier )] >= tierRank[( leastTier != "" ? leastTier : "tier-client" )] && ! lineSeen[$2]++ ) { print $2 ; }
}
