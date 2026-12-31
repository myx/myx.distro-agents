## AgentsRigPortalHeld.awk -- the products one contact holds at `leastTier` (tier-client where it is left out) or higher, a line each, or with `listKind=projects` the projects of those products. Takes the rows of `--all-contacts`, then of `--product-map`.
## With `listKind=people` the other way round: the contacts that hold the product of `roleGroup`, a row `person <id> <name> <tier> <suspended or ->` each, from the rows of `--all-contacts` alone.
## For a product its own entry counts, even where it is lower than the team tier. With `roleGroup` as `product:<id>`, or several of them with a space between, those products alone. As `team` it is the role of the tier of the team, which has no product held at another tier.
## Use as `LC_ALL=C awk -v contactId=<id> -v roleGroup=<groups or empty> -v listKind=products|projects|people -v leastTier=<tier or empty> -f AgentsRigPortalHeld.awk`.
BEGIN {
	FS = "\t"
	split( "tier-moot tier-contact tier-client tier-admin tier-owner", tierWords, " " )
	for ( tierNumber in tierWords ) { tierRank[tierWords[tierNumber]] = tierNumber + 0 ; }
	rowKind = ( listKind == "projects" ? "projprod" : "product" )
}
listKind == "people" {
	if ( $1 != "contact" ) { next ; }
	heldTier = $9 ; scopeCount = split( $7, scopeEntries, "," )
	for ( scopeIndex = 1 ; scopeIndex <= scopeCount ; scopeIndex++ ) { if ( split( scopeEntries[scopeIndex], scopePair, "=" ) == 2 && "product:" scopePair[1] == roleGroup ) { heldTier = scopePair[2] ; } }
	if ( tierRank[heldTier] >= tierRank[( leastTier != "" ? leastTier : "tier-client" )] ) { printf "person\t%s\t%s\t%s\t%s\n", $2, $3, heldTier, $10 ; }
	next
}
$1 == "contact" && $2 == contactId {
	teamTier = $9
	scopeCount = split( $7, scopeEntries, "," )
	for ( scopeIndex = 1 ; scopeIndex <= scopeCount ; scopeIndex++ ) { if ( split( scopeEntries[scopeIndex], scopePair, "=" ) == 2 ) { ownTier[scopePair[1]] = scopePair[2] ; } }
	next
}
$1 == rowKind {
	productId = ( rowKind == "projprod" ? $3 : $2 )
	heldTier = ( productId in ownTier ? ownTier[productId] : teamTier )
	if ( roleGroup == "team" ? heldTier != teamTier : roleGroup != "" && index( " " roleGroup " ", " product:" productId " " ) == 0 ) { next ; }
	if ( tierRank[heldTier] >= tierRank[( leastTier != "" ? leastTier : "tier-client" )] && ! lineSeen[$2]++ ) { print $2 ; }
}
