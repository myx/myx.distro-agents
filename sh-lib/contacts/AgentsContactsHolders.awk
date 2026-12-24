## The holders of a scope. Takes the person records, as many as given, and the variables `tier` (the lowest tier that holds) and `words` (scope words, blank between, none for the team alone). A contact holds where its
## tier for the team, or its tier for any of the words (its `scope-tiers: <word>=<tier>,...` entry), is at least `tier`. Any number of contacts hold. Prints a row for each, `<contact id> <its highest tier there> <team or the word>`,
## a TAB between, in the order of the files. A record that has no contact id gives none.
function rank( tierWord ) {
	if ( tierWord == "tier-contact" ) return 2 ;
	if ( tierWord == "tier-client" ) return 3 ;
	if ( tierWord == "tier-admin" ) return 4 ;
	if ( tierWord == "tier-owner" ) return 5 ;
	return 1 ;
}
function flush(   best, bestTier, bestVia, at, entries, entry, scope, entryTier, wordAt) {
	if ( who != "" ) {
		best = rank( tierOf ) ; bestTier = tierOf ; bestVia = "team" ;
		entries = split( scopes, entry, "," ) ;
		for ( at = 1 ; at <= entries ; at++ ) {
			if ( index( entry[at], "=" ) < 2 ) continue ;
			scope = substr( entry[at], 1, index( entry[at], "=" ) - 1 ) ;
			entryTier = substr( entry[at], index( entry[at], "=" ) + 1 ) ;
			if ( ! ( scope in wanted ) ) continue ;
			if ( rank( entryTier ) > best ) { best = rank( entryTier ) ; bestTier = entryTier ; bestVia = scope ; }
		}
		if ( best >= need ) printf "%s\t%s\t%s\n", who, bestTier, bestVia ;
	}
	who = "" ; tierOf = "" ; scopes = "" ;
}
BEGIN {
	need = rank( tier ) ;
	wordCount = split( words, wordList, " " ) ;
	for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) wanted[ wordList[wordAt] ] = 1 ;
}
FNR == 1 { flush() ; front = 0 ; }
$0 == "---" { front++ ; next ; }
front != 1 { next ; }
/^contact-id: / { who = substr( $0, 13 ) ; }
/^tier: / { tierOf = substr( $0, 7 ) ; }
/^scope-tiers: / { scopes = substr( $0, 14 ) ; }
END { flush() ; }
