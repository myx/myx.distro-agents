## For the checks of the asking tools: the ask outcomes a tool description does not name.
## Takes: the wire's source. Gives: "missing:<name> " for each outcome never written there, or nothing.
BEGIN { outcomeCount = split("RECEIVED POSTED ALREADY-OPEN DISMISSED TIMEOUT CLOSED CLARIFIED", outcomeList, " ") ; }
{
	for ( outcomeAt = 1 ; outcomeAt <= outcomeCount ; outcomeAt++ ) {
		if ( index($0, "ASK-RESULT: " outcomeList[outcomeAt]) ) { outcomeSeen[outcomeAt] = 1 ; }
	}
}
END {
	for ( outcomeAt = 1 ; outcomeAt <= outcomeCount ; outcomeAt++ ) {
		if ( ! ( outcomeAt in outcomeSeen ) ) { printf "missing:%s ", outcomeList[outcomeAt] ; }
	}
}
