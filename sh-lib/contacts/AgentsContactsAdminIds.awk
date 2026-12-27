## Takes the contact records; gives the Slack account ids of those at tier-admin and tier-owner who are not suspended, the id alone without its team, one a line, each once.
function flushRecord(   partCount, partList, partAt, entryText, colonAt, entryValue) {
	if ( recordSuspended || !( recordTier in keepTier ) ) { return ; }
	partCount = split( recordSlack, partList, /, */ )
	for ( partAt = 1 ; partAt <= partCount ; partAt++ ) {
		entryText = partList[partAt] ; colonAt = index( entryText, ":" )
		if ( colonAt == 0 ) { continue ; }
		entryValue = substr( entryText, colonAt + 1 )
		if ( entryValue == "" || ( entryValue in seenId ) ) { continue ; }
		seenId[entryValue] = 1 ; print entryValue ;
	}
}
BEGIN {
	tierCount = split( "tier-admin tier-owner", tierList, " " )
	for ( tierAt = 1 ; tierAt <= tierCount ; tierAt++ ) { keepTier[tierList[tierAt]] = 1 ; }
}
FNR == 1 { flushRecord() ; recordSuspended = 0 ; recordTier = "" ; recordSlack = "" ; inFront = 0 ; }
$0 == "---" { inFront = !inFront ; next ; }
!inFront { next ; }
$0 == "is-suspended: yes" { recordSuspended = 1 ; next ; }
index( $0, "tier: " ) == 1 { recordTier = substr( $0, 7 ) ; next ; }
index( $0, "slack-id: " ) == 1 { recordSlack = recordSlack ", " substr( $0, 11 ) ; next ; }
END { flushRecord() ; }
