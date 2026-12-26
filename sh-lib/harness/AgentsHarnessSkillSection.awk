#!/usr/bin/env awk
# Prints only the named sections of a Markdown file: each from its heading down to the next
# heading of the same or a higher level. ENVIRON["skillSections"] holds the heading texts,
# separated by |, matched exactly once surrounding blanks are trimmed. Sections print in the
# order asked, a blank line between them. Lines inside ``` or ~~~ fences are never headings.
# One unknown section prints ERROR, naming every heading the file has, and nothing else.
function trimText( trimInput ) { sub( /^[ \t]+/, "", trimInput ) ; sub( /[ \t]+$/, "", trimInput ) ; return trimInput ; }
BEGIN {
	wantCount = split( ENVIRON["skillSections"], wantRaw, "|" )
	wantTotal = 0
	for ( loopAt = 1 ; loopAt <= wantCount ; loopAt++ ) {
		wantItem = trimText( wantRaw[loopAt] )
		if ( wantItem == "" || ( wantItem in wantIndex ) ) continue
		wantTotal++ ; wantText[wantTotal] = wantItem ; wantIndex[wantItem] = wantTotal
	}
	inFence = 0 ; headCount = 0 ; currentNo = 0
}
{
	lineText = $0
	if ( lineText ~ /^( ( ( )?)?)?(```|~~~)/ ) inFence = !inFence
	if ( !inFence && lineText ~ /^#(#(#(#(#(#)?)?)?)?)?[ \t]/ ) {
		headLevel = match( lineText, /^#+/ ) ? RLENGTH : 0
		headText = substr( lineText, headLevel + 1 ) ; sub( /[ \t]+#+[ \t]*$/, "", headText ) ; headText = trimText( headText )
		headCount++ ; headLine[headCount] = lineText
		if ( currentNo && headLevel <= currentLevel ) currentNo = 0
		if ( !currentNo && ( headText in wantIndex ) && !( headText in foundSet ) ) {
			currentNo = wantIndex[headText] ; currentLevel = headLevel ; foundSet[headText] = 1
		}
	}
	if ( currentNo ) bodyList[currentNo] = bodyList[currentNo] lineText "\n"
}
END {
	missingText = ""
	for ( loopAt = 1 ; loopAt <= wantTotal ; loopAt++ ) if ( !( wantText[loopAt] in foundSet ) ) missingText = missingText ( missingText == "" ? "" : " | " ) wantText[loopAt]
	if ( wantTotal == 0 ) missingText = "<none named>"
	if ( missingText != "" ) {
		printf "ERROR: Skill: no such section: %s -- the headings in this file are:\n", missingText
		for ( loopAt = 1 ; loopAt <= headCount ; loopAt++ ) print headLine[loopAt]
		exit 0
	}
	for ( loopAt = 1 ; loopAt <= wantTotal ; loopAt++ ) {
		if ( loopAt > 1 ) printf "\n"
		printf "%s", bodyList[loopAt]
	}
}
