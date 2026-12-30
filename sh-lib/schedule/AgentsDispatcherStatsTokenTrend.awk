## Takes the rows of tokens.index, TAB-separated: day, member, routine, preset, credential, runs, in, cache-read, cache-write, out; and -v wantToday, a date.
## Gives the tokens, the four kinds as one sum, of the thirty days that end with that date, by day and member, TAB-separated, the days before the first one counted left out:
## `chart-moment <day>` a day, `chart-source <member> <sum a day>...` for the nine with the most, the greatest first, and `chart-rest <how many others> <their sum a day>...`.
## With no token in those days it gives nothing.
BEGIN {
	FS = "\t" ; dayCount = 30 ; namedCount = 9
	split( "31 28 31 30 31 30 31 31 30 31 30 31", monthDays, " " )
	dayYear = substr( wantToday, 1, 4 ) + 0 ; dayMonth = substr( wantToday, 6, 2 ) + 0 ; dayDate = substr( wantToday, 9, 2 ) + 0
	for ( dayAt = dayCount ; dayAt >= 1 ; dayAt-- ) {
		dayText[dayAt] = sprintf( "%04d-%02d-%02d", dayYear, dayMonth, dayDate ) ; dayPlace[dayText[dayAt]] = dayAt
		if ( --dayDate == 0 ) {
			if ( --dayMonth == 0 ) { dayMonth = 12 ; dayYear-- ; }
			dayDate = monthDays[dayMonth] + ( dayMonth == 2 && ( dayYear % 4 == 0 && dayYear % 100 != 0 || dayYear % 400 == 0 ) )
		}
	}
}
$1 != "-" && ( firstDay == "" || $1 < firstDay ) { firstDay = $1 ; }
( $1 in dayPlace ) && $7 + $8 + $9 + $10 > 0 { memberSum[$2] += $7 + $8 + $9 + $10 ; daySum[$2, dayPlace[$1]] += $7 + $8 + $9 + $10 ; }
END {
	for ( memberName in memberSum ) { memberCount++ ; }
	if ( !memberCount ) { exit ; }
	for ( startAt = 1 ; dayText[startAt] < firstDay ; startAt++ ) ;
	for ( dayAt = startAt ; dayAt <= dayCount ; dayAt++ ) { print "chart-moment\t" dayText[dayAt] ; }
	for ( rankAt = 1 ; rankAt <= namedCount && rankAt <= memberCount ; rankAt++ ) {
		bestName = "" ; bestSum = 0
		for ( memberName in memberSum ) {
			if ( memberSum[memberName] > bestSum || memberSum[memberName] == bestSum && memberName < bestName ) { bestName = memberName ; bestSum = memberSum[memberName] ; }
		}
		printf "chart-source\t%s", bestName
		for ( dayAt = startAt ; dayAt <= dayCount ; dayAt++ ) { printf "\t%.0f", daySum[bestName, dayAt] ; }
		print ""
		delete memberSum[bestName]
	}
	if ( memberCount <= namedCount ) { exit ; }
	printf "chart-rest\t%d", memberCount - namedCount
	for ( dayAt = startAt ; dayAt <= dayCount ; dayAt++ ) {
		restSum = 0
		for ( memberName in memberSum ) { restSum += daySum[memberName, dayAt] ; }
		printf "\t%.0f", restSum
	}
	print ""
}
