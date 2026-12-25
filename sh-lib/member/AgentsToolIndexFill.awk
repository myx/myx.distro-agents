#!/usr/bin/env awk
# Fills the tool index (sh-lib/templates/tool-index.document.format.md) from the generator's input
# (AgentsToolsToolIndexData, AgentsTools.InternOpToolIndex.exec.include): its path in TIX_DATA, one
# TAB-separated row a line -- member, shell, calls, may and holds rows. It reads each tool file's
# help (the syntax lines, the Summary, the entries of the Options) and the tools' declarations
# (the harness's tools list, the MCP server's own tools) itself, each file once. The slots are
# filled by the one shared filler, loaded ahead of this file (AgentsToolsToolingTemplateFill,
# AgentsToolingTemplateFill.awk). Nothing here depends on a date, a time or an order of input
# that is not byte order: the same inputs give the same bytes.
# Exit 3: the template lacks a block. Exit 4: the input cannot be read.

## A text's first sentence, its white space closed up, at most 120 characters: cut at the last
## word that fits, with `...`. A full stop of `e.g.`, `i.e.` or `etc.` ends no sentence.
function tixSentence( textValue,    scanAt, textSize, aheadChar, cutText ) {
	gsub( /[ \t\r\n]+/, " ", textValue ) ; sub( /^ /, "", textValue ) ; sub( / $/, "", textValue )
	textSize = length( textValue )
	for ( scanAt = 1 ; scanAt <= textSize ; scanAt++ ) {
		if ( substr( textValue, scanAt, 1 ) != "." ) continue
		aheadChar = ( scanAt == textSize ) ? " " : substr( textValue, scanAt + 1, 1 )
		if ( aheadChar != " " ) continue
		if ( scanAt >= 4 && substr( textValue, scanAt - 3, 4 ) ~ /^(e\.g|i\.e|etc)\.$/ ) continue
		textValue = substr( textValue, 1, scanAt ) ; break
	}
	if ( length( textValue ) <= 120 ) return textValue
	cutText = substr( textValue, 1, 117 ) ; sub( /[\300-\377][\200-\277]*$/, "", cutText ) ; sub( / [^ ]*$/, "", cutText )
	return cutText "..."
}

## A JSON string's text from just after its opening quote, to its closing one, its escapes read.
function tixJsonString( textValue,    scanAt, textSize, charText, outText, nextChar ) {
	outText = "" ; textSize = length( textValue )
	for ( scanAt = 1 ; scanAt <= textSize ; scanAt++ ) {
		charText = substr( textValue, scanAt, 1 )
		if ( charText == "\"" ) break
		if ( charText == "\\" && scanAt < textSize ) {
			nextChar = substr( textValue, ++scanAt, 1 )
			if ( nextChar == "n" || nextChar == "t" || nextChar == "r" ) outText = outText " "
			else if ( nextChar == "u" ) { outText = outText "\\u" ; }
			else outText = outText nextChar
			continue
		}
		outText = outText charText
	}
	return outText
}

