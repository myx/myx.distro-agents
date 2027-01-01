## AgentsRigPortalRunsRows.awk -- the runs that one person may see. Takes the rows of `--manager-session-list`, of `--product-sessions` (not asked with `seesAll=yes`), then a line `history` and the rows of `--run-history`, newest first.
## Gives a row for each run the list of sessions holds, in the order of the history, a TAB between the fields: `row <run> <id> <member> <routine> <state> <started> <ended>`, empty where there is nothing. A run that goes has no end, though one taken up again keeps the stamp of its first end.
## RUNS_HELD in the environment lists the products held, a line each, not asked with `seesAll=yes`.
## Use as `LC_ALL=C awk -v seesAll=<yes or empty> -f AgentsRigPortalRunsRows.awk`.
function plainValue( fieldText ) { return ( fieldText == "-" ? "" : fieldText ) ; }
BEGIN {
	FS = "\t" ; OFS = "\t"
	heldTotal = split( ENVIRON["RUNS_HELD"], heldList, "\n" )
	for ( heldAt = 1 ; heldAt <= heldTotal ; heldAt++ ) { if ( heldList[heldAt] != "" ) { heldProducts[heldList[heldAt]] = 1 ; } }
}
$0 == "history" { inHistory = 1 ; next ; }
inHistory && $1 == "run" && $2 in runState {
	if ( seesAll != "yes" && ! ( $3 in heldSessions ) ) { next ; }
	stateWord = runState[$2]
	if ( stateWord == "finished" || stateWord == "parked" ) { stateWord = "done" ; }
	else if ( stateWord == "unclosed" ) { stateWord = "open" ; }
	else if ( stateWord != "failed" && stateWord != "starting" ) { stateWord = "going" ; }
	print "row", $2, plainValue( $3 ), plainValue( $4 ), plainValue( $5 ), stateWord, plainValue( $7 ), ( stateWord == "going" ? "" : plainValue( $8 ) )
	next
}
!inHistory && $1 == "run" { runState[$3] = $7 ; next ; }
index( $1, "SESSION: " ) == 1 {
	productTotal = split( $3, productList, "," )
	for ( productAt = 1 ; productAt <= productTotal ; productAt++ ) { if ( productList[productAt] in heldProducts ) { heldSessions[$2] = 1 ; } }
}
