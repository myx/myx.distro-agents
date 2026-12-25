#!/usr/bin/env awk
# Fills an inbox-item document template (sh-lib/templates/inbox-item.<type>.document.format.md) from the
# member's slots. The slots travel in a file, its path in IDS_SLOTS, one slot a line: `key: value` is a
# single-line slot; a `key:` line alone opens a multi-line slot whose value is the indented lines that
# follow, until the next column-0 `key:` line. Blank lines inside a multi-line value are kept. The slots
# are filled by the one shared filler, loaded ahead of this file (AgentsToolsToolingTemplateFill,
# AgentsToolingTemplateFill.awk): by position, never gsub, so & and \ in a value pass through literally.
# A slot the template does not name stays unused. Exit 3: the template lacks its document block. Exit 4:
# the slots file cannot be read.

## The leading and trailing blank lines of a multi-line value dropped, its common indentation stripped,
## its blank lines kept. A single-line value is returned unchanged.
function idsClean( idsValue,    idsLines, idsCount, idsAt, idsFirst, idsLast, idsMin, idsIndent, idsLine, idsOut ) {
	idsCount = split( idsValue, idsLines, "\n" )
	idsFirst = 1 ; idsLast = idsCount
	while ( idsFirst <= idsCount && idsLines[idsFirst] ~ /^[[:space:]]*$/ ) idsFirst++
	while ( idsLast >= idsFirst && idsLines[idsLast] ~ /^[[:space:]]*$/ ) idsLast--
	if ( idsFirst > idsLast ) return ""
	idsMin = -1
	for ( idsAt = idsFirst ; idsAt <= idsLast ; idsAt++ ) {
		if ( idsLines[idsAt] ~ /^[[:space:]]*$/ ) continue
		idsIndent = 0
		while ( idsIndent < length( idsLines[idsAt] ) && ( substr( idsLines[idsAt], idsIndent + 1, 1 ) == " " || substr( idsLines[idsAt], idsIndent + 1, 1 ) == "\t" ) ) idsIndent++
		if ( idsMin < 0 || idsIndent < idsMin ) idsMin = idsIndent
	}
	if ( idsMin <= 0 ) {
		idsOut = ""
		for ( idsAt = idsFirst ; idsAt <= idsLast ; idsAt++ ) idsOut = idsOut ( idsAt > idsFirst ? "\n" : "" ) idsLines[idsAt]
		return idsOut
	}
	idsOut = ""
	for ( idsAt = idsFirst ; idsAt <= idsLast ; idsAt++ ) {
		idsLine = idsLines[idsAt]
		if ( idsAt > idsFirst ) idsOut = idsOut "\n"
		idsOut = idsOut ( idsLine ~ /^[[:space:]]*$/ ? idsLine : substr( idsLine, idsMin + 1 ) )
	}
	return idsOut
}

## The slots, read from IDS_SLOTS into slot[name].
function idsRead( idsFile,    idsLine, idsKey, idsVal, idsCur, idsFirst ) {
	idsCur = "" ; idsFirst = 1
	while ( ( getline idsLine < idsFile ) > 0 ) {
		if ( idsLine ~ /^[a-z][a-z0-9-]*:[[:space:]]*$/ ) {
			## `key:` alone: a multi-line slot, its value the indented lines that follow.
			idsKey = idsLine ; sub( /:.*$/, "", idsKey )
			idsSlot[idsKey] = "" ; idsCur = idsKey ; idsFirst = 1
		} else if ( idsLine ~ /^[a-z][a-z0-9-]*:[[:space:]]/ ) {
			## `key: value`: a single-line slot.
			idsKey = idsLine ; sub( /:.*$/, "", idsKey )
			idsVal = idsLine ; sub( /^[a-z][a-z0-9-]*:[[:space:]]*/, "", idsVal )
			idsSlot[idsKey] = idsVal ; idsCur = "" ; idsFirst = 1
		} else if ( idsCur != "" && ( idsLine ~ /^[[:space:]]/ || idsLine ~ /^[[:space:]]*$/ ) ) {
			## an indented or blank line of the open multi-line slot.
			idsSlot[idsCur] = idsSlot[idsCur] ( idsFirst ? "" : "\n" ) idsLine ; idsFirst = 0
		} else {
			idsCur = "" ; idsFirst = 1
		}
	}
	close( idsFile )
	for ( idsKey in idsSlot ) idsSlot[idsKey] = idsClean( idsSlot[idsKey] )
}

## The value the shared filler asks for (AgentsToolingTemplateFill.awk): a slot of the inbox document,
## from the slots file, else from an IDS_<name> environment variable. A value with a hyphen in its name
## comes from the file only.
function ttSlot( idsName ) {
	if ( idsName in idsSlot ) return idsSlot[idsName]
	if ( ( "IDS_" idsName ) in ENVIRON ) return ENVIRON["IDS_" idsName]
	return ""
}

BEGIN {
	if ( ! ttRead( ARGV[1] ) ) exit 3
	if ( ! ( ( "Skeleton" SUBSEP "document" ) in ttHas ) ) exit 3
	if ( ENVIRON["IDS_SLOTS"] != "" ) idsRead( ENVIRON["IDS_SLOTS"] )
	print ttFill( ttBlock["Skeleton", "document"] )
	exit 0
}
