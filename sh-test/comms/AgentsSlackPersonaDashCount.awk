## For AgentsSlackClientPersonaCheck: how many of one member's three name fields are a dash.
## Takes: wantMember, then the names registry. Gives: the count.
$1 == wantMember {
	for ( fieldAt = 3 ; fieldAt <= 5 ; fieldAt++ ) { if ( $fieldAt == "-" ) { dashCount++ ; } ; }
}
END { print dashCount + 0 ; }
