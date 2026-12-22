#!/usr/bin/env awk
## Takes the `session`, `run` and `counters` rows of the list of sessions, tab separated, and -v todayDate; prints one line of
## counts, in the order the caller reads them, or `none` where no counters row came.
$1 == "session" {
	sessionStates[$4]++ ;
	if ($11 == "alive") controlAlive++ ; else if ($11 == "gone") controlGone++ ;
	## The usage-limit flag of its runs, with the date the provider said it reopens: the
	## last of its refused runs wins, as the session row itself says.
	if ($13 != "-") { usageLimited++ ; if (usageLimit == "" || $13 > usageLimit) usageLimit = $13 ; }
	## EVERY REFUSAL IS FLAGGED, NOT ONLY THE USAGE LIMIT: the refused count
	## a session row carries, its last field, added into the total of every session that has one.
	if ($14 != "-" && $14 ~ /^[0-9]+$/ && $14 + 0 > 0) { refusedSessions++ ; refusedTotal += $14 ; }
	## The tokens of a session that runs now, and of one whose last run closed today, finished or
	## failed: a run the control thread of its session recorded dead reads failed, and spent its tokens today all the same.
	if ($4 == "running" || ( ( $4 == "finished" || $4 == "failed" ) && substr($6, 1, 10) == todayDate )) {
		tokenFigure = $12 ; tokenWhole = 1 ;
		if (sub(/\+$/, "", tokenFigure)) tokenWhole = 0 ;
		if (tokenFigure !~ /^[0-9]+$/) { tokenWhole = 0 ; tokenFigure = 0 ; }
		if ($4 == "running") tokensRunning += tokenFigure ; else tokensToday += tokenFigure ;
		if ($12 ~ /^[0-9]+[+]?$/) { if ($4 == "running") runningSessions++ ; else todaySessions++ ; }
		if (!tokenWhole) tokensPartial++ ;
	}
	next ;
}
$1 == "run" && $6 == "running" { if (!( $4 in memberLive )) { memberLive[$4] = 1 ; membersLive++ ; } next ; }
$1 == "counters" { countersSeen = 1 ; sessionsPaused = $3 ; agentsWorking = $4 ; agentsWaiting = $5 ; next ; }
END {
	if (!countersSeen) { print "none" ; exit ; }
	printf "read %d %d %d %d %d %d %d %d %.0f %.0f %d %d %d %d %d %d %d %s\n", sessionStates["running"], sessionStates["waiting"] + sessionStates["ready"], sessionStates["unclosed"], sessionsPaused, agentsWorking, agentsWaiting, controlAlive, controlGone, tokensRunning, tokensToday, tokensPartial, membersLive, runningSessions, todaySessions, usageLimited, refusedSessions + 0, refusedTotal + 0, ( usageLimit == "" ? "-" : usageLimit ) ;
}
