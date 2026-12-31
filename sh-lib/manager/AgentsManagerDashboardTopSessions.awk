#!/usr/bin/env awk
## Takes the rows of the list of sessions and -v todayDate=<YYYY-MM-DD>; prints `<figure>|<label>|<tokens>|<share>` for the five sessions with the most tokens, and past five the sum of the others and their number.
## Counted are the sessions that have not ended and those that ended today, where their tokens are known. A total less than the session used ends its label with `+`.
BEGIN { FS = "\t" ; OFS = "|" ; namedCount = 5 ; }
function shareOf( sessionSum ){ return tokenSum ? int(sessionSum * 100 / tokenSum + 0.5) : "" ; }
$1 == "session" && $12 ~ /^[0-9]+[+]?$/ && ( ( $4 != "finished" && $4 != "failed" ) || substr($6, 1, 10) == todayDate ) {
	labelText = ( $3 == "-" || $3 == "" ) ? $2 : $3 ;
	## the cut counts bytes, and leaves no part of a letter
	if (length(labelText) > 40) { labelText = substr(labelText, 1, 41) ; sub(/([\300-\377][\200-\277]*|.)$/, "", labelText) ; }
	sessionLabel[++sessionCount] = labelText ( $12 ~ /[+]$/ ? "+" : "" ) ;
	tokenSum += sessionTokens[sessionCount] = $12 + 0 ;
}
END {
	restSum = tokenSum ;
	for (placeAt = 1 ; placeAt <= namedCount && placeAt <= sessionCount ; placeAt++) {
		bestAt = 0 ;
		for (sessionAt = 1 ; sessionAt <= sessionCount ; sessionAt++) {
			if (!( sessionAt in takenSessions ) && ( !bestAt || sessionTokens[sessionAt] > sessionTokens[bestAt] )) { bestAt = sessionAt ; }
		}
		takenSessions[bestAt] ; restSum -= sessionTokens[bestAt] ;
		gsub(/[|]/, "/", sessionLabel[bestAt]) ;
		print "top-" placeAt, sessionLabel[bestAt], sprintf("%.0f", sessionTokens[bestAt]), shareOf(sessionTokens[bestAt]) ;
	}
	if (sessionCount > namedCount) {
		print "rest", "Other Sessions Tokens", sprintf("%.0f", restSum), shareOf(restSum) ;
		print "rest-sessions", "Other Sessions Counted", sessionCount - namedCount, "" ;
	}
}
