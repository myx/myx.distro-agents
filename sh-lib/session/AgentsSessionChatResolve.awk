## Takes with awk -F TAB first the stamps file of a session chat (`<block> <ts> <thread> <seen,...>`), then its index (`<block> <ts> <thread> <origin> <line> <seen>`); gives the effective index:
## each index line with the ts and thread the stamps set over it and the seen marks of both joined, one line a block.
FILENAME == ARGV[1] {
	stampNo[$1] = 1
	if ( $2 != "" && $2 != "-" ) { stampTs[$1] = $2 ; }
	if ( $3 != "" && $3 != "-" ) { stampWhere[$1] = $3 ; }
	if ( $4 != "" && $4 != "-" ) {
		seenCount = split($4, seenList, ",")
		for ( seenAt = 1 ; seenAt <= seenCount ; seenAt++ ) {
			if ( seenList[seenAt] == "" ) { continue ; }
			if ( index("," stampSeen[$1] ",", "," seenList[seenAt] ",") > 0 ) { continue ; }
			stampSeen[$1] = ( stampSeen[$1] == "" ? seenList[seenAt] : stampSeen[$1] "," seenList[seenAt] )
		}
	}
	next
}
{
	effectiveSeen = $6
	if ( $1 in stampNo ) {
		if ( stampWhere[$1] != "" && stampWhere[$1] != "-" ) { $3 = stampWhere[$1] ; }
		if ( stampTs[$1] != "" ) { $2 = stampTs[$1] ; }
		if ( stampSeen[$1] != "" ) { effectiveSeen = ( effectiveSeen == "-" || effectiveSeen == "" ) ? stampSeen[$1] : effectiveSeen "," stampSeen[$1] ; }
	}
	print $1 OFS $2 OFS $3 OFS $4 OFS $5 OFS ( effectiveSeen == "" ? "-" : effectiveSeen )
}
