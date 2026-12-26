#!/usr/bin/env awk

## AgentsGrantsSessionIndex.awk -- one session's permission index (AgentsTools.Grants.decl.include):
## the member's own rows of the grants index joined with the session's own grants, run with
## AgentsGrantsPattern.awk loaded first. The first file is the grants index; every further
## one is the `grants` file of one session store, read as AgentsToolsPermissionGrantScan
## reads it: a grant of this member's own (its record's owner), signed by someone else.
##   -v memberName=<name>
##   ENVIRON agentsGrantsSessionHeader: this index's header line
##   ENVIRON agentsGrantsSandboxIn, agentsGrantsSandboxOut: the session's sandbox folders
##   ENVIRON agentsGrantsOrigin: this origin's skillset, resolved
##   ENVIRON agentsGrantsStores: the store dirs the session reads, one per line
##       These five are text: -v decodes a backslash in a value, and takes no newline in every
##       awk. -v headerLine, sandboxIn, sandboxOut, originDir and storeDirs=<store dir> are each read
##       where the environment names none: a harness started before they went there holds the
##       caller that passes them so.
##   ENVIRON agentsGrantsEnded: the store dirs whose session has ended, one per line
##   ENVIRON agentsGrantsRunSeats: the session record and the output/ folder of every run this
##       run reviews (AgentsToolsGrantsRunSeats), one absolute path a line: the run seats of
##       S6.41, printed as floor allow rows of the read tools, never as a store to join
##   ENVIRON agentsGrantsItemRuns: the stores of the member's other runs on the same board item
##       (AgentsToolsGrantsItemRuns), one `<store dir><TAB><item><TAB><coworking session store,
##       or -><TAB><only, own, task, or empty>` line each: a session grant there holds while that
##       item is open and that session runs, whatever became of the run it was given to, and a
##       task grant there while the item it names is open. A store marked `only` is read for
##       those two alone; one marked `own`, a lone run's own, for those two and its once grants,
##       so no session row of it; one marked `task` for its task grants alone, the rest having ended.
## Prints, TAB-separated, and nothing at all when the grants index is not one:
##   <header>
##   store   <dir>                                   each store, for the freshness test
##   ceiling <pattern> <read-only|read-write> <place> <path>   deepest first
##   approve " <tools> " <pattern> <standing> <origin>   ahead of every allow row: a call one
##           covers is held for approval, unless a session, runs, task or once row admits it
##   allow   " <tools> " <pattern> <floor|standing> <origin>   the origin as the grants index
##           notes it, `floor` or <workspace>:<kind>; none for the session's own floor rows
##   session <tool> <pattern> <ref> <store>
##   runs    <tool> <pattern> <ref> <item> <coworking session store, or ->
##   task    <tool> <pattern> <item>
##   once    <tool> <pattern> <stamp epoch> <ref>
##   end
## A target a refusal names matches exactly; a passed or set one as AgentsToolsPermissionCovers
## reads it. A revoked grant (<store>/revoked/<ref>) is left out, and so is a session grant of a
## store whose session has ended. A once row's expiry, a once row's use, a task's item and a
## session row's end are checked at the call. A runs row is a session grant of one of the
## member's other runs on the same item: its item and that session's end are checked there too.
## An approve row is the member's own approve row of the grants index, a write by approval: the
## tools it holds for approval are Edit and Write. It stands ahead of the allow rows, since no
## floor or standing row admits a call it covers.
##
## -v runMode=list (--intern-op-permission-list): the member's effective grants instead, one row
## each, TAB-separated: kind, read|write|<tool>, target, place (name:relative, or -), origin,
## expiry -- with -v nowEpoch=<epoch> -v onceTtl=<once TTL> and ENVIRON agentsGrantsUsed (used-up once
## markers, <store>/consumed/<ref>, one per line), agentsGrantsBoard and agentsGrantsOpenStates.
## In this mode a session grant of a store agentsGrantsItemRuns names is listed as held while
## that item is open and that session runs: its caller names the store only while that is so,
## or marks it `task`.

