#!/usr/bin/env awk
# Fills a board-item document template (sh-lib/templates/board-item.<type>.document.format.md) from the
# member's slots. The slots travel in a file, its path in BDS_SLOTS, one slot a line: `key: value` is a
# single-line slot; a `key:` line alone opens a multi-line slot whose value is the indented lines that
# follow, until the next column-0 `key:` line. Blank lines inside a multi-line value are kept. The slots
# are filled by the one shared filler, loaded ahead of this file (AgentsToolsToolingTemplateFill,
# AgentsToolingTemplateFill.awk): by position, never gsub, so & and \ in a value pass through literally.
# A slot the template does not name stays unused. Exit 3: the template lacks its document block. Exit 4:
# the slots file cannot be read.

## The leading and trailing blank lines of a multi-line value dropped, its common indentation stripped,
## its blank lines kept. A single-line value is returned unchanged.
function bdsClean( bdsValue,    bdsLines, bdsCount, bdsAt, bdsFirst, bdsLast, bdsMin, bdsIndent, bdsLine, bdsOut ) {
	bdsCount = split( bdsValue, bdsLines, "\n" )
	bdsFirst = 1 ; bdsLast = bdsCount
	while ( bdsFirst <= bdsCount && bdsLines[bdsFirst] ~ /^[[:space:]]*$/ ) bdsFirst++
	while ( bdsLast >= bdsFirst && bdsLines[bdsLast] ~ /^[[:space:]]*$/ ) bdsLast--
	if ( bdsFirst > bdsLast ) return ""
	bdsMin = -1
	for ( bdsAt = bdsFirst ; bdsAt <= bdsLast ; bdsAt++ ) {
		if ( bdsLines[bdsAt] ~ /^[[:space:]]*$/ ) continue
		bdsIndent = 0
		while ( bdsIndent < length( bdsLines[bdsAt] ) && ( substr( bdsLines[bdsAt], bdsIndent + 1, 1 ) == " " || substr( bdsLines[bdsAt], bdsIndent + 1, 1 ) == "\t" ) ) bdsIndent++
		if ( bdsMin < 0 || bdsIndent < bdsMin ) bdsMin = bdsIndent
	}
	if ( bdsMin <= 0 ) {
		bdsOut = ""
		for ( bdsAt = bdsFirst ; bdsAt <= bdsLast ; bdsAt++ ) bdsOut = bdsOut ( bdsAt > bdsFirst ? "\n" : "" ) bdsLines[bdsAt]
		return bdsOut
	}
	bdsOut = ""
	for ( bdsAt = bdsFirst ; bdsAt <= bdsLast ; bdsAt++ ) {
		bdsLine = bdsLines[bdsAt]
		if ( bdsAt > bdsFirst ) bdsOut = bdsOut "\n"
		bdsOut = bdsOut ( bdsLine ~ /^[[:space:]]*$/ ? bdsLine : substr( bdsLine, bdsMin + 1 ) )
	}
	return bdsOut
}

## The slots, read from BDS_SLOTS into slot[name].
function bdsRead( bdsFile,    bdsLine, bdsKey, bdsVal, bdsCur, bdsFirst ) {
	bdsCur = "" ; bdsFirst = 1
	while ( ( getline bdsLine < bdsFile ) > 0 ) {
		if ( bdsLine ~ /^[a-z][a-z0-9-]*:[[:space:]]*$/ ) {
			## `key:` alone: a multi-line slot, its value the indented lines that follow.
			bdsKey = bdsLine ; sub( /:.*$/, "", bdsKey )
			bdsSlot[bdsKey] = "" ; bdsCur = bdsKey ; bdsFirst = 1
		} else if ( bdsLine ~ /^[a-z][a-z0-9-]*:[[:space:]]/ ) {
			## `key: value`: a single-line slot.
			bdsKey = bdsLine ; sub( /:.*$/, "", bdsKey )
			bdsVal = bdsLine ; sub( /^[a-z][a-z0-9-]*:[[:space:]]*/, "", bdsVal )
			bdsSlot[bdsKey] = bdsVal ; bdsCur = "" ; bdsFirst = 1
		} else if ( bdsCur != "" && ( bdsLine ~ /^[[:space:]]/ || bdsLine ~ /^[[:space:]]*$/ ) ) {
			## an indented or blank line of the open multi-line slot.
			bdsSlot[bdsCur] = bdsSlot[bdsCur] ( bdsFirst ? "" : "\n" ) bdsLine ; bdsFirst = 0
		} else {
			bdsCur = "" ; bdsFirst = 1
		}
	}
	close( bdsFile )
	for ( bdsKey in bdsSlot ) bdsSlot[bdsKey] = bdsClean( bdsSlot[bdsKey] )
}

## The value the shared filler asks for (AgentsToolingTemplateFill.awk): a slot of the board document,
## from the slots file, else from a BDS_<name> environment variable (a caller that fills one slot at a time,
## the dispatch writer). A value with a hyphen in its name comes from the file only.
function ttSlot( bdsName ) {
	if ( bdsName in bdsSlot ) return bdsSlot[bdsName]
	if ( ( "BDS_" bdsName ) in ENVIRON ) return ENVIRON["BDS_" bdsName]
	return ""
}

BEGIN {
	if ( ! ttRead( ARGV[1] ) ) exit 3
	if ( ! ( ( "Skeleton" SUBSEP "document" ) in ttHas ) ) exit 3
	if ( ENVIRON["BDS_SLOTS"] != "" ) bdsRead( ENVIRON["BDS_SLOTS"] )
	print ttFill( ttBlock["Skeleton", "document"] )
	exit 0
}