## One tool file's help: its operations in the order of its syntax lines, each once, with its
## family, its entry's first sentence, and the Summary's. Entry heads one after another share
## the text under them: entryOp holds them all, by spaces.
function tixReadHelp( toolFile, helpFile,    lineText, syntaxPart, opWord, wordList, readZone, entryOp, collectFlag, textValue, lastHead ) {
	opCount[toolFile] = 0 ; summaryText[toolFile] = "" ; readZone = "syntax" ; entryOp = "" ; collectFlag = 0 ; textValue = "" ; lastHead = 0
	if ( helpFile == "" ) return
	while ( ( getline lineText < helpFile ) > 0 ) {
		if ( lineText ~ /^##  Summary:/ ) { readZone = "summary" ; textValue = "" ; continue ; }
		if ( lineText ~ /^##  Options:/ ) { readZone = "options" ; continue ; }
		if ( lineText ~ /^##  / ) { tixEntryEnd( toolFile, entryOp, textValue ) ; entryOp = "" ; readZone = "other" ; continue ; }
		if ( readZone == "syntax" ) {
			if ( index( lineText, "📘 syntax: " ) != 1 ) continue
			syntaxPart = substr( lineText, length( "📘 syntax: " ) + 1 )
			if ( split( syntaxPart, wordList, " " ) < 2 ) continue
			opWord = wordList[2] ; gsub( /[][]/, "", opWord )
			## The manual is one for every tool file: a file lists the operations whose syntax lines name it.
			if ( wordList[1] != toolFile ) continue
			if ( opWord !~ /^--/ || ( ( toolFile, opWord ) in opSeen ) ) continue
			opSeen[toolFile, opWord] = 1
			opName[toolFile, ++opCount[toolFile]] = opWord
			opFamily[toolFile, opCount[toolFile]] = tixFamily( opWord )
			familyCount[toolFile, tixFamily( opWord )]++
			continue
		}
		if ( readZone == "summary" ) {
			if ( summaryText[toolFile] != "" ) continue
			if ( lineText ~ /^[ \t]*$/ ) { if ( textValue != "" ) summaryText[toolFile] = tixSentence( textValue ) ; continue ; }
			textValue = textValue " " lineText
			continue
		}
		if ( readZone != "options" ) continue
		if ( lineText ~ /^\t\t--/ ) {
			opWord = lineText ; sub( /^\t\t/, "", opWord ) ; sub( /[ \t].*$/, "", opWord )
			if ( lastHead ) { entryOp = entryOp " " opWord ; continue ; }
			tixEntryEnd( toolFile, entryOp, textValue )
			entryOp = opWord ; textValue = "" ; collectFlag = 1 ; lastHead = 1
			continue
		}
		lastHead = 0
		if ( entryOp == "" || ! collectFlag ) continue
		## The entry's first paragraph; one that starts with an option of its own is no
		## description, and a `--` inside the paragraph is part of its text.
		if ( lineText ~ /^[ \t]*$/ ) { if ( textValue != "" ) collectFlag = 0 ; continue ; }
		if ( textValue == "" && lineText ~ /^\t\t\t--/ ) { collectFlag = 0 ; continue ; }
		textValue = textValue " " lineText
	}
	tixEntryEnd( toolFile, entryOp, textValue )
	close( helpFile )
}
function tixEntryEnd( toolFile, opText, textValue,    wordList, wordCount, scanAt ) {
	if ( opText == "" || textValue == "" ) return
	wordCount = split( opText, wordList, " " )
	for ( scanAt = 1 ; scanAt <= wordCount ; scanAt++ ) if ( ! ( ( toolFile, wordList[scanAt] ) in helpEntry ) ) helpEntry[toolFile, wordList[scanAt]] = tixSentence( textValue )
}

## An operation's family: `--` and its first word with the dash after it, or the whole
## operation where its name is one word.
function tixFamily( opWord,    restText, dashAt ) {
	if ( opWord in coordOp ) return "coordinator"
	restText = substr( opWord, 3 ) ; dashAt = index( restText, "-" )
	return dashAt ? "--" substr( restText, 1, dashAt ) : opWord
}

## The tools one file declares, `"name":"<tool>","description":"...`, in its order, each once
## across the files read.
function tixReadTools( toolFile,    lineText, nameText, startAt ) {
	if ( toolFile == "" ) return
	while ( ( getline lineText < toolFile ) > 0 ) {
		while ( match( lineText, /"name":"[A-Za-z_]+","description":"/ ) ) {
			nameText = substr( lineText, RSTART + 8 ) ; sub( /".*$/, "", nameText )
			startAt = RSTART + RLENGTH
			if ( ! ( nameText in toolSeen ) ) {
				toolSeen[nameText] = 1
				toolName[++toolCount] = nameText
				toolText[nameText] = tixSentence( tixJsonString( substr( lineText, startAt ) ) )
			}
			lineText = substr( lineText, startAt )
		}
	}
	close( toolFile )
}

## Members joined for a hint: in byte order, by ` or `.
function tixJoin( itemList, itemCount,    scanAt, outText ) {
	outText = ""
	for ( scanAt = 1 ; scanAt <= itemCount ; scanAt++ ) outText = outText ( scanAt > 1 ? " or " : "" ) itemList[scanAt]
	return outText
}

## The value the shared filler asks for (AgentsToolingTemplateFill.awk).
function ttSlot( nameText ) {
	if ( nameText == "member" ) return curMember
	if ( nameText == "file" ) return curFile
	if ( nameText == "command" ) return curCommand
	if ( nameText == "summary" ) return curSummary
	if ( nameText == "op" ) return curOp
	if ( nameText == "description" ) return curText
	if ( nameText == "family" ) return curFamilyText
	if ( nameText == "hint" ) return curHint
	if ( nameText == "count" ) return curCount
	if ( nameText == "owners" ) return curOwners
	if ( nameText == "tool" ) return curTool
	return ""
}
function tixBlock( name ) {
	if ( ! ( ( "Skeleton" SUBSEP name ) in ttHas ) ) { tixFailed = 3 ; return ; }
	print ttFill( ttBlock["Skeleton", name] )
}

BEGIN {
	if ( ! ttRead( ARGV[1] ) ) { exit 3 ; }
	for ( needNo = split( "head member shell shell-file shell-file-bare op op-bare family-held family-console family-closed calls call call-held", needList, " " ) ; needNo > 0 ; needNo-- )
		if ( ! ( ( "Skeleton" SUBSEP needList[needNo] ) in ttHas ) ) exit 3
	dataFile = ENVIRON["TIX_DATA"]
	if ( dataFile == "" ) exit 4
	while ( ( readRc = ( getline rowText < dataFile ) ) > 0 ) {
		fieldCount = split( rowText, fieldList, "\t" )
		if ( fieldList[1] == "member" && fieldList[2] != "" ) memberList[++memberCount] = fieldList[2]
		else if ( fieldList[1] == "shell" ) { shellFile[++shellCount] = fieldList[2] ; shellCommand[shellCount] = fieldList[3] ; shellHelp[shellCount] = fieldList[4] ; shellSummary[shellCount] = fieldList[5] ; }
		else if ( fieldList[1] == "coordop" ) coordOp[fieldList[2]] = 1
		else if ( fieldList[1] == "calls" ) { harnessTools = fieldList[2] ; mcpTools = fieldList[3] ; }
		else if ( fieldList[1] == "may" ) {
			checkedFamily[fieldList[2]] = 1 ; mayMap[fieldList[2], fieldList[3]] = ( fieldList[4] == "yes" )
			if ( fieldList[4] == "yes" && fieldList[3] != "" ) mayList[fieldList[2], ++mayCount[fieldList[2]]] = fieldList[3]
		}
		else if ( fieldList[1] == "holds" ) { holdMap[fieldList[2], fieldList[3]] = 1 ; holdList[fieldList[2], ++holdCount[fieldList[2]]] = fieldList[3] ; }
	}
	if ( readRc < 0 ) exit 4
	close( dataFile )
	for ( shellNo = 1 ; shellNo <= shellCount ; shellNo++ ) { tixReadHelp( shellFile[shellNo], shellHelp[shellNo] ) ; if ( shellSummary[shellNo] != "" ) summaryText[shellFile[shellNo]] = shellSummary[shellNo] ; }
	tixReadTools( harnessTools ) ; tixReadTools( mcpTools )

	tixBlock( "head" )
	for ( memberNo = 1 ; memberNo <= memberCount ; memberNo++ ) {
		curMember = memberList[memberNo]
		tixBlock( "member" )
		tixBlock( "shell" )
		for ( shellNo = 1 ; shellNo <= shellCount ; shellNo++ ) {
			curFile = shellFile[shellNo] ; curCommand = shellCommand[shellNo] ; curSummary = summaryText[curFile]
			if ( shellHelp[shellNo] == "" || opCount[curFile] == 0 ) { tixBlock( "shell-file-bare" ) ; continue ; }
			tixBlock( "shell-file" )
			split( "", familyShown )
			for ( opNo = 1 ; opNo <= opCount[curFile] ; opNo++ ) {
				curOp = opName[curFile, opNo] ; curFamily = opFamily[curFile, opNo]
				if ( ! ( curFamily in checkedFamily ) || mayMap[curFamily, curMember] ) {
					if ( ( curFile, curOp ) in helpEntry ) { curText = helpEntry[curFile, curOp] ; tixBlock( "op" ) ; }
					else tixBlock( "op-bare" )
					continue
				}
				if ( curFamily in familyShown ) continue
				familyShown[curFamily] = 1
				curCount = familyCount[curFile, curFamily]
				if ( curFamily == "coordinator" ) { curFamilyText = "the coordinator\047s own operations" ; curHint = "" ; }
				else { curFamilyText = "`" curFamily "*`" ; curHint = " " curFamily ; }
				split( "", ownerList ) ; ownerCount = 0
				for ( keyNo = 1 ; keyNo <= mayCount[curFamily] ; keyNo++ ) ownerList[++ownerCount] = mayList[curFamily, keyNo]
				curOwners = tixJoin( ownerList, ownerCount )
				if ( ownerCount ) tixBlock( "family-held" )
				else if ( mayMap[curFamily, ""] ) tixBlock( "family-console" )
				else tixBlock( "family-closed" )
			}
		}
		tixBlock( "calls" )
		for ( toolNo = 1 ; toolNo <= toolCount ; toolNo++ ) {
			curTool = toolName[toolNo] ; curText = toolText[curTool]
			if ( ! holdCount[curTool] || ( ( curTool, curMember ) in holdMap ) || ( ( curTool, "*" ) in holdMap ) ) { tixBlock( "call" ) ; continue ; }
			split( "", ownerList ) ; ownerCount = 0
			for ( keyNo = 1 ; keyNo <= holdCount[curTool] ; keyNo++ ) ownerList[++ownerCount] = holdList[curTool, keyNo]
			curOwners = tixJoin( ownerList, ownerCount )
			tixBlock( "call-held" )
		}
	}
	exit tixFailed
}