BEGIN {
	FS = "\t" ; OFS = "\t" ; indexOk = 0 ; rowCount = 0
	readTools = " Read Grep Glob " ; writeTools = " Read Edit Write Execute Grep Glob " ; approveTools = " Edit Write "
	fileTools = writeTools
	partCount = split( ENVIRON["agentsGrantsEnded"], endedList, "\n" )
	for ( loopAt = 1 ; loopAt <= partCount ; loopAt++ ) if ( endedList[loopAt] != "" ) endedStore[endedList[loopAt]] = 1
	partCount = split( ENVIRON["agentsGrantsItemRuns"], runsList, "\n" )
	for ( loopAt = 1 ; loopAt <= partCount ; loopAt++ ) {
		if ( split( runsList[loopAt], runsPart, "\t" ) < 3 || runsPart[1] == "" || runsPart[2] == "" ) continue
		runsItem[runsPart[1]] = runsPart[2] ; runsSession[runsPart[1]] = runsPart[3]
		runsOnly[runsPart[1]] = ( runsPart[4] != "" ) ; runsOwn[runsPart[1]] = ( runsPart[4] == "own" ) ; runsEnded[runsPart[1]] = ( runsPart[4] == "task" )
	}
	if ( runMode == "list" ) {
		partCount = split( ENVIRON["agentsGrantsUsed"], usedList, "\n" )
		for ( loopAt = 1 ; loopAt <= partCount ; loopAt++ ) if ( usedList[loopAt] != "" ) usedOnce[usedList[loopAt]] = 1
		boardRoot = ENVIRON["agentsGrantsBoard"] ; openStates = ENVIRON["agentsGrantsOpenStates"]
	}
	else {
		if ( headerLine == "" ) headerLine = ENVIRON["agentsGrantsSessionHeader"]
		if ( sandboxIn == "" ) sandboxIn = ENVIRON["agentsGrantsSandboxIn"]
		if ( sandboxOut == "" ) sandboxOut = ENVIRON["agentsGrantsSandboxOut"]
		if ( originDir == "" ) originDir = ENVIRON["agentsGrantsOrigin"]
		if ( storeDirs == "" ) storeDirs = ENVIRON["agentsGrantsStores"]
	}
}

FNR == 1 && NR == 1 { if ( index( $0, "myx.distro grants.index " ) != 1 ) exit 1 ; indexOk = 1 ; next ; }

## The grants index: this member's read and write rows, and the ceiling rows.
NR == FNR {
	if ( $1 == "*" && $2 == "ceiling" ) { ceilingRow[++ceilingCount] = $4 OFS $5 OFS $6 OFS substr( $3, 1, length( $3 ) - 3 ) ; next ; }
	if ( $1 != memberName ) next
	if ( $2 == "read" ) allowRow[++allowCount] = readTools OFS $4 OFS $5 OFS $6
	else if ( $2 == "write" ) allowRow[++allowCount] = writeTools OFS $4 OFS $5 OFS $6
	else if ( $2 == "approve" ) approveRow[++approveCount] = approveTools OFS $4 OFS $5 OFS $6
	if ( runMode == "list" ) listStanding()
	next
}

