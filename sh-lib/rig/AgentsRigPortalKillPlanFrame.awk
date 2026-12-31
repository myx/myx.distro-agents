## AgentsRigPortalKillPlanFrame.awk -- the frame `kill-plan` of the rig portal: {id, runs [{run, member, stays}], questions [{id, member, stays}], records}. Takes the rows of `--manager-session-kill --plan`.
## A run that lives on another host stays, and so does a question that waits for the owner of the rig. A question names the member whose run asked it, empty where no run of the session did.
## Use as `LC_ALL=C awk -v sessionId=<id> -f AgentsRigJsonEmit.awk -f AgentsRigPortalKillPlanFrame.awk`.
function emitPair( pairName, pairValue ) { printf "\"%s\":\"", pairName ; emitText( pairValue ) ; printf "\"" ; }
function emitRow( rowName, rowId, rowMember, rowStays ) { printf "{" ; emitPair( rowName, rowId ) ; printf "," ; emitPair( "member", rowMember ) ; printf ",\"stays\":%s}", ( rowStays ? "true" : "false" ) ; }
BEGIN { FS = "\t" ; }
$1 == "kill" { runMember[$3] = $4 ; if ( ! ( $2 in runMember ) ) { runMember[$2] = $4 ; } }
$1 == "kill" && ( $5 == "would-end" || $5 == "other-host" ) { runList[++runTotal] = $3 ; runStays[runTotal] = ( $5 == "other-host" ) ; }
$1 == "dismiss" { askList[++askTotal] = $3 ; askRun[askTotal] = $4 ; askStays[askTotal] = ( $5 == "kept-for-owner" ) ; }
$1 == "close" && $5 == "would-close" { recordTotal++ ; }
END {
	printf "{\"command\":\"kill-plan\",\"arguments\":{" ; emitPair( "id", sessionId ) ; printf ",\"runs\":["
	for ( rowAt = 1 ; rowAt <= runTotal ; rowAt++ ) { if ( rowAt > 1 ) { printf "," ; } emitRow( "run", runList[rowAt], runMember[runList[rowAt]], runStays[rowAt] ) ; }
	printf "],\"questions\":["
	for ( rowAt = 1 ; rowAt <= askTotal ; rowAt++ ) { if ( rowAt > 1 ) { printf "," ; } emitRow( "id", askList[rowAt], runMember[askRun[rowAt]], askStays[rowAt] ) ; }
	printf "],\"records\":%d}}\n", recordTotal
}
