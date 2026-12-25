#!/usr/bin/env awk
## Takes -v tierName (the tier the ask went to), -v holderCount (how many contacts of the tier hold the ask) and the answers on standard input, `<contact>=<verdict>` a line, in the order they came.
## Prints `open`, `closed <verdict>` or `stuck`: an owner's answer closes at once, else more than half of the holders resolving the same verdict closes it, and where no quorum can come any more it is stuck.
NF == 0 { next ; }
{
	markAt = index( $0, "=" ) ;
	if ( markAt == 0 ) { next ; } ;
	memberName = substr( $0, 1, markAt - 1 ) ;
	answerText = substr( $0, markAt + 1 ) ;
	if ( memberName == "" || answerText == "" ) { next ; } ;
	isOwner = ( tierName == "tier-owner" || memberName ~ /@tier-owner$/ ) ;
	sub( /@tier-[a-z]+$/, "", memberName ) ;
	if ( isOwner && firstOwner == "" ) { firstOwner = answerText ; } ;
	if ( ! ( memberName in verdictMap ) ) { orderList[ ++givenCount ] = memberName ; } ;
	verdictMap[memberName] = answerText ;
}
END {
	if ( firstOwner != "" ) { print "closed " firstOwner ; exit ; } ;
	if ( givenCount == 0 ) { print "open" ; exit ; } ;
	quorumCount = int( holderCount / 2 ) + 1 ;
	for ( answerAt = 1 ; answerAt <= givenCount ; answerAt++ ) { verdictCount[verdictMap[orderList[answerAt]]]++ ; } ;
	bestVerdict = "" ;
	for ( oneVerdict in verdictCount ) {
		if ( verdictCount[oneVerdict] >= quorumCount && ( bestVerdict == "" || verdictCount[oneVerdict] > verdictCount[bestVerdict] ) ) { bestVerdict = oneVerdict ; } ;
	} ;
	if ( bestVerdict != "" ) { print "closed " bestVerdict ; exit ; } ;
	leftCount = holderCount - givenCount ;
	topCount = 0 ;
	for ( oneVerdict in verdictCount ) {
		if ( verdictCount[oneVerdict] > topCount ) { topCount = verdictCount[oneVerdict] ; } ;
	} ;
	print ( topCount + leftCount >= quorumCount ? "open" : "stuck" ) ;
}
