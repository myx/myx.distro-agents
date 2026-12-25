## Takes the measured rows of the sessions registry (13 words a row, the last a state); gives `<session id> <word> <hosts>` a line for each session, in the order met: `running`, `open`, `foreign` (with the hosts of the
## runs of other machines, comma-separated), `unmeasured` or `finished`, `-` for no hosts. A row with no session id, or with a state outside the known list, names no session. A run that failed or finished is not open.
NF != 13 || $2 == "-" { next ; }
$13 != "thinking" && $13 != "tool" && $13 != "waiting" && $13 != "ready" && $13 != "idling" && $13 != "paused" && $13 != "failed" && $13 != "finished" && $13 != "unclosed" { next ; }
{
	if ( ! ( $2 in judgedSeen ) ) { judgedSeen[$2] = 1 ; judgedOrder[++judgedCount] = $2 ; }
	if ( $12 == "running" ) { judgedAlive[$2]++ ; next ; }
	if ( $13 == "failed" || $13 == "finished" ) { next ; }
	if ( $12 == "remote" ) {
		judgedForeign[$2]++ ;
		if ( index( "," judgedHosts[$2] ",", "," $4 "," ) == 0 ) { judgedHosts[$2] = judgedHosts[$2] ( judgedHosts[$2] == "" ? "" : "," ) $4 ; }
		next ;
	}
	if ( $12 == "gone" ) { judgedOpen[$2]++ ; next ; }
	judgedUnmeasured[$2]++ ;
}
END {
	for ( judgedAt = 1 ; judgedAt <= judgedCount ; judgedAt++ ) {
		judgedId = judgedOrder[judgedAt] ;
		judgedWord = "finished" ;
		if ( judgedAlive[judgedId] ) { judgedWord = "running" ; } else if ( judgedOpen[judgedId] ) { judgedWord = "open" ; } else if ( judgedForeign[judgedId] ) { judgedWord = "foreign" ; } else if ( judgedUnmeasured[judgedId] ) { judgedWord = "unmeasured" ; }
		print judgedId, judgedWord, ( judgedHosts[judgedId] == "" ? "-" : judgedHosts[judgedId] ) ;
	}
}
