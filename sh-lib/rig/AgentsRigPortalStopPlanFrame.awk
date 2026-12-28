## AgentsRigPortalStopPlanFrame.awk -- the frame `stop-plan` of the rig portal: {id, runs [{run, member, routine, started, state}]}. Takes a row `<run> TAB <state>` for each run a stop reaches, in their order, then the header rows of those runs (AgentsToolsSessionStoreSessionRunHeaderRows).
## A header is the first of its name that has a value, empty where there is none.
## Use as `LC_ALL=C awk -v sessionId=<id> -f AgentsRigJsonEmit.awk -f AgentsRigPortalStopPlanFrame.awk`.
function emitPair( pairName, pairValue ) { printf "\"%s\":\"", pairName ; emitText( pairValue == "-" ? "" : pairValue ) ; printf "\"" ; }
BEGIN { FS = "\t" ; }
NF == 2 { runList[++runTotal] = $1 ; runState[$1] = $2 ; next ; }
NF >= 4 && ! ( ( $1, $3 ) in runHeader ) && $4 != "" { runHeader[$1, $3] = $4 ; }
END {
	printf "{\"command\":\"stop-plan\",\"arguments\":{" ; emitPair( "id", sessionId ) ; printf ",\"runs\":["
	for ( runAt = 1 ; runAt <= runTotal ; runAt++ ) {
		runName = runList[runAt]
		printf "%s{", ( runAt > 1 ? "," : "" )
		emitPair( "run", runName ) ; printf ","
		emitPair( "member", runHeader[runName, "owner"] ) ; printf ","
		emitPair( "routine", runHeader[runName, "routine"] ) ; printf ","
		emitPair( "started", runHeader[runName, "started-at"] ) ; printf ","
		emitPair( "state", runState[runName] ) ; printf "}"
	}
	printf "]}}\n"
}
