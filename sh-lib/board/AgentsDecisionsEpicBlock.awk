#!/usr/bin/env awk

# Takes a vault epic, with -v epicName, capBytes and ownMarker. Prints its block: the title, then its Decisions, newest
# first and cut at the cap. Loaded after AgentsDecisionsOwn.awk.

function entryNewer( leftIdx, rightIdx ) {
	return ( entryStamp[leftIdx] > entryStamp[rightIdx] ) || ( entryStamp[leftIdx] == entryStamp[rightIdx] && leftIdx > rightIdx ) ;
}
{ docLine[NR] = $0 ; }
END {
	if ( NR == 0 ) { printf "\n### %s\n\n(the vault holds no epic of this name that could be read)\n", epicName ; exit ; }
	titleText = "" ; inFront = 0 ;
	for ( lineIdx = 1 ; lineIdx <= NR ; lineIdx++ ) {
		if ( lineIdx == 1 && docLine[lineIdx] == "---" ) { inFront = 1 ; continue ; }
		if ( inFront ) { if ( docLine[lineIdx] == "---" ) { inFront = 0 ; } continue ; }
		if ( docLine[lineIdx] ~ /^# / ) { titleText = substr( docLine[lineIdx], 3 ) ; break ; }
	}
	printf "\n### %s (%s)\n\n", ( titleText != "" ? titleText : "no title" ), epicName ;
	sectionStart = decisionsOwn( NR, ownMarker ) ;
	if ( ! sectionStart ) { print "(no `## Decisions` section)" ; exit ; }
	firstLine = sectionStart + 1 ; lastLine = sectionStart ;
	for ( lineIdx = sectionStart + 1 ; lineIdx <= NR ; lineIdx++ ) {
		if ( docLine[lineIdx] ~ /^##? / || docLine[lineIdx] == "---" ) { break ; }
		if ( docLine[lineIdx] !~ /^[ \t]*$/ ) { lastLine = lineIdx ; }
	}
	while ( firstLine <= lastLine && ( docLine[firstLine] ~ /^[ \t]*$/ || index( docLine[firstLine], "<!-- decisions-of: " ) == 1 ) ) { firstLine++ ; }
	if ( firstLine > lastLine ) { print "(no decision yet)" ; exit ; }
	totalBytes = 0 ;
	for ( lineIdx = firstLine ; lineIdx <= lastLine ; lineIdx++ ) { totalBytes += length( docLine[lineIdx] ) + 1 ; }
	if ( totalBytes <= capBytes + 0 ) { for ( lineIdx = firstLine ; lineIdx <= lastLine ; lineIdx++ ) { print docLine[lineIdx] ; } exit ; }
	## Past the cap: a `- ` line opens a decision, with the lines under it; the newest first, by the date it opens with, else the later place.
	entryCount = 0 ;
	for ( lineIdx = firstLine ; lineIdx <= lastLine ; lineIdx++ ) {
		if ( entryCount == 0 || docLine[lineIdx] ~ /^- / ) {
			entryCount++ ; entryFirst[entryCount] = lineIdx ; entryStamp[entryCount] = "" ;
			if ( match( docLine[lineIdx], /^- [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]( [0-9][0-9]:[0-9][0-9])?/ ) ) { entryStamp[entryCount] = substr( docLine[lineIdx], RSTART + 2, RLENGTH - 2 ) ; }
		}
		if ( docLine[lineIdx] !~ /^[ \t]*$/ ) { entryLast[entryCount] = lineIdx ; }
	}
	for ( entryIdx = 1 ; entryIdx <= entryCount ; entryIdx++ ) {
		entryOrder[entryIdx] = entryIdx ;
		for ( sortIdx = entryIdx ; sortIdx > 1 && entryNewer( entryOrder[sortIdx], entryOrder[sortIdx - 1] ) ; sortIdx-- ) {
			swapIdx = entryOrder[sortIdx] ; entryOrder[sortIdx] = entryOrder[sortIdx - 1] ; entryOrder[sortIdx - 1] = swapIdx ;
		}
	}
	printf "Newest first: the section is %d bytes, past the cap of %d.\n\n", totalBytes, capBytes ;
	usedBytes = 0 ; shownCount = 0 ;
	for ( sortIdx = 1 ; sortIdx <= entryCount ; sortIdx++ ) {
		entryIdx = entryOrder[sortIdx] ; entryBytes = 0 ;
		for ( lineIdx = entryFirst[entryIdx] ; lineIdx <= entryLast[entryIdx] ; lineIdx++ ) { entryBytes += length( docLine[lineIdx] ) + 1 ; }
		if ( shownCount > 0 && usedBytes + entryBytes > capBytes + 0 ) { break ; }
		for ( lineIdx = entryFirst[entryIdx] ; lineIdx <= entryLast[entryIdx] ; lineIdx++ ) { print docLine[lineIdx] ; }
		usedBytes += entryBytes ; shownCount++ ;
	}
	printf "\n(%d of %d decisions cut, the oldest: the whole section is the `## Decisions` of the vault item, read by `DistroAgentsItems.fn.sh --get-vault-item %s`)\n", entryCount - shownCount, entryCount, epicName ;
}
