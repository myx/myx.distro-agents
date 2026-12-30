## AgentsRigPortalProductFrame.awk -- the frame `product-card` of the rig portal: {id, name, summary, projects [], tracker [{key, address}], wiki [{key, address}], people [{account, name, tier, note}], counts}. Takes the rows of AgentsToolsRigProductCard.
## `counts` names each number by the list it opens: `dispatch` [{state, count}] in the order the states come, `sessions`, the active ones as the page lists them, and `stuck`. It is empty where PRODUCT_COUNTS is.
## `people` are the contacts that hold it, and `note` is `suspended` where one is.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalProductFrame.awk`, with PRODUCT_COUNTS, yes or empty, in the environment.
function emitPair( pairName, pairValue ) { printf "\"%s\":\"", pairName ; emitText( pairValue == "-" ? "" : pairValue ) ; printf "\"" ; }
function emitKeys( listName, keyText, addressStart,   keyList, keyTotal, keyAt ) {
	printf ",\"%s\":[", listName
	keyTotal = ( keyText == "-" ? 0 : split( keyText, keyList, /, */ ) )
	for ( keyAt = 1 ; keyAt <= keyTotal ; keyAt++ ) {
		printf "%s{", ( keyAt > 1 ? "," : "" )
		emitPair( "key", keyList[keyAt] ) ; printf ","
		emitPair( "address", ( addressStart != "" ? addressStart keyList[keyAt] : "" ) ) ; printf "}"
	}
	printf "]"
}
BEGIN { FS = "\t" ; }
$1 == "product" { productId = $2 ; productName = $3 ; productSummary = $4 ; wikiKeys = $5 ; trackerKeys = $6 ; projectText = $7 ; next ; }
$1 == "site" && $3 ~ /^[A-Za-z0-9.-]+$/ { siteStart[$2] = "https://" $3 ( $2 == "jira" ? "/browse/" : "/wiki/spaces/" ) ; next ; }
$1 == "person" { personRows[++personTotal] = $0 ; next ; }
index( $1, "ITEM: " ) == 1 { stateName = substr( $1, 7 ) ; if ( ! ( stateName in stateCount ) ) { stateList[++stateTotal] = stateName ; } ; stateCount[stateName]++ ; next ; }
index( $1, "SESSION: " ) == 1 { productSessions[$2] ; next ; }
$1 == "session" { if ( $2 in productSessions ) { sessionCount++ ; } ; next ; }
$1 == "row" { stuckCount++ ; }
END {
	printf "{\"command\":\"product-card\",\"arguments\":{"
	emitPair( "id", "product:" productId ) ; printf ","
	emitPair( "name", productName ) ; printf ","
	emitPair( "summary", productSummary ) ; printf ",\"projects\":["
	projectTotal = ( projectText == "-" ? 0 : split( projectText, projectList, /, */ ) )
	for ( projectAt = 1 ; projectAt <= projectTotal ; projectAt++ ) { printf "%s\"", ( projectAt > 1 ? "," : "" ) ; emitText( projectList[projectAt] ) ; printf "\"" ; }
	printf "]"
	emitKeys( "tracker", trackerKeys, siteStart["jira"] )
	emitKeys( "wiki", wikiKeys, siteStart["confluence"] )
	printf ",\"people\":["
	for ( personAt = 1 ; personAt <= personTotal ; personAt++ ) {
		split( personRows[personAt], personFields, "\t" ) ; printf "%s{", ( personAt > 1 ? "," : "" )
		emitPair( "account", personFields[2] ) ; printf "," ; emitPair( "name", personFields[3] ) ; printf "," ; emitPair( "tier", personFields[4] ) ; printf "," ; emitPair( "note", personFields[5] ) ; printf "}"
	}
	printf "],\"counts\":{"
	if ( ENVIRON["PRODUCT_COUNTS"] == "yes" ) {
		printf "\"dispatch\":["
		for ( stateAt = 1 ; stateAt <= stateTotal ; stateAt++ ) { printf "%s{", ( stateAt > 1 ? "," : "" ) ; emitPair( "state", stateList[stateAt] ) ; printf ",\"count\":%d}", stateCount[stateList[stateAt]] ; }
		printf "],\"sessions\":%d,\"stuck\":%d", sessionCount, stuckCount
	}
	printf "}}}\n"
}
