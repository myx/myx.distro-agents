## Takes `<tool> TAB <place as shown> TAB <note>` lines, with -v toolOrder (the tools in their fixed order, spaced); gives `<place> TAB <tools> TAB <note>` a line for each place and note, in the order first
## asked, its tools once each in the fixed order, then any other tool in the order asked.
BEGIN { orderTotal = split( toolOrder, orderList, " " ) ; for ( orderNo = 1 ; orderNo <= orderTotal ; orderNo++ ) { ranked[orderList[orderNo]] = 1 ; } ; }
NF >= 2 && $1 != "" {
	groupKey = $2 SUBSEP $3 ;
	if ( ! ( groupKey in groupSeen ) ) { groupSeen[groupKey] = 1 ; groupKeys[++groupTotal] = groupKey ; groupPlace[groupKey] = $2 ; groupNote[groupKey] = $3 ; }
	if ( ! ( ( groupKey, $1 ) in groupHas ) ) { groupHas[groupKey, $1] = 1 ; groupTools[groupKey, ++groupCount[groupKey]] = $1 ; }
}
END {
	for ( groupNo = 1 ; groupNo <= groupTotal ; groupNo++ ) {
		groupKey = groupKeys[groupNo] ; toolsText = "" ;
		for ( orderNo = 1 ; orderNo <= orderTotal ; orderNo++ ) {
			if ( ( groupKey, orderList[orderNo] ) in groupHas ) { toolsText = toolsText ( toolsText == "" ? "" : ", " ) orderList[orderNo] ; }
		}
		for ( toolNo = 1 ; toolNo <= groupCount[groupKey] ; toolNo++ ) {
			if ( ! ( groupTools[groupKey, toolNo] in ranked ) ) { toolsText = toolsText ( toolsText == "" ? "" : ", " ) groupTools[groupKey, toolNo] ; }
		}
		print groupPlace[groupKey] "\t" toolsText "\t" groupNote[groupKey] ;
	}
}
