## AgentsRigPortalSessionTier.awk -- the tier by which one contact is shown one session, or exit 3 where the contact may not see it. Takes the rows of `--all-contacts`, then of `--product-sessions`.
## With no role, and in the role `team`, tier-admin and tier-owner of the team see every session. Anyone else, and either of them in the role `product:<id>`, or of several with a space between, sees one of a product held at tier-client or higher: in `team` at the tier of the team.
## The highest tier held for a product of the session can only lower what the person is shown.
## Use as `LC_ALL=C awk -v contactId=<id> -v roleGroup=<groups or empty> -v personTier=<tier> -v sessionId=<id> -f AgentsRigPortalSessionTier.awk`.
BEGIN {
	FS = "\t"
	split( "tier-moot tier-contact tier-client tier-admin tier-owner", tierWords, " " )
	for ( tierNumber in tierWords ) { tierRank[tierWords[tierNumber]] = tierNumber + 0 ; }
}
$1 == "contact" && $2 == contactId {
	teamTier = $9
	scopeCount = split( $7, scopeEntries, "," )
	for ( scopeIndex = 1 ; scopeIndex <= scopeCount ; scopeIndex++ ) { if ( split( scopeEntries[scopeIndex], scopePair, "=" ) == 2 ) { ownTier[scopePair[1]] = scopePair[2] ; } }
	next
}
index( $1, "SESSION: " ) == 1 && $2 == sessionId {
	productTotal = split( $3, productList, "," )
	for ( productAt = 1 ; productAt <= productTotal ; productAt++ ) {
		productId = productList[productAt]
		heldTier = ( productId in ownTier ? ownTier[productId] : teamTier )
		if ( productId == "-" || ( roleGroup == "team" ? heldTier != teamTier && tierRank[teamTier] < tierRank["tier-admin"] : roleGroup != "" && index( " " roleGroup " ", " product:" productId " " ) == 0 ) ) { continue ; }
		heldRank = tierRank[heldTier] + 0
		if ( heldRank > bestRank ) { bestRank = heldRank ; }
	}
}
END {
	personRank = tierRank[personTier] + 0
	if ( ! ( ( roleGroup == "" || roleGroup == "team" ) && personRank >= tierRank["tier-admin"] ) && bestRank < tierRank["tier-client"] ) { exit 3 ; }
	print tierWords[( bestRank > 0 && bestRank < personRank ? bestRank : personRank )]
}