## One session store's grants: kind:tool:target:by:time:ref.
{
	storeDir = FILENAME ; sub( /\/grants$/, "", storeDir )
	partCount = split( $0, fieldList, ":" )
	if ( partCount < 6 ) next
	grantKind = fieldList[1] ; toolName = fieldList[2] ; targetText = fieldList[3] ; signedBy = fieldList[4] ; stampText = fieldList[5] ; grantRef = fieldList[6]
	for ( loopAt = 7 ; loopAt <= partCount ; loopAt++ ) grantRef = grantRef ":" fieldList[loopAt]
	if ( runMode != "list" && index( fileTools, " " toolName " " ) == 0 ) next
	if ( signedBy == "" || signedBy == memberName ) next
	if ( grantRef == "" || grantRef == "." || grantRef == ".." || index( grantRef, "/" ) ) next
	if ( grantKind != "session" && grantKind != "task" && grantKind != "once" ) next
	if ( recordField( storeDir "/" grantRef ".md", "owner" ) != memberName ) next
	if ( fileExists( storeDir "/revoked/" grantRef ) ) next
	## A store of the member's other runs on the same item, whose session grants hold: listed so in
	## mode list, else a runs row; one the session reads as its own gives its session row below too.
	## Its task grants are read below as any other store's; nothing else of a marked store is.
	if ( storeDir in runsItem ) {
		if ( grantKind == "session" && !runsEnded[storeDir] ) {
			naturalText = grantsFieldDecode( targetText )
			if ( runMode == "list" ) { itemName = runsItem[storeDir] ; atEpoch = "" ; listHeld() ; next ; }
			patternText = ( index( grantRef, "refusal-" ) == 1 ) ? grantsLiteral( naturalText ) : grantsCoversPattern( naturalText )
			heldRow[++heldCount] = "runs" OFS toolName OFS patternText OFS grantRef OFS runsItem[storeDir] OFS runsSession[storeDir]
		}
		if ( runsOnly[storeDir] && grantKind != "task" && !( grantKind == "once" && runsOwn[storeDir] ) ) next
	}
	if ( grantKind == "session" && ( storeDir in endedStore ) ) next
	naturalText = grantsFieldDecode( targetText )
	itemName = ""
	if ( grantKind == "task" ) {
		itemName = recordField( storeDir "/" grantRef ".md", "task" )
		if ( itemName == "" && ( getline itemName < ( storeDir "/" grantRef ".task" ) ) <= 0 ) itemName = ""
		close( storeDir "/" grantRef ".task" )
		sub( /^.*\//, "", itemName ) ; sub( /\.md$/, "", itemName )
		if ( itemName == "" ) next
	}
	atEpoch = ""
	if ( grantKind == "once" ) { atEpoch = stampEpoch( stampText ) ; if ( atEpoch == "" ) next ; }
	if ( runMode == "list" ) { listHeld() ; next ; }
	patternText = ( index( grantRef, "refusal-" ) == 1 ) ? grantsLiteral( naturalText ) : grantsCoversPattern( naturalText )
	if ( grantKind == "session" ) { heldRow[++heldCount] = "session" OFS toolName OFS patternText OFS grantRef OFS storeDir ; next ; }
	if ( grantKind == "task" ) { heldRow[++heldCount] = "task" OFS toolName OFS patternText OFS itemName ; next ; }
	onceRow[++onceCount] = "once" OFS toolName OFS patternText OFS atEpoch OFS grantRef
}

## One front-matter field of a record, or empty -- AgentsToolsPermissionField's reading.
function recordField( recordPath, fieldName,    lineText, frontState, valueText ) {
	frontState = 0 ; valueText = ""
	while ( ( getline lineText < recordPath ) > 0 ) {
		if ( frontState == 0 && lineText == "---" ) { frontState = 1 ; continue ; }
		if ( frontState == 1 && lineText == "---" ) break
		if ( frontState == 1 && index( lineText, "# " ) == 1 ) break
		if ( frontState == 1 && index( lineText, fieldName ": " ) == 1 ) { valueText = substr( lineText, length( fieldName ) + 3 ) ; break ; }
		if ( frontState == 0 ) break
	}
	close( recordPath )
	return valueText
}

## Whether a regular file can be read: a marker, a record, a board item.
function fileExists( filePath,    lineText, gotCode ) {
	gotCode = ( getline lineText < filePath )
	close( filePath )
	return gotCode >= 0
}

## A grants line's UTC stamp, YYYYMMDDTHHMMZ or YYYYMMDDTHHMMSSZ, as epoch seconds, or empty:
## LocalIsoToEpoch.awk's own arithmetic, so an Allow once lapses here as it does there.
function stampEpoch( stampValue,    yearNo, monthNo, dayNo, hourNo, minuteNo, secondNo, eraNo, yearOfEra, dayOfYear, dayOfEra ) {
	if ( stampValue !~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9]([0-9][0-9])?Z$/ ) return ""
	yearNo = substr( stampValue, 1, 4 ) + 0 ; monthNo = substr( stampValue, 5, 2 ) + 0 ; dayNo = substr( stampValue, 7, 2 ) + 0
	hourNo = substr( stampValue, 10, 2 ) + 0 ; minuteNo = substr( stampValue, 12, 2 ) + 0 ; secondNo = ( length( stampValue ) == 16 ) ? substr( stampValue, 14, 2 ) + 0 : 0
	if ( monthNo <= 2 ) yearNo = yearNo - 1
	eraNo = int( yearNo / 400 ) ; yearOfEra = yearNo - eraNo * 400
	dayOfYear = int( ( 153 * ( monthNo + ( monthNo > 2 ? -3 : 9 ) ) + 2 ) / 5 ) + dayNo - 1
	dayOfEra = yearOfEra * 365 + int( yearOfEra / 4 ) - int( yearOfEra / 100 ) + dayOfYear
	return ( eraNo * 146097 + dayOfEra - 719468 ) * 86400 + hourNo * 3600 + minuteNo * 60 + secondNo
}

