#!/usr/bin/env awk

# Takes the rows of the table of sessions, then a line `@@held`, then the held item rows (TAB columns: state, item, type, owner, session, spawn, blocked-on). Gives one line for each held row: `live (<wait state>)`, `ended (<wait state>: <end>, exit <code>)` or `no session row`.
$0 == "@@held" { stateInHeld = 1 ; next ; }
! stateInHeld && NF == 13 && $1 != "columns:" && $12 ~ /^(running|gone|remote|unknown)$/ { stateBySpawn[$8] = $0 ; stateBySession[$2] = $0 ; next ; }
! stateInHeld || NF == 0 { next ; }
{
	split( $0, stateHeld, "\t" ) ;
	stateRow = ( stateHeld[6] in stateBySpawn ? stateBySpawn[stateHeld[6]] : stateBySession[stateHeld[5]] ) ;
	if ( stateRow == "" ) { print "no session row" ; next ; }
	split( stateRow, stateField, " " ) ;
	if ( stateField[12] == "running" || stateField[13] == "waiting" ) { print "live (" stateField[13] ")" ; }
	else { print "ended (" stateField[13] ": " stateField[6] ", exit " stateField[7] ")" ; }
}
