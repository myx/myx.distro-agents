## AgentsRigPortalStuckFrame.awk -- the rows of AgentsRigPortalStuckRows.awk, in their order, as the frame `stuck-items` of the rig portal: {counts, items, more}.
## counts {<kind>: number}, over all rows; items [{kind, id, name, state, since, waits, holds, products, device, run}], the first ones. `since` is a number where it is seconds since 1970, else a text.
## Use as `LC_ALL=C awk -v shownLimit=<number> -f AgentsRigJsonEmit.awk -f AgentsRigPortalStuckFrame.awk`.
function emitPair( pairName, pairValue ) { printf ",\"%s\":\"", pairName ; emitText( pairValue ) ; printf "\"" ; }
BEGIN { FS = "\t" ; }
$1 == "row" { kindNumbers[$5]++ ; if ( ++rowTotal <= shownLimit ) { shownRows[rowTotal] = $0 ; } }
END {
	printf "{\"command\":\"stuck-items\",\"arguments\":{\"counts\":{"
	kindTotal = split( "question review item session run", kindWords, " " )
	for ( kindAt = 1 ; kindAt <= kindTotal ; kindAt++ ) {
		if ( kindWords[kindAt] in kindNumbers ) { printf "%s\"%s\":%d", ( countEmitted++ ? "," : "" ), kindWords[kindAt], kindNumbers[kindWords[kindAt]] ; }
	}
	printf "},\"items\":["
	for ( rowAt = 1 ; rowAt <= rowTotal && rowAt <= shownLimit ; rowAt++ ) {
		split( shownRows[rowAt], rowFields, "\t" )
		printf "%s{\"kind\":\"%s\",\"holds\":%d", ( rowAt > 1 ? "," : "" ), rowFields[5], rowFields[2]
		emitPair( "id", rowFields[4] ) ; emitPair( "name", rowFields[6] ) ; emitPair( "state", rowFields[7] )
		if ( rowFields[8] ~ /^[1-9][0-9]*$/ ) { printf ",\"since\":%s", rowFields[8] ; } else { emitPair( "since", rowFields[8] ) ; }
		emitPair( "waits", rowFields[9] ) ; emitPair( "products", rowFields[10] ) ; emitPair( "device", rowFields[11] ) ; emitPair( "run", rowFields[12] )
		printf "}"
	}
	printf "],\"more\":%s}}\n", ( rowTotal > shownLimit ? "true" : "false" )
}
