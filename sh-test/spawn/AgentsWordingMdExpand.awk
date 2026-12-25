## AgentsWordingMdExpand.awk -- expand one scenario md file into the scenario folder layout the wording harness reads.
##   OUT_DIR=<new folder> awk -f AgentsWordingMdExpand.awk <scenario>.md
## The md grammar is the `wording-scenario-md` entry of MAGIC.md.
function trimText( rawText ) { sub( /^[ \t]+/, "", rawText ) ; sub( /[ \t]+$/, "", rawText ) ; return rawText ; }
function mdFail( whatText, atLine ) { if ( atLine == "" ) atLine = NR ; printf "⛔ ERROR: AgentsWordingMdExpand: %s (line %d)\n", whatText, atLine > "/dev/stderr" ; mdFailed = 1 ; exit 2 ; }
function claimName( relPath ) { if ( relPath in claimedNames ) mdFail( "a name written twice: " relPath ) ; claimedNames[relPath] = 1 ; return relPath ; }
function safeName( pathText ) { return pathText ~ /^[A-Za-z0-9._][A-Za-z0-9._-]*(\/[A-Za-z0-9._][A-Za-z0-9._-]*)*$/ && pathText !~ /(^|\/)\.\.(\/|$)/ ; }
function parentOf( pathText,   slashAt, scanPos ) { for ( scanPos = length( pathText ) ; scanPos > 0 ; scanPos-- ) if ( substr( pathText, scanPos, 1 ) == "/" ) { slashAt = scanPos ; break ; } ; return slashAt ? substr( pathText, 1, slashAt - 1 ) : "" ; }
function quoteArg( argText,   partCount, partIndex, quoteParts, quoteText ) {
	partCount = split( argText, quoteParts, "'" )
	quoteText = ""
	for ( partIndex = 1 ; partIndex <= partCount ; partIndex++ ) quoteText = quoteText ( partIndex > 1 ? "'\\''" : "" ) quoteParts[partIndex]
	return "'" quoteText "'"
}
function makeFolder( relPath,   folderPath, walkPath ) {
	if ( relPath == "" || ( relPath in madeFolder ) ) return
	if ( !safeName( relPath ) ) mdFail( "a bad folder name: " relPath )
	folderPath = outDir "/" relPath
	if ( system( "mkdir -p " quoteArg( folderPath ) ) != 0 ) mdFail( "cannot make the folder " folderPath )
	for ( walkPath = relPath ; walkPath != "" ; walkPath = parentOf( walkPath ) ) madeFolder[walkPath] = 1
}
function writeText( relPath, fileBody,   fullPath, closeStatus ) {
	if ( !safeName( relPath ) ) mdFail( "a bad file name: " relPath )
	makeFolder( parentOf( relPath ) )
	fullPath = outDir "/" relPath
	printf "%s", fileBody > fullPath
	closeStatus = close( fullPath )
	if ( closeStatus != 0 ) mdFail( "cannot write " fullPath )
	fileWritten[relPath] = 1
}
function splitCells( rowLine, cellArr,   cellCount, cellIndex, cellChar, cellText, restText, rowLen, edgePad ) {
	restText = rowLine
	sub( /^[ ]*\|/, "", restText ) ; sub( /\|[ ]*$/, "", restText )
	cellCount = 0 ; cellText = "" ; rowLen = length( restText )
	for ( cellIndex = 1 ; cellIndex <= rowLen ; cellIndex++ ) {
		cellChar = substr( restText, cellIndex, 1 )
		if ( cellChar == "\\" && cellIndex < rowLen ) { cellIndex++ ; cellText = cellText substr( restText, cellIndex, 1 ) ; continue ; }
		if ( cellChar == "|" ) { cellArr[++cellCount] = cellText ; cellText = "" ; continue ; }
		cellText = cellText cellChar
	}
	cellArr[++cellCount] = cellText
	for ( cellIndex = 1 ; cellIndex <= cellCount ; cellIndex++ ) {
		if ( substr( cellArr[cellIndex], 1, 1 ) == " " ) cellArr[cellIndex] = substr( cellArr[cellIndex], 2 )
		edgePad = length( cellArr[cellIndex] )
		if ( edgePad > 0 && substr( cellArr[cellIndex], edgePad, 1 ) == " " ) cellArr[cellIndex] = substr( cellArr[cellIndex], 1, edgePad - 1 )
	}
	return cellCount
}
function tableAdd( rowLine,   cellCount, cellIndex, lastCell, tableLine ) {
	cellCount = splitCells( rowLine, cellArr )
	for ( cellIndex = 1 ; cellIndex <= cellCount ; cellIndex++ ) if ( cellArr[cellIndex] !~ /^[-: ]*$/ ) break
	if ( cellIndex > cellCount ) return
	if ( !tableHeadSeen ) { tableHeadSeen = 1 ; return ; }
	lastCell = cellCount
	while ( lastCell > 0 && cellArr[lastCell] == "" ) lastCell--
	tableLine = ""
	for ( cellIndex = 1 ; cellIndex <= lastCell ; cellIndex++ ) tableLine = tableLine ( cellIndex > 1 ? "\t" : "" ) cellArr[cellIndex]
	tableText = tableText tableLine "\n"
}
function flushBlock(   folderCount, folderPath, folderIndex ) {
	if ( pendingTarget == "" && pendingKind == "" ) return
	if ( pendingKind == "table" ) {
		writeText( pendingTarget, tableText )
	} else if ( pendingKind == "folders" ) {
		folderCount = split( folderText, folderPath, "\n" )
		for ( folderIndex = 1 ; folderIndex <= folderCount ; folderIndex++ ) if ( folderPath[folderIndex] != "" ) makeFolder( folderPath[folderIndex] )
	} else if ( pendingTarget in sameRef ) {
		if ( fenceHad ) mdFail( "a fence and a Same as reference line for " pendingTarget )
	} else if ( fenceHad ) {
		writeText( pendingTarget, fenceText )
	} else {
		mdFail( "no body for " pendingTarget )
	}
	pendingTarget = "" ; pendingKind = "" ; fenceText = "" ; fenceHad = 0 ; tableText = "" ; tableHeadSeen = 0 ; folderText = ""
}
BEGIN { outDir = ENVIRON["OUT_DIR"] ; if ( outDir == "" ) mdFail( "no output folder in OUT_DIR" ) ; if ( outDir ~ /(^|\/)\.\.(\/|$)/ || outDir ~ /\n/ ) mdFail( "a bad output folder: " outDir ) ; sectionName = "" ; pendingTarget = "" ; pendingKind = "" ; caseName = "" ; inFence = 0 ; fenceHad = 0 ; fenceText = "" ; tableText = "" ; tableHeadSeen = 0 ; folderText = "" ; worldCount = 0 ; nSameRef = 0 ; }
{
	bodyLine = $0
	if ( inFence ) {
		if ( bodyLine == "````" ) { inFence = 0 ; next ; }
		fenceText = fenceText bodyLine "\n"
		next
	}
	if ( bodyLine ~ /^````[A-Za-z]*$/ ) {
		if ( pendingTarget == "" ) mdFail( "a fence outside a named block" )
		if ( pendingKind != "fence" ) mdFail( "a fence in a table block: " pendingTarget )
		if ( fenceHad ) mdFail( "a second fence under " pendingTarget )
		inFence = 1 ; fenceHad = 1 ; fenceOpenAt = NR ; fenceText = "" ; next
	}
	if ( bodyLine ~ /^#(#(#(#(#(#)?)?)?)?)?[ \t]/ ) {
		flushBlock()
		headLevel = 0 ; while ( substr( bodyLine, headLevel + 1, 1 ) == "#" ) headLevel++
		headText = trimText( substr( bodyLine, headLevel + 1 ) )
		if ( headLevel == 1 ) { sectionName = "" ; caseName = "" ; next ; }
		if ( headLevel == 2 ) { sectionName = headText ; caseName = "" ; if ( sectionName == "Inputs" ) { pendingTarget = claimName( "turns.txt" ) ; pendingKind = "fence" ; } ; next ; }
		if ( sectionName == "Conditions" && headLevel == 3 ) {
			if ( headText ~ /^world\// ) { worldCount++ ; pendingTarget = claimName( headText ) ; pendingKind = "fence" ; }
			else if ( headText == "SCENARIO.md" ) { pendingTarget = claimName( "SCENARIO.md" ) ; pendingKind = "fence" ; }
			else if ( headText == "Empty folders" ) { claimName( "Empty folders" ) ; pendingKind = "folders" ; }
			else if ( headText == "Refused files" ) { pendingTarget = claimName( "refused.txt" ) ; pendingKind = "fence" ; }
			else if ( headText == "Team cases" ) { pendingTarget = claimName( "cases.txt" ) ; pendingKind = "fence" ; }
			else if ( headText == "Project rows" ) { pendingTarget = claimName( "project.tsv" ) ; pendingKind = "table" ; }
			else mdFail( "unknown Conditions heading: " headText )
			next
		}
		if ( sectionName == "Expectations" && headLevel == 3 ) {
			if ( headText == "Start passes" ) { pendingTarget = claimName( "start-passes.txt" ) ; pendingKind = "fence" ; }
			else if ( headText == "Rows" ) { pendingTarget = claimName( "checks.tsv" ) ; pendingKind = "table" ; }
			else mdFail( "unknown Expectations heading: " headText )
			next
		}
		if ( sectionName == "Reference" && headLevel == 3 ) {
			if ( !safeName( headText ) ) mdFail( "a bad Reference file name: " headText )
			pendingTarget = claimName( "reference/" headText ) ; pendingKind = "fence" ; next
		}
		if ( sectionName == "Cases" && headLevel == 3 ) {
			if ( !safeName( headText ) || headText ~ /\// ) mdFail( "a bad case name: " headText )
			claimName( "cases/" headText )
			caseName = headText ; next
		}
		if ( sectionName == "Cases" && headLevel == 4 ) {
			if ( caseName == "" ) mdFail( "a case file outside a case: " headText )
			if ( headText != "expect" && headText != "asks.tsv" && headText != "actions.txt" && headText !~ /^world\/./ ) mdFail( "unknown case file: " headText )
			if ( !safeName( headText ) ) mdFail( "a bad case file name: " headText )
			pendingTarget = claimName( "cases/" caseName "/" headText ) ; pendingKind = "fence" ; next
		}
		mdFail( "heading in an unexpected place: " bodyLine )
	}
	if ( pendingTarget == "" && pendingKind == "" ) next
	if ( pendingKind == "fence" && bodyLine ~ /^Same as reference: / ) {
		refPath = trimText( substr( bodyLine, 19 ) )
		if ( !safeName( refPath ) ) mdFail( "a bad Same as reference path: " refPath )
		sameRef[pendingTarget] = refPath
		nSameRef++ ; sameRefTarget[nSameRef] = pendingTarget
		next
	}
	if ( pendingKind == "table" && bodyLine ~ /^\|/ ) { tableAdd( bodyLine ) ; next ; }
	if ( pendingKind == "folders" ) { if ( bodyLine != "" ) folderText = folderText bodyLine "\n" ; next ; }
}
END {
	if ( mdFailed ) exit 2
	if ( worldCount == 0 ) mdFail( "no world block: a scenario needs a ### world/<file> block" )
	if ( inFence ) mdFail( "a fence still open at the end", fenceOpenAt )
	flushBlock()
	for ( sameIndex = 1 ; sameIndex <= nSameRef ; sameIndex++ ) {
		targetName = sameRefTarget[sameIndex] ; makeFolder( parentOf( targetName ) )
		if ( system( "cp " quoteArg( outDir "/reference/" sameRef[targetName] ) " " quoteArg( outDir "/" targetName ) ) != 0 ) mdFail( "cannot copy reference/" sameRef[targetName] " to " targetName )
		fileWritten[targetName] = 1
	}
	needCount = split( "turns.txt checks.tsv project.tsv refused.txt start-passes.txt reference/asks.tsv", needNames, " " )
	for ( sameIndex = 1 ; sameIndex <= needCount ; sameIndex++ ) if ( !( needNames[sameIndex] in fileWritten ) ) mdFail( "no block writes " needNames[sameIndex] )
	printf "AgentsWordingMdExpand: expanded into %s\n", outDir
}