## ---- mode list -------------------------------------------------------------------------

## The deepest registered place holding a path, as name:relative, or -: the ceiling rows,
## deepest first, are every place.
function placeHint( hintPath,    ceilingAt, rowPart, ceilingPath ) {
	if ( substr( hintPath, 1, 1 ) != "/" ) return "-"
	for ( ceilingAt = 1 ; ceilingAt <= ceilingCount ; ceilingAt++ ) {
		split( ceilingRow[ceilingAt], rowPart, "\t" )
		ceilingPath = rowPart[4]
		if ( hintPath == ceilingPath ) return rowPart[3] ":."
		if ( ceilingPath == "/" ) return rowPart[3] ":" substr( hintPath, 2 )
		if ( index( hintPath, ceilingPath "/" ) == 1 ) return rowPart[3] ":" substr( hintPath, length( ceilingPath ) + 2 )
	}
	return "-"
}

## The place a grant was recorded with (<store>/<ref>.places: natural target, TAB, name:relative).
function recordedHint( placesPath, naturalValue,    lineText, tabAt, foundText ) {
	foundText = ""
	while ( ( getline lineText < placesPath ) > 0 ) {
		tabAt = index( lineText, "\t" )
		if ( tabAt && substr( lineText, 1, tabAt - 1 ) == naturalValue ) { foundText = substr( lineText, tabAt + 1 ) ; break ; }
	}
	close( placesPath )
	return foundText
}

## Whether a board item is in an open state.
function itemOpen( boardName,    stateList, stateCount, stateAt ) {
	if ( boardRoot == "" ) return 0
	stateCount = split( openStates, stateList, " " )
	for ( stateAt = 1 ; stateAt <= stateCount ; stateAt++ ) if ( stateList[stateAt] != "" && fileExists( boardRoot "/" stateList[stateAt] "/" boardName ".md" ) ) return 1
	return 0
}

## A floor, standing read or write, standing write by approval, or standing tool row of the grants index.
function listStanding(    whatText, globText, colonAt ) {
	if ( $2 == "read" || $2 == "write" || $2 == "approve" ) { listRow[++listCount] = $5 OFS $2 OFS $3 OFS placeHint( $3 ) OFS ( $5 == "floor" ? "floor" : $6 ) OFS "none" ; return ; }
	if ( $2 != "tool" ) return
	whatText = $3 ; globText = "*" ; colonAt = index( whatText, ":" )
	if ( colonAt ) { globText = substr( whatText, colonAt + 1 ) ; whatText = substr( whatText, 1, colonAt - 1 ) ; }
	listRow[++listCount] = $5 OFS whatText OFS globText OFS "-" OFS $6 OFS "none"
}

