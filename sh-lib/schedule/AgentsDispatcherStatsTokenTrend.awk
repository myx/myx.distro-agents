## Takes the rows of tokens.index, TAB-separated: day, member, routine, preset, credential, runs, in, cache-read, cache-write, out; and -v wantToday, a date.
## Gives a chart over time as rows, TAB-separated: `chart-lasts <day|week|month> <1 where the last bucket is not over, else 0>`, `chart-moment <day>` for the first day of a bucket, `chart-source <name> <a figure a bucket>...` for the nine with the most, the greatest first, and `chart-rest <how many others> <their sum a bucket>...`.
## With nothing asked it is the tokens, the four kinds as one sum, of the thirty days that end with wantToday, by member. Buckets before the first run are left out, and with nothing to count it gives nothing.
## With -v wantFields=1 it takes what is asked from CHART_ASKED, a line `<field> TAB <value>` a value, where a field or a value it does not offer counts as not asked. It gives what may be asked before the moments, `chart-field <name> <kind> <what it begins with>` and its `chart-option <value>` rows, and `chart-empty` where nothing is counted.
## A credential is never offered or given: its name in the index holds the beginning of the key.
BEGIN {
	FS = "\t" ; namedCount = 9
	split( "member routine preset", fieldNames, " " )
	spanCount = split( "P7D P30D P90D P365D", spanNames, " " )
	askMeasure = "tokens" ; askSpan = "P30D" ; askBucket = "day" ; isJoined["member"] = 1
	askedCount = wantFields ? split( ENVIRON["CHART_ASKED"], askedLines, "\n" ) : 0
	for ( askedAt = 1 ; askedAt <= askedCount ; askedAt++ ) {
		split( askedLines[askedAt], askedPair, "\t" )
		if ( askedPair[1] == "measure" && askedPair[2] ~ /^(tokens|runs)$/ ) { askMeasure = askedPair[2] ; }
		else if ( askedPair[1] == "eachLasts" && askedPair[2] ~ /^(day|week|month)$/ ) { askBucket = askedPair[2] ; }
		else if ( askedPair[1] == "timeSpan" ) { askSpan = askedPair[2] ; }
		else if ( askedPair[1] == "joined" && askedPair[2] ~ /^(member|routine|preset)?$/ ) { if ( !joinedSeen++ ) { delete isJoined["member"] ; } isJoined[askedPair[2]] = 1 ; }
		else { askedValues[askedPair[1], askedPair[2]] = 1 ; }
	}
	lastDay = dayNumber( wantToday ) ; firstDay = lastDay - 29
	for ( spanAt = 1 ; spanAt <= spanCount ; spanAt++ ) { if ( askSpan == spanNames[spanAt] ) { firstDay = lastDay - substr( askSpan, 2 ) + 1 ; } }
	if ( askSpan ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\/[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ ) {
		fromDay = dayNumber( substr( askSpan, 1, 10 ) ) ; tillDay = dayNumber( substr( askSpan, 12 ) )
		## a date that the calendar does not have reads back as another one
		hasDates = dayText( fromDay ) "/" dayText( tillDay ) == askSpan && fromDay <= tillDay && fromDay <= lastDay && tillDay - fromDay < 3700
	}
	if ( hasDates ) { firstDay = fromDay ; if ( tillDay < lastDay ) { lastDay = tillDay ; } }
	## a chart holds four hundred buckets
	if ( askBucket == "day" && lastDay - firstDay >= 400 ) { askBucket = "week" ; }
	if ( askBucket == "week" && lastDay - firstDay >= 2793 ) { askBucket = "month" ; }
	## a time that moves begins with a whole bucket, and one between two dates counts those days alone
	if ( !hasDates ) { firstDay = bucketStart( firstDay ) ; }
	for ( dayAt = firstDay ; dayAt <= lastDay ; dayAt++ ) {
		if ( !bucketCount || bucketStart( dayAt ) == dayAt ) { bucketDay[++bucketCount] = dayText( bucketStart( dayAt ) ) ; }
		dayBucket[dayText( dayAt )] = bucketCount
	}
}
## the days since the first of March of the year 0, where a year ends with its leap day
function dayNumber( dayWord,   yearPart, monthPart ){
	yearPart = substr( dayWord, 1, 4 ) + 0 ; monthPart = substr( dayWord, 6, 2 ) - 3
	if ( monthPart < 0 ) { monthPart += 12 ; yearPart-- ; }
	return 365 * yearPart + int( yearPart / 4 ) - int( yearPart / 100 ) + int( yearPart / 400 ) + int( ( 153 * monthPart + 2 ) / 5 ) + substr( dayWord, 9, 2 ) - 1
}
function dayText( dayCount,   eraCount, yearPart, monthPart ){
	eraCount = int( dayCount / 146097 ) ; dayCount -= eraCount * 146097
	yearPart = int( ( dayCount - int( dayCount / 1460 ) + int( dayCount / 36524 ) - int( dayCount / 146096 ) ) / 365 )
	dayCount -= 365 * yearPart + int( yearPart / 4 ) - int( yearPart / 100 )
	monthPart = int( ( 5 * dayCount + 2 ) / 153 )
	return sprintf( "%04d-%02d-%02d", eraCount * 400 + yearPart + ( monthPart > 9 ), monthPart > 9 ? monthPart - 9 : monthPart + 3, dayCount - int( ( 153 * monthPart + 2 ) / 5 ) + 1 )
}
## a week begins on Monday
function bucketStart( dayCount ){
	return askBucket == "week" ? dayCount - ( dayCount + 2 ) % 7 : askBucket == "month" ? dayCount - substr( dayText( dayCount ), 9 ) + 1 : dayCount
}
{
	for ( fieldAt = 1 ; fieldAt <= 3 ; fieldAt++ ) { knownValues[fieldAt, $( fieldAt + 1 )] = 1 ; }
	if ( $1 != "-" && ( firstCounted == "" || $1 < firstCounted ) ) { firstCounted = $1 ; }
	rowFigure = askMeasure == "runs" ? $6 : $7 + $8 + $9 + $10
	if ( ( $1 in dayBucket ) && rowFigure > 0 ) { rowText[++rowCount] = $2 FS $3 FS $4 ; rowBucket[rowCount] = dayBucket[$1] ; rowFigures[rowCount] = rowFigure ; }
}
END {
	for ( knownKey in knownValues ) {
		split( knownKey, knownPair, SUBSEP )
		## in the order of their names, so each is put at its place among those before it
		for ( optionAt = ++optionCount[knownPair[1]] ; optionAt > 1 && optionText[knownPair[1], optionAt - 1] > knownPair[2] ; optionAt-- ) { optionText[knownPair[1], optionAt] = optionText[knownPair[1], optionAt - 1] ; }
		optionText[knownPair[1], optionAt] = knownPair[2]
		if ( ( fieldNames[knownPair[1]], knownPair[2] ) in askedValues ) { hasFilter[knownPair[1]] = 1 ; }
	}
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) {
		split( rowText[rowAt], rowValues, FS ) ; sourceName = "" ; isWanted = 1
		for ( fieldAt = 1 ; fieldAt <= 3 ; fieldAt++ ) {
			if ( ( fieldAt in hasFilter ) && !( ( fieldNames[fieldAt], rowValues[fieldAt] ) in askedValues ) ) { isWanted = 0 ; }
			if ( fieldNames[fieldAt] in isJoined ) { sourceName = sourceName ( sourceName == "" ? "" : " / " ) rowValues[fieldAt] ; }
		}
		if ( !isWanted ) { continue ; }
		if ( sourceName == "" ) { sourceName = "all" ; }
		if ( !( sourceName in sourceSum ) ) { sourceCount++ ; }
		sourceSum[sourceName] += rowFigures[rowAt] ; bucketSum[sourceName, rowBucket[rowAt]] += rowFigures[rowAt] ; restSum[rowBucket[rowAt]] += rowFigures[rowAt]
	}
	if ( !sourceCount && !wantFields ) { exit ; }
	print "chart-lasts\t" askBucket "\t" ( bucketStart( dayNumber( wantToday ) ) == bucketStart( lastDay ) )
	if ( wantFields ) {
		print "chart-field\tmeasure\tchoice\ttokens\nchart-option\ttokens\nchart-option\truns"
		print "chart-field\ttimeSpan\ttimeSpan\tP30D"
		for ( spanAt = 1 ; spanAt <= spanCount ; spanAt++ ) { print "chart-option\t" spanNames[spanAt] ; }
		print "chart-field\teachLasts\tchoice\tday\nchart-option\tday\nchart-option\tweek\nchart-option\tmonth"
		for ( fieldAt = 1 ; fieldAt <= 3 ; fieldAt++ ) {
			print "chart-field\t" fieldNames[fieldAt] "\tseveral\t" ( fieldAt == 1 ? "joined" : "-" )
			for ( optionAt = 1 ; optionAt <= optionCount[fieldAt] ; optionAt++ ) { print "chart-option\t" optionText[fieldAt, optionAt] ; }
		}
	}
	if ( !sourceCount ) { print "chart-empty" ; exit ; }
	startAt = ( firstCounted in dayBucket ) ? dayBucket[firstCounted] : 1
	for ( bucketAt = startAt ; bucketAt <= bucketCount ; bucketAt++ ) { print "chart-moment\t" bucketDay[bucketAt] ; }
	for ( rankAt = 1 ; rankAt <= namedCount && rankAt <= sourceCount ; rankAt++ ) {
		bestName = "" ; bestSum = 0
		for ( sourceName in sourceSum ) {
			if ( sourceSum[sourceName] > bestSum || sourceSum[sourceName] == bestSum && sourceName < bestName ) { bestName = sourceName ; bestSum = sourceSum[sourceName] ; }
		}
		printf "chart-source\t%s", bestName
		for ( bucketAt = startAt ; bucketAt <= bucketCount ; bucketAt++ ) { printf "\t%.0f", bucketSum[bestName, bucketAt] ; restSum[bucketAt] -= bucketSum[bestName, bucketAt] ; }
		print ""
		delete sourceSum[bestName]
	}
	if ( sourceCount <= namedCount ) { exit ; }
	printf "chart-rest\t%d", sourceCount - namedCount
	for ( bucketAt = startAt ; bucketAt <= bucketCount ; bucketAt++ ) { printf "\t%.0f", restSum[bucketAt] ; }
	print ""
}
