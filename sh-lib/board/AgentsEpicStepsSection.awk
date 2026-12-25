## Takes one epic text, -v epicName and -v capBytes, and ENVIRON["STEP_ROWS"] (the STEP and STEPDONE rows of AgentsEpicCheck.awk, a line each); gives the epic's heading,
## one line for each feature in file order within the byte cap, `done: <n>`, and a line saying how many features were left out where the cap cut the list.
{ lineList[NR] = $0 ; }
END {
	titleText = "" ; inFront = 0 ;
	for ( lineIdx = 1 ; lineIdx <= NR ; lineIdx++ ) {
		if ( lineIdx == 1 && lineList[lineIdx] == "---" ) { inFront = 1 ; continue ; }
		if ( inFront ) { if ( lineList[lineIdx] == "---" ) { inFront = 0 ; } continue ; }
		if ( lineList[lineIdx] ~ /^# / ) { titleText = substr( lineList[lineIdx], 3 ) ; break ; }
	}
	printf "\n### %s (%s)\n\n", ( titleText != "" ? titleText : "no title" ), epicName ;
	rowCount = split( ENVIRON["STEP_ROWS"], rowText, "\n" ) ;
	stepCount = 0 ; doneCount = 0 ;
	for ( rowIdx = 1 ; rowIdx <= rowCount ; rowIdx++ ) {
		split( rowText[rowIdx], rowField, "\t" ) ;
		if ( rowField[1] == "STEP" ) {
			## The status is its first clause: up to the first period and space, a closing period dropped, and past 160 bytes cut at 157 and ended in ` ...`.
			statusText = rowField[5] ;
			if ( match( statusText, /\. / ) ) { statusText = substr( statusText, 1, RSTART - 1 ) ; }
			sub( /\.$/, "", statusText ) ;
			if ( length( statusText ) > 160 ) { statusText = substr( statusText, 1, 157 ) ; sub( /[\300-\377][\200-\277]*$/, "", statusText ) ; statusText = statusText " ..." ; }
			stepCount++ ; stepLine[stepCount] = sprintf( "- %s | %s | %s | owner: %s | open: %s", rowField[3], statusText, rowField[4], rowField[6], rowField[7] ) ;
		}
		else if ( rowField[1] == "STEPDONE" ) { doneCount = rowField[2] + 0 ; }
	}
	usedBytes = 0 ; shownCount = 0 ;
	for ( stepIdx = 1 ; stepIdx <= stepCount ; stepIdx++ ) {
		stepBytes = length( stepLine[stepIdx] ) + 1 ;
		if ( shownCount > 0 && usedBytes + stepBytes > capBytes + 0 ) { break ; }
		print stepLine[stepIdx] ; usedBytes += stepBytes ; shownCount++ ;
	}
	if ( stepCount == 0 && doneCount > 0 ) { print "(no feature stands)" ; }
	if ( stepCount == 0 && doneCount == 0 ) { print "(no feature in the `## S<n> - <title>` form: no run reads it whole, and grooming writes its tasks)" ; }
	printf "done: %d\n", doneCount ;
	if ( shownCount < stepCount ) { printf "cap: %d of %d features shown; the rest is read with AgentDispatcherTools.fn.sh --epic-read %s --feature <id>\n", shownCount, stepCount, epicName ; }
}