## A live session, task or once grant, in record form, with where it came from and when it ends.
function listHeld(    shownText, hintText, endsText, storeId ) {
	shownText = targetText ; gsub( /%3A/, ":", shownText ) ; gsub( /%2C/, ",", shownText )
	hintText = recordedHint( storeDir "/" grantRef ".places", naturalText )
	if ( hintText == "" ) hintText = placeHint( naturalText )
	storeId = storeDir ; sub( /^.*\//, "", storeId )
	if ( grantKind == "session" && ( storeDir in runsItem ) ) {
		endsText = "while item " itemName " is open"
		if ( runsSession[storeDir] != "-" ) { storeId = runsSession[storeDir] ; sub( /^.*\//, "", storeId ) ; endsText = endsText " and session " storeId " runs" ; }
	}
	else if ( grantKind == "session" ) endsText = "until session " storeId " ends"
	else if ( grantKind == "task" ) { if ( !itemOpen( itemName ) ) return ; endsText = "while item " itemName " is open" ; }
	else {
		if ( ( storeDir "/consumed/" grantRef ) in usedOnce ) return
		if ( nowEpoch - atEpoch > onceTtl ) return
		endsText = "lapses in " ( onceTtl - ( nowEpoch - atEpoch ) ) "s unless used"
	}
	heldList[++heldListCount] = grantKind OFS toolName OFS shownText OFS hintText OFS grantRef " by " signedBy OFS endsText
}

END {
	if ( !indexOk ) exit 1
	if ( runMode == "list" ) {
		for ( loopAt = 1 ; loopAt <= listCount ; loopAt++ ) print listRow[loopAt]
		for ( loopAt = 1 ; loopAt <= heldListCount ; loopAt++ ) print heldList[loopAt]
		exit
	}
	print headerLine
	## -v commonApart=1: the check reads the ceiling, approve and standing rows from the grants index itself, so this file holds the session's own rows alone.
	if ( !commonApart ) {
		partCount = split( storeDirs, storeList, "\n" )
		for ( loopAt = 1 ; loopAt <= partCount ; loopAt++ ) if ( storeList[loopAt] != "" ) print "store", storeList[loopAt]
		for ( loopAt = 1 ; loopAt <= ceilingCount ; loopAt++ ) print "ceiling", ceilingRow[loopAt]
		for ( loopAt = 1 ; loopAt <= approveCount ; loopAt++ ) print "approve", approveRow[loopAt]
		for ( loopAt = 1 ; loopAt <= allowCount ; loopAt++ ) print "allow", allowRow[loopAt]
	}
	if ( sandboxIn != "" ) print "allow", readTools, grantsGlobPattern( sandboxIn "/**" ), "floor"
	if ( sandboxOut != "" ) print "allow", writeTools, grantsGlobPattern( sandboxOut "/**" ), "floor"
	if ( originDir != "" ) print "allow", readTools, grantsGlobPattern( originDir "/**" ), "floor"
	## The run seats of S6.41, this run's own: what it reviews is read, by the floor.
	partCount = split( ENVIRON["agentsGrantsRunSeats"], seatList, "\n" )
	for ( loopAt = 1 ; loopAt <= partCount ; loopAt++ ) if ( seatList[loopAt] != "" ) print "allow", readTools, grantsGlobPattern( seatList[loopAt] "/**" ), "floor"
	for ( loopAt = 1 ; loopAt <= heldCount ; loopAt++ ) print heldRow[loopAt]
	for ( loopAt = 1 ; loopAt <= onceCount ; loopAt++ ) print onceRow[loopAt]
	print "end"
}
