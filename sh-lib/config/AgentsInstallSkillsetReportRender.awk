#!/usr/bin/env awk

# Takes -F TAB and install report rows `<member> <outcome> <who> <home> <workspace>`. Gives the skillset install report: one row per member, sorted, with its worst outcome.
{
	memberSeen[$1] = 1 ; memberRefs[$1]++ ;
	if ( $5 != "-" && $5 != "" ) { memberWho[$1] = $3 ; memberHome[$1] = $4 ; memberWspace[$1] = $5 ; }
	else if ( memberWho[$1] == "" ) { memberWho[$1] = $3 ; }
	if ( $2 == "error" ) { memberRank[$1] = 4 ; }
	else if ( $2 == "deleted" && memberRank[$1] < 3 ) { memberRank[$1] = 3 ; }
	else if ( $2 == "updated" && memberRank[$1] < 2 ) { memberRank[$1] = 2 ; }
	else if ( memberRank[$1] < 1 ) { memberRank[$1] = 1 ; }
}
END {
	memberTotal = 0 ;
	for ( memberName in memberSeen ) { memberOrder[++memberTotal] = memberName ; }
	for ( orderAt = 1 ; orderAt < memberTotal ; orderAt++ ) {
		for ( swapAt = orderAt + 1 ; swapAt <= memberTotal ; swapAt++ ) {
			if ( memberOrder[swapAt] < memberOrder[orderAt] ) { swapTemp = memberOrder[orderAt] ; memberOrder[orderAt] = memberOrder[swapAt] ; memberOrder[swapAt] = swapTemp ; }
		}
	}
	printf "🔗 magic-team skillset: %d members\n", memberTotal ;
	printf "   %-2s %-20s %-8s %5s %5s %6s\n", "", "MEMBER", "OP", "REFS", "HOME", "WSPACE" ;
	for ( orderAt = 1 ; orderAt <= memberTotal ; orderAt++ ) {
		memberName = memberOrder[orderAt] ;
		opText = ( memberRank[memberName] == 4 ) ? "ERROR" : ( memberRank[memberName] == 3 ) ? "DELETED" : ( memberRank[memberName] == 2 ) ? "UPDATED" : "KEPT" ;
		if ( memberWspace[memberName] == "" ) { memberHome[memberName] = "-" ; memberWspace[memberName] = "-" ; }
		printf "   %-2s %-20s %-8s %5d %5s %6s\n", memberWho[memberName], memberName, opText, memberRefs[memberName], memberHome[memberName], memberWspace[memberName] ;
	}
}
