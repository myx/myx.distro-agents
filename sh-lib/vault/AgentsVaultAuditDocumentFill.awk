#!/usr/bin/env awk
# Fills sh-lib/templates/{audit-item.<type>,vault-item.<type>}.document.format.md from the slots file in VDS_SLOTS via AgentsToolingTemplateFill.awk, loaded first.
# A slot is `key: value`, or a lone `key:` followed by indented lines up to the next column-0 `key:`.
# Exit 3: the template lacks its document block. Exit 4: the slots file cannot be read.

## A multi-line value without edge blank lines and common indentation; a single-line value unchanged.
function vdsClean( valueText,    lineList, lineCount, lineAt, firstLine, lastLine, minIndent, indentWidth, lineText, outText ) {
	lineCount = split( valueText, lineList, "\n" )
	firstLine = 1 ; lastLine = lineCount
	while ( firstLine <= lineCount && lineList[firstLine] ~ /^[[:space:]]*$/ ) firstLine++
	while ( lastLine >= firstLine && lineList[lastLine] ~ /^[[:space:]]*$/ ) lastLine--
	if ( firstLine > lastLine ) return ""
	minIndent = -1
	for ( lineAt = firstLine ; lineAt <= lastLine ; lineAt++ ) {
		if ( lineList[lineAt] ~ /^[[:space:]]*$/ ) continue
		indentWidth = 0
		while ( indentWidth < length( lineList[lineAt] ) && ( substr( lineList[lineAt], indentWidth + 1, 1 ) == " " || substr( lineList[lineAt], indentWidth + 1, 1 ) == "\t" ) ) indentWidth++
		if ( minIndent < 0 || indentWidth < minIndent ) minIndent = indentWidth
	}
	if ( minIndent <= 0 ) {
		outText = ""
		for ( lineAt = firstLine ; lineAt <= lastLine ; lineAt++ ) outText = outText ( lineAt > firstLine ? "\n" : "" ) lineList[lineAt]
		return outText
	}
	outText = ""
	for ( lineAt = firstLine ; lineAt <= lastLine ; lineAt++ ) {
		lineText = lineList[lineAt]
		if ( lineAt > firstLine ) outText = outText "\n"
		outText = outText ( lineText ~ /^[[:space:]]*$/ ? lineText : substr( lineText, minIndent + 1 ) )
	}
	return outText
}

## The slots, read from VDS_SLOTS into slotMap[name].
function vdsRead( filePath,    lineText, slotKey, slotValue, curKey, firstLine ) {
	curKey = "" ; firstLine = 1
	while ( ( getline lineText < filePath ) > 0 ) {
		if ( lineText ~ /^[a-z][a-z0-9-]*:[[:space:]]*$/ ) {
			## `key:` alone: a multi-line slot, its value the indented lines that follow.
			slotKey = lineText ; sub( /:.*$/, "", slotKey )
			slotMap[slotKey] = "" ; curKey = slotKey ; firstLine = 1
		} else if ( lineText ~ /^[a-z][a-z0-9-]*:[[:space:]]/ ) {
			## `key: value`: a single-line slot.
			slotKey = lineText ; sub( /:.*$/, "", slotKey )
			slotValue = lineText ; sub( /^[a-z][a-z0-9-]*:[[:space:]]*/, "", slotValue )
			slotMap[slotKey] = slotValue ; curKey = "" ; firstLine = 1
		} else if ( curKey != "" && ( lineText ~ /^[[:space:]]/ || lineText ~ /^[[:space:]]*$/ ) ) {
			## an indented or blank line of the open multi-line slot.
			slotMap[curKey] = slotMap[curKey] ( firstLine ? "" : "\n" ) lineText ; firstLine = 0
		} else {
			curKey = "" ; firstLine = 1
		}
	}
	close( filePath )
	for ( slotKey in slotMap ) slotMap[slotKey] = vdsClean( slotMap[slotKey] )
}

## The slot for AgentsToolingTemplateFill.awk: from the slots file, else VDS_<name> from the environment unless the name has a hyphen.
function ttSlot( slotName ) {
	if ( slotName in slotMap ) return slotMap[slotName]
	if ( ( "VDS_" slotName ) in ENVIRON ) return ENVIRON["VDS_" slotName]
	return ""
}

BEGIN {
	if ( ! ttRead( ARGV[1] ) ) exit 3
	if ( ! ( ( "Skeleton" SUBSEP "document" ) in ttHas ) ) exit 3
	if ( ENVIRON["VDS_SLOTS"] != "" ) vdsRead( ENVIRON["VDS_SLOTS"] )
	print ttFill( ttBlock["Skeleton", "document"] )
	exit 0
}
