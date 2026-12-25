## AgentsRigCacheApply.awk -- the client side of a board sync: the frames a rig sent, applied to the cache. Needs LC_ALL=C, -v cacheRoot=<the board folder of the cache>, -v boardStates=<the board states, spaces between>, -v manifestOut=<the new manifest file>.
## Two files: the manifest (the line `# manifest`, then `key stamp` for each item the cache holds), then the frames, a line each.
## An `item` frame is written under the cache only where its key is `state/name.md` (a state of the board, a name of letters, digits, dot, hyphen and underscore, no `..`) and its stamp is `crc-size`. Any other is counted and written nowhere.
## It gives `GONE <TAB> key` for each `gone` frame of a key held, and last `SUMMARY <TAB> changed <TAB> gone <TAB> refused`.
function keyValid( checkKey,   checkState ) {
	if ( checkKey !~ /^[a-z]+\/[A-Za-z0-9][A-Za-z0-9._-]*\.md$/ || index( checkKey, ".." ) > 0 ) { return 0 ; }
	checkState = substr( checkKey, 1, index( checkKey, "/" ) - 1 )
	return ( checkState in knownState )
}
function applyWrite( encodedText, targetPath,   writeParts, writeCount, writeAt, writePart, writeMark, writeHex ) {
	writeCount = split( encodedText, writeParts, "\\" )
	printf "%s", writeParts[1] > targetPath
	for ( writeAt = 2 ; writeAt <= writeCount ; writeAt++ ) {
		writePart = writeParts[writeAt]
		if ( writePart == "" ) {
			printf "%s", "\\" > targetPath
			writeAt++
			if ( writeAt <= writeCount ) { printf "%s", writeParts[writeAt] > targetPath ; }
			continue
		}
		writeMark = substr( writePart, 1, 1 ) ; writePart = substr( writePart, 2 )
		if ( writeMark == "n" ) { printf "%s", "\n" > targetPath ; }
		else if ( writeMark == "t" ) { printf "%s", "\t" > targetPath ; }
		else if ( writeMark == "r" ) { printf "%s", "\r" > targetPath ; }
		else if ( writeMark == "u" ) {
			writeHex = tolower( substr( writePart, 1, 4 ) ) ; writePart = substr( writePart, 5 )
			printf "%s", ( writeHex ~ /^00[0-9a-f][0-9a-f]$/ ? sprintf( "%c", ( index( "0123456789abcdef", substr( writeHex, 3, 1 ) ) - 1 ) * 16 + index( "0123456789abcdef", substr( writeHex, 4, 1 ) ) - 1 ) : "?" ) > targetPath
		}
		else { printf "%s", writeMark > targetPath ; }
		printf "%s", writePart > targetPath
	}
	close( targetPath )
}
BEGIN {
	itemKeyMark = "\"itemKey\":\"" ; stampMark = "\",\"itemStamp\":\"" ; contentMark = "\",\"itemContent\":\""
	stateCount = split( boardStates, stateList, " " )
	for ( stateAt = 1 ; stateAt <= stateCount ; stateAt++ ) { knownState[stateList[stateAt]] = 1 ; }
}
FNR == NR { if ( $1 != "#" ) { heldStamp[$1] = $2 ; } ; next ; }
index( $0, "{\"frameOp\":\"item\"," ) == 1 {
	keyStart = index( $0, itemKeyMark ) + length( itemKeyMark ) ; keyEnd = index( $0, stampMark )
	stampEnd = index( $0, contentMark )
	if ( keyEnd < keyStart || stampEnd < keyEnd ) { refuseCount++ ; next ; }
	itemKey = substr( $0, keyStart, keyEnd - keyStart ) ; itemStamp = substr( $0, keyEnd + length( stampMark ), stampEnd - keyEnd - length( stampMark ) )
	if ( !keyValid( itemKey ) || itemStamp !~ /^[0-9]+-[0-9]+$/ ) { refuseCount++ ; next ; }
	contentStart = stampEnd + length( contentMark )
	applyWrite( substr( $0, contentStart, length( $0 ) - contentStart - 1 ), cacheRoot "/" itemKey )
	heldStamp[itemKey] = itemStamp ; changeCount++
	next
}
index( $0, "{\"frameOp\":\"gone\"," ) == 1 {
	keyStart = index( $0, itemKeyMark ) + length( itemKeyMark )
	goneKey = substr( $0, keyStart, length( $0 ) - keyStart - 1 )
	if ( !keyValid( goneKey ) ) { refuseCount++ ; next ; }
	if ( goneKey in heldStamp ) { print "GONE\t" goneKey ; delete heldStamp[goneKey] ; goneCount++ ; }
	next
}
END {
	print "# manifest" > manifestOut
	for ( heldKey in heldStamp ) { print heldKey " " heldStamp[heldKey] > manifestOut ; }
	close( manifestOut )
	printf "SUMMARY\t%d\t%d\t%d\n", changeCount, goneCount, refuseCount
}
