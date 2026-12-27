## The holders of a scope. Takes the person records, as many as given, and the variables `tierNeeded` (the lowest tier that holds) and `scopeWords` (scope words, blank between, none for the team alone). The one rule, the same as
## AgentsToolsContactsTiersTierFor: the tier a contact stands at for a scope word is its own entry for that word (`scope-tiers: <word>=<tier>,...`), even where that is lower than its team tier, else its team tier (`tier:`),
## else tier-contact for a member of an organisation, else none. A suspended contact (`is-suspended: yes`) stands at none. A contact holds where it stands at least at `tierNeeded` for the team (no word given) or for any of the words. Any number of contacts hold.
## Prints a row for each, `HOLDER: <contact id>` TAB `<its highest tier there>` TAB `<team or the word>`, in the order of the files. A record that has no contact id gives none.
## With `personRows` it prints everyone in place of the holders, as the access program reads them: `person <contact id> <tier for the team or -> <scope tiers> <keywords> <name>`, a TAB between.
function rankOf( tierWord ) {
	if ( tierWord == "tier-contact" ) return 2 ;
	if ( tierWord == "tier-client" ) return 3 ;
	if ( tierWord == "tier-admin" ) return 4 ;
	if ( tierWord == "tier-owner" ) return 5 ;
	return 1 ;
}
## The record's own entry for one scope word, or nothing.
function entryFor( wordWanted,   entryAt, entryCount, entryList, foundTier ) {
	foundTier = "" ;
	entryCount = split( scopeEntries, entryList, "," ) ;
	for ( entryAt = 1 ; entryAt <= entryCount ; entryAt++ ) {
		if ( index( entryList[ entryAt ], "=" ) < 2 ) continue ;
		if ( substr( entryList[ entryAt ], 1, index( entryList[ entryAt ], "=" ) - 1 ) == wordWanted ) foundTier = substr( entryList[ entryAt ], index( entryList[ entryAt ], "=" ) + 1 ) ;
	}
	return foundTier ;
}
function flushPerson(   baseTier, bestRank, bestTier, bestVia, wordAt, gotTier, viaWord ) {
	if ( contactId != "" ) {
		if ( personSuspended ) { personTier = "" ; personOrg = "" ; scopeEntries = "" ; }
		baseTier = personTier ;
		if ( baseTier == "" && personOrg != "" ) baseTier = "tier-contact" ;
		bestRank = 0 ; bestTier = "" ; bestVia = "team" ;
		if ( wordCount == 0 ) {
			if ( baseTier != "" ) { bestRank = rankOf( baseTier ) ; bestTier = baseTier ; }
		} else {
			for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) {
				gotTier = entryFor( wordList[ wordAt ] ) ; viaWord = wordList[ wordAt ] ;
				if ( gotTier == "" ) { gotTier = baseTier ; viaWord = "team" ; }
				if ( gotTier != "" && rankOf( gotTier ) > bestRank ) { bestRank = rankOf( gotTier ) ; bestTier = gotTier ; bestVia = viaWord ; }
			}
		}
		if ( personRows ) printf "person\t%s\t%s\t%s\t%s\t%s\n", contactId, ( baseTier == "" ? "-" : baseTier ), scopeEntries, personWords, ( personName == "" ? contactId : personName ) ;
		else if ( bestTier != "" && bestRank >= rankNeeded ) printf "HOLDER: %s\t%s\t%s\n", contactId, bestTier, bestVia ;
	}
	contactId = "" ; personSuspended = 0 ; personTier = "" ; scopeEntries = "" ; personOrg = "" ; personWords = "" ; personName = "" ;
}
BEGIN {
	rankNeeded = rankOf( tierNeeded ) ;
	wordCount = split( scopeWords, wordList, " " ) ;
}
FNR == 1 { flushPerson() ; frontCount = 0 ; }
$0 == "---" { frontCount++ ; next ; }
frontCount != 1 { next ; }
/^contact-id: / { contactId = substr( $0, 13 ) ; }
/^is-suspended: yes$/ { personSuspended = 1 ; }
/^tier: / { personTier = substr( $0, 7 ) ; }
/^scope-tiers: / { scopeEntries = substr( $0, 14 ) ; }
/^organisation: / { personOrg = substr( $0, 15 ) ; }
/^keywords: / { personWords = substr( $0, 11 ) ; }
/^display-name: / { personName = substr( $0, 15 ) ; }
END { flushPerson() ; }
