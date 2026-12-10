## Takes a stored record, and in HDR_OPS rows `upsert<TAB>name<TAB>value` or `remove<TAB>name`; gives the record
## with those frontmatter edits. Exit 1 where the record opens with no frontmatter.
BEGIN {
	opCount = split( ENVIRON["HDR_OPS"], opRows, "\n" ) ;
	for ( opAt = 1 ; opAt <= opCount ; opAt++ ) {
		if ( opRows[opAt] == "" ) { continue ; }
		split( opRows[opAt], opField, "\t" ) ;
		if ( opField[1] == "upsert" ) { upsertValue[opField[2]] = opField[3] ; upsertOrder[++upsertCount] = opField[2] ; }
		else { removeSet[opField[2]] = 1 ; }
	}
}
NR == 1 { if ( $0 != "---" ) { noFront = 1 ; exit ; } ; inFront = 1 ; print ; next ; }
inFront && $0 == "---" {
	## The names not met in the record are added at the end of its frontmatter.
	for ( opAt = 1 ; opAt <= upsertCount ; opAt++ ) {
		if ( ! ( upsertOrder[opAt] in seenKey ) && ! ( upsertOrder[opAt] in removeSet ) ) { print upsertOrder[opAt] ": " upsertValue[upsertOrder[opAt]] ; seenKey[upsertOrder[opAt]] = 1 ; }
	}
	inFront = 0 ; print ; next ;
}
inFront {
	headerKey = $0 ; sub( /:.*$/, "", headerKey ) ;
	if ( headerKey in removeSet ) { next ; }
	if ( headerKey in upsertValue ) { if ( headerKey in seenKey ) { next ; } ; print headerKey ": " upsertValue[headerKey] ; seenKey[headerKey] = 1 ; next ; }
}
{ print ; }
END { if ( noFront ) { exit 1 ; } ; }
