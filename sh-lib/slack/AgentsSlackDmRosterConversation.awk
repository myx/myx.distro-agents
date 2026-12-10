## The direct conversation a session's DMs roster names for one person under one sending identity.
## Takes (with -F '|'): wantIdentity="identity=<which>", wantParty="counterparty=<account id>", then the roster.
## Gives: that conversation's id, or nothing.
$1 == "CONV" && $2 == wantIdentity {
	rowId = ""
	rowHit = 0
	for ( fieldAt = 3 ; fieldAt <= NF ; fieldAt++ ) {
		if ( $fieldAt == wantParty ) { rowHit = 1 ; }
		if ( $fieldAt ~ /^id=/ ) { rowId = substr($fieldAt, 4) ; }
	}
	if ( rowHit && rowId != "" ) { print rowId ; exit ; }
}
