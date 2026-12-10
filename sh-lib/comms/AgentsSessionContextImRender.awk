#!/usr/bin/env awk
# Groups IM item blocks by source, ranks by newest message, caps and renders them.
## Deliberately the same key function as the per-thread trim above -- two orderings that must agree are not two implementations.
function tsKey(movingItem,   dotAt, secText, fracText) {
	gsub(/^[ \t]+|[ \t\r]+$/, "", movingItem)
	dotAt = index(movingItem, ".")
	if (dotAt == 0) { secText = movingItem ; fracText = "" ; }
	else { secText = substr(movingItem, 1, dotAt - 1) ; fracText = substr(movingItem, dotAt + 1) ; }
	if (secText !~ /^[0-9]+$/ || length(secText) > 16) return ""
	fracText = substr(fracText "000000", 1, 6)
	if (fracText !~ /^[0-9]+$/) return ""
	while (length(secText) < 16) secText = "0" secText
	return secText fracText
}
function trimText(movingItem) {
	gsub(/^[ \t]+|[ \t\r]+$/, "", movingItem)
	return movingItem
}
## Resume points arrive via ENVIRON, never -v -- one-true-awk rejects a newline inside a -v value outright (measured), so a multi-line map can't pass that way.
function loadResume(   resumeText, resumeCount, itemAt, resumeFields) {
	resumeText = ENVIRON["IM_SOURCE_RESUME"]
	resumeCount = split(resumeText, resumeLines, "\n")
	for (itemAt = 1; itemAt <= resumeCount; itemAt++) {
		if (resumeLines[itemAt] == "") continue
		split(resumeLines[itemAt], resumeFields, "\t")
		resumeChannel[resumeFields[1]] = resumeFields[2]
		resumeIdentity[resumeFields[1]] = resumeFields[3]
		resumeTs[resumeFields[1]] = resumeFields[4]
		resumeOrigin[resumeFields[1]] = resumeFields[5]
	}
}
function flushBlock(   itemAt, blockText, groupName) {
	if (blockLineCount == 0) return
	blockText = ""
	for (itemAt = 1; itemAt <= blockLineCount; itemAt++) blockText = blockText blockLines[itemAt] "\n"
	blockBody[++blockCount] = blockText
	blockKey[blockCount] = curKey
	groupName = (curSource == "" ? "(source unstated)" : curSource)
	blockSource[blockCount] = groupName
	if (!(groupName in groupSeen)) { groupSeen[groupName] = 1 ; groupNames[++groupCount] = groupName ; groupNewest[groupName] = "" ; groupSize[groupName] = 0 ; }
	groupSize[groupName]++
	## An undatable conversation ranks HIGHEST so the cap never deletes it -- "~" (0x7E) sorts above any digit under LC_ALL=C.
	if (curKey == "") { groupNewest[groupName] = "~" ; }
	else if (groupNewest[groupName] != "~" && curKey > groupNewest[groupName]) { groupNewest[groupName] = curKey ; }
	blockLineCount = 0 ; curKey = "" ; curSource = "" ;
}
/^## / { flushBlock() ; }
{ if ($0 != "") blockLines[++blockLineCount] = $0 ; }
/^ts:/     { if (curKey == "")    curKey    = tsKey(substr($0, index($0, ":") + 1)) ; }
/^source:/ { if (curSource == "") curSource = trimText(substr($0, index($0, ":") + 1)) ; }
END {
	flushBlock()
	loadResume()
	## THE BYTE BOUND OF A PASS (-v imByteBound=<n>, none where 0): a section past it shows the OLDEST messages, by their own time and across every conversation, that fit
	## whole -- never a cut message, and never a gap behind the last one shown -- so the pointer a pass moves to the newest message it handled never passes one it did not show.
	## The newest remain for the next pass, and the last line says how many.
	imRemain = 0 ;
	if ( imByteBound + 0 > 0 ) {
		for ( itemAt = 1 ; itemAt <= blockCount ; itemAt++ ) { blockBytes += length( blockBody[itemAt] ) ; }
		if ( blockBytes > imByteBound + 0 ) {
			for ( itemAt = 1 ; itemAt <= blockCount ; itemAt++ ) { sortOrder[itemAt] = itemAt ; }
			for ( imSlot = 2 ; imSlot <= blockCount ; imSlot++ ) {
				imMoving = sortOrder[imSlot] ; imBack = imSlot - 1 ;
				while ( imBack >= 1 && ( blockKey[sortOrder[imBack]] == "" ? "~" : blockKey[sortOrder[imBack]] ) > ( blockKey[imMoving] == "" ? "~" : blockKey[imMoving] ) ) { sortOrder[imBack + 1] = sortOrder[imBack] ; imBack-- ; }
				sortOrder[imBack + 1] = imMoving ;
			}
			usedBytes = 0 ; isStopped = 0 ;
			for ( imSlot = 1 ; imSlot <= blockCount ; imSlot++ ) {
				itemAt = sortOrder[imSlot] ;
				if ( imSlot > 1 && ( isStopped || usedBytes + length( blockBody[itemAt] ) > imByteBound + 0 ) ) { isStopped = 1 ; blockSource[itemAt] = "\001" ; imRemain++ ; continue ; }
				usedBytes += length( blockBody[itemAt] ) ;
			}
			split( "", groupSeen ) ; split( "", groupNewest ) ; split( "", groupSize ) ; split( "", groupNames ) ; groupCount = 0 ;
			for ( itemAt = 1 ; itemAt <= blockCount ; itemAt++ ) {
				groupName = blockSource[itemAt] ;
				if ( groupName == "\001" ) { continue ; }
				if ( ! ( groupName in groupSeen ) ) { groupSeen[groupName] = 1 ; groupNames[++groupCount] = groupName ; groupNewest[groupName] = "" ; groupSize[groupName] = 0 ; }
				groupSize[groupName]++ ;
				if ( blockKey[itemAt] == "" ) { groupNewest[groupName] = "~" ; }
				else if ( groupNewest[groupName] != "~" && blockKey[itemAt] > groupNewest[groupName] ) { groupNewest[groupName] = blockKey[itemAt] ; }
			}
		}
	}
	## ONE comparator drives both stages -- ranked by NEWEST message, SELECTION keeps the top cap, PRESENTATION renders that window ascending.
	for (itemAt = 1; itemAt <= groupCount; itemAt++) groupOrder[itemAt] = itemAt
	for (outerAt = 2; outerAt <= groupCount; outerAt++) {
		movingItem = groupOrder[outerAt] ; innerAt = outerAt - 1
		while (innerAt >= 1 && groupNewest[groupNames[groupOrder[innerAt]]] > groupNewest[groupNames[movingItem]]) { groupOrder[innerAt + 1] = groupOrder[innerAt] ; innerAt-- ; }
		groupOrder[innerAt + 1] = movingItem
	}
	## gord ascends by recency, so the cap keeps the TAIL, never the head.
	keepFrom = groupCount - shownCap + 1
	if (keepFrom < 1) keepFrom = 1
	printf("conversations: %d shown of %d\n", groupCount - keepFrom + 1, groupCount)
	## Truncation is never silent -- a dropped conversation WAS read, still counts toward sources-scanned, and is named.
	if (keepFrom > 1) {
		droppedText = ""
		for (outerAt = 1; outerAt < keepFrom; outerAt++) {
			groupName = groupNames[groupOrder[outerAt]]
			droppedText = droppedText (droppedText == "" ? "" : ", ") groupName " (" groupSize[groupName] " messages)"
		}
		printf("**NOTE:** truncated -- %d conversations found, capped at %d; %d dropped as least-recently-active. Their sources WERE read and are counted in sources-scanned above -- this is a display cap, not an unread source. Dropped: %s\n", groupCount, shownCap, keepFrom - 1, droppedText)
	}
	printf("\n")
	for (outerAt = keepFrom; outerAt <= groupCount; outerAt++) {
		groupName = groupNames[groupOrder[outerAt]]
		## "### " not "## ", since every block scanner in this pipeline keys on a literal "## ".
		if (groupName in resumeChannel) {
			printf("### %s -- conversation %s, read as %s, resumed from %s (%s)\n\n", \
				groupName, resumeChannel[groupName], resumeIdentity[groupName], resumeTs[groupName], resumeOrigin[groupName])
		}
		## A thread: group has no heading and needs none -- it is discovered inside a source that already has one, and a "not recorded" line per thread would bury the sources that do carry one.
		orderCount = 0
		for (itemAt = blockCount; itemAt >= 1; itemAt--) if (blockSource[itemAt] == groupName) blockOrder[++orderCount] = itemAt
		for (orderAt = 2; orderAt <= orderCount; orderAt++) {
			movingItem = blockOrder[orderAt] ; innerAt = orderAt - 1
			while (innerAt >= 1 && blockKey[blockOrder[innerAt]] > blockKey[movingItem]) { blockOrder[innerAt + 1] = blockOrder[innerAt] ; innerAt-- ; }
			blockOrder[innerAt + 1] = movingItem
		}
		for (orderAt = 1; orderAt <= orderCount; orderAt++) printf("%s\n", blockBody[blockOrder[orderAt]])
	}
	if ( imRemain > 0 ) { printf( "**NOTE:** bounded -- %d of %d messages remain, not shown: this pass shows the oldest that fit in %d bytes, cut at a whole message; the next pass continues from the pointer, which moves only past what was shown\n", imRemain, blockCount, imByteBound ) ; }
}
