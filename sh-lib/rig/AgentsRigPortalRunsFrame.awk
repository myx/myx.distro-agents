## AgentsRigPortalRunsFrame.awk -- the rows of AgentsRigPortalRunsRows.awk, in their order, as the frame `runs` of the rig portal: {items, more, unnamed}, the page asked for.
## items [{run, id, member, routine, state, started, ended}]. With no `stateWanted` the failed ones that started in the 7 days before `nowText`, 20 a page, else that state, 50 a page. RUNS_AFTER in the environment names the run the page comes after, and exit 3 says no row is that run.
## A failed run that names no session is no item: with `seesAll=yes`, `unnamed` counts those of the 7 days.
## Use as `LC_ALL=C awk -v seesAll=<yes or empty> -v stateWanted=<state or empty> -v nowText=<YYYY-MM-DD_HH:MM_+hhmm> -f AgentsManagerDateMinutes.awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalRunsFrame.awk`.
function emitPair( pairName, pairValue ) { printf "\"%s\":\"", pairName ; emitText( pairValue ) ; printf "\"" ; }
function startedLately( sinceText ) { gsub( " ", "_", sinceText ) ; return dateMinutes( sinceText ) >= sinceMinutes ; }
BEGIN {
	FS = "\t"
	afterRun = ENVIRON["RUNS_AFTER"]
	isPast = ( afterRun == "" )
	pageSize = ( stateWanted == "" ? 20 : 50 )
	sinceMinutes = dateMinutes( nowText ) - 7 * 1440
}
$1 != "row" { next ; }
$3 == "" && $6 == "failed" { if ( startedLately( $7 ) ) { unnamedTotal++ ; } ; next ; }
$2 == afterRun { isPast = 1 ; next ; }
! isPast || $6 != ( stateWanted == "" ? "failed" : stateWanted ) || ( stateWanted == "" && ! startedLately( $7 ) ) { next ; }
shownTotal == pageSize { hasMore = 1 ; next ; }
{ shownRows[++shownTotal] = $0 ; }
END {
	if ( ! isPast ) { exit 3 ; }
	split( "run id member routine state started ended", itemNames, " " )
	printf "{\"command\":\"runs\",\"arguments\":{\"items\":["
	for ( rowAt = 1 ; rowAt <= shownTotal ; rowAt++ ) {
		split( shownRows[rowAt], rowFields, "\t" )
		printf "%s{", ( rowAt > 1 ? "," : "" )
		for ( nameAt = 1 ; nameAt <= 7 ; nameAt++ ) {
			if ( nameAt > 1 ) { printf "," ; }
			emitPair( itemNames[nameAt], rowFields[nameAt + 1] )
		}
		printf "}"
	}
	printf "],\"more\":%s", ( hasMore ? "true" : "false" )
	if ( seesAll == "yes" ) { printf ",\"unnamed\":%d", unnamedTotal ; }
	printf "}}\n"
}
