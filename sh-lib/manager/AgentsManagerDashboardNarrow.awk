#!/usr/bin/env awk
## Takes the spawned-sessions registry twice, -v todayDate and, from the environment, MDAT_DASHBOARD_CONTROL and _PENDING;
## prints whole each session that has a row not closed, an open ask, an end of today or a control thread.
BEGIN {
	controlTotal = split(ENVIRON["MDAT_DASHBOARD_CONTROL"], controlLines, "\n") ;
	for (controlAt = 1 ; controlAt <= controlTotal ; controlAt++) if (split(controlLines[controlAt], controlWords, " ") >= 2) controlOf[controlWords[1]] = 1 ;
	pendingFile = ENVIRON["MDAT_DASHBOARD_PENDING"] ;
	while (pendingFile != "" && ( getline pendingLine < pendingFile ) > 0) {
		if (split(pendingLine, pendingWords, " ") < 3) continue ;
		if (( pendingWords[2] == "ask" && pendingWords[5] == "reply-pending" ) || pendingWords[2] == "board-item") askedOf[pendingWords[3]] = 1 ;
	}
}
FNR == 1 { narrowPass++ ; }
{ sessionKey = ( $2 == "-" ? $1 : $2 ) ; }
narrowPass == 1 {
	if (!( $6 == "spawn-succeeded" || $6 == "spawn-failed" || $6 == "spawn-ended-without-close" ) || ( sessionKey in controlOf ) || ( $1 in askedOf ) || ( $2 in askedOf ) || ( $8 in askedOf ) || ( todayDate != "" && substr($13, 1, 10) == todayDate )) keptOf[sessionKey] = 1 ;
	next ;
}
( sessionKey in keptOf ) { print ; }
