## The holders of each of several scopes in one pass. Takes the person records, as many as given, and the variables `tierNeeded` (the lowest tier that holds) and `scopeWords` (scope words, blank between, at least one).
## The rule is the one of AgentsContactsHolders.awk, both loading rankOf and entryFor from AgentsContactsTierRule.awk with -f: the tier a contact stands at for a word is its own entry for that word (`scope-tiers: <word>=<tier>,...`), even where that is
## lower than its team tier, else its team tier (`tier:`), else tier-contact for a member of an organisation, else none. A suspended contact (`is-suspended: yes`) stands at none. Prints a row for each contact and word it holds at, `<place of the word>` TAB `<word>` TAB `<contact id>` TAB
## `<its tier there>` TAB `<team or the word>`, the last saying whether the team tier or the entry of the word decided.
function flushPerson(   baseTier, wordAt, gotTier, viaWord ) {
	if ( contactId != "" ) {
		if ( personSuspended ) { personTier = "" ; personOrg = "" ; scopeEntries = "" ; } ;
		baseTier = personTier ;
		if ( baseTier == "" && personOrg != "" ) { baseTier = "tier-contact" ; } ;
		for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) {
			gotTier = entryFor( wordList[ wordAt ] ) ; viaWord = wordList[ wordAt ] ;
			if ( gotTier == "" ) { gotTier = baseTier ; viaWord = "team" ; } ;
			if ( gotTier != "" && rankOf( gotTier ) >= rankNeeded ) { printf "%d\t%s\t%s\t%s\t%s\n", wordAt, wordList[ wordAt ], contactId, gotTier, viaWord ; } ;
		}
	}
	contactId = "" ; personSuspended = 0 ; personTier = "" ; scopeEntries = "" ; personOrg = "" ;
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
END { flushPerson() ; }
