## The tier rule of the contact holders, functions only, loaded with -f beside the program that uses it (AgentsContactsHolders.awk, AgentsContactsHoldersEach.awk, AgentsContactsProductItems.awk), so that one change of it reaches them all.
## rankOf( tier word ): the rank of a tier, 5 for tier-owner down to 2 for tier-contact, 1 for any other word.
## entryFor( scope word ): the tier of the record's own entry for that word in the global scopeEntries (`<word>=<tier>,...`), or nothing.
function rankOf( tierWord ) {
	if ( tierWord == "tier-contact" ) { return 2 ; } ;
	if ( tierWord == "tier-client" ) { return 3 ; } ;
	if ( tierWord == "tier-admin" ) { return 4 ; } ;
	if ( tierWord == "tier-owner" ) { return 5 ; } ;
	return 1 ;
}
function entryFor( wordWanted,   entryAt, entryCount, entryList, foundTier ) {
	foundTier = "" ;
	entryCount = split( scopeEntries, entryList, "," ) ;
	for ( entryAt = 1 ; entryAt <= entryCount ; entryAt++ ) {
		if ( index( entryList[ entryAt ], "=" ) < 2 ) { continue ; } ;
		if ( substr( entryList[ entryAt ], 1, index( entryList[ entryAt ], "=" ) - 1 ) == wordWanted ) { foundTier = substr( entryList[ entryAt ], index( entryList[ entryAt ], "=" ) + 1 ) ; } ;
	}
	return foundTier ;
}
