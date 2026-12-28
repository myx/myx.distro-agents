## AgentsRigPortalClosedFrame.awk -- the frame `closed-sessions` of the rig portal: {items [{id, member, routine, started, closed, word}], more, page}.
## Takes the rows of `--product-sessions` (none with `seesAll=yes`), then a line `closed` and the lines of the closed index, newest first, from the first page on. A session is its newest line.
## CLOSED_HELD in the environment lists the products held, a line each. A page is 40 lines of the index, and `more` says a session stands on a later one.
## Use as `LC_ALL=C awk -v seesAll=<yes or empty> -v pageNumber=<page> -f AgentsRigJsonEmit.awk -f AgentsRigPortalClosedFrame.awk`.
function emitPair( pairName, pairValue ) { printf "\"%s\":\"", pairName ; emitText( pairValue == "-" ? "" : pairValue ) ; printf "\"" ; }
function momentText( momentValue ) { gsub( "_", " ", momentValue ) ; return momentValue ; }
BEGIN {
	FS = "\t"
	heldTotal = split( ENVIRON["CLOSED_HELD"], heldList, "\n" )
	for ( heldAt = 1 ; heldAt <= heldTotal ; heldAt++ ) { if ( heldList[heldAt] != "" ) { heldProducts[heldList[heldAt]] = 1 ; } }
	pageFirst = pageNumber * 40
	printf "{\"command\":\"closed-sessions\",\"arguments\":{\"items\":["
}
$0 == "closed" { inClosed = 1 ; next ; }
! inClosed {
	if ( index( $1, "SESSION: " ) != 1 ) { next ; }
	productTotal = split( $3, productList, "," )
	for ( productAt = 1 ; productAt <= productTotal ; productAt++ ) { if ( productList[productAt] in heldProducts ) { heldSessions[$2] = 1 ; } }
	next
}
NF < 8 { next ; }
{ lineAt++ ; if ( $2 in idSeen ) { next ; } ; idSeen[$2] = 1 ; }
lineAt <= pageFirst { next ; }
lineAt > pageFirst + 40 { hasMore = 1 ; next ; }
seesAll != "yes" && ! ( $2 in heldSessions ) { next ; }
{
	printf "%s{", ( shownTotal++ ? "," : "" )
	emitPair( "id", $2 ) ; printf ","
	emitPair( "member", $3 ) ; printf ","
	emitPair( "routine", $4 ) ; printf ","
	emitPair( "started", momentText( $8 ) ) ; printf ","
	emitPair( "closed", momentText( $6 ) ) ; printf ","
	emitPair( "word", $7 ) ; printf "}"
}
END { printf "],\"more\":%s,\"page\":%d}}\n", ( hasMore ? "true" : "false" ), pageNumber ; }
