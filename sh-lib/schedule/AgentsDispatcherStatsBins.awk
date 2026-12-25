## Takes with awk -F TAB the rows of the runs index (without its header line), with -v groupBy (`weekday`, `hour` or `session`), -v wantSince, -v wantUntil, -v wantMember, -v wantRoutine, -v wantPreset and -v wantCredential
## (a filter empty is no filter); gives `tokens TAB <bin> TAB <runs> TAB <in> TAB <cache-read> TAB <cache-write> TAB <out>` a bin: every weekday (Mon to Sun) or every hour (00 to 23) even where no run fell in it, a session only where it ran.
function weekdayOf( dayText,   dayYear, dayMonth, dayDate, dayCentury, dayShort, dayHeld ) {
	dayYear = substr( dayText, 1, 4 ) + 0 ; dayMonth = substr( dayText, 6, 2 ) + 0 ; dayDate = substr( dayText, 9, 2 ) + 0
	if ( dayMonth < 3 ) { dayMonth += 12 ; dayYear -= 1 ; }
	dayShort = dayYear % 100 ; dayCentury = int( dayYear / 100 )
	dayHeld = ( dayDate + int( 13 * ( dayMonth + 1 ) / 5 ) + dayShort + int( dayShort / 4 ) + int( dayCentury / 4 ) + 5 * dayCentury ) % 7
	split( "Sat Sun Mon Tue Wed Thu Fri", dayNames, " " )
	return dayNames[dayHeld + 1]
}
{
	runDay = $8 ; runStarted = $6
	if ( !( ( wantSince == "" || runDay >= wantSince ) && ( wantUntil == "" || runDay <= wantUntil ) && ( wantMember == "" || $3 == wantMember ) && ( wantRoutine == "" || $4 == wantRoutine ) && ( wantPreset == "" || $12 == wantPreset ) && ( wantCredential == "" || $13 == wantCredential ) ) ) { next ; }
	binKey = groupBy == "weekday" ? weekdayOf( runDay ) : ( groupBy == "session" ? $2 : substr( runStarted, 12, 2 ) )
	binRuns[binKey] += 1 ; binIn[binKey] += $14 + 0 ; binCacheRead[binKey] += $15 + 0 ; binCacheWrite[binKey] += $16 + 0 ; binOut[binKey] += $17 + 0
}
END {
	if ( groupBy == "weekday" ) {
		split( "Mon Tue Wed Thu Fri Sat Sun", dayOrder, " " )
		for ( binNo = 1 ; binNo <= 7 ; binNo++ ) { binKey = dayOrder[binNo] ; printf "tokens\t%s\t%d\t%d\t%d\t%d\t%d\n", binKey, binRuns[binKey], binIn[binKey], binCacheRead[binKey], binCacheWrite[binKey], binOut[binKey] ; }
	} else if ( groupBy == "session" ) {
		for ( binKey in binRuns ) { printf "tokens\t%s\t%d\t%d\t%d\t%d\t%d\n", binKey, binRuns[binKey], binIn[binKey], binCacheRead[binKey], binCacheWrite[binKey], binOut[binKey] ; }
	} else {
		for ( binNo = 0 ; binNo <= 23 ; binNo++ ) { binKey = sprintf( "%02d", binNo ) ; printf "tokens\t%s\t%d\t%d\t%d\t%d\t%d\n", binKey, binRuns[binKey], binIn[binKey], binCacheRead[binKey], binCacheWrite[binKey], binOut[binKey] ; }
	}
}
