#!/usr/bin/env awk
# Prints only the named sections of a Markdown file: each from its heading down to the next
# heading of the same or a higher level. ENVIRON["skillSections"] holds the heading texts,
# separated by |, matched exactly once surrounding blanks are trimmed. Sections print in the
# order asked, a blank line between them. Lines inside ``` or ~~~ fences are never headings.
# One unknown section prints ERROR, naming every heading the file has, and nothing else.
function trimText( HarnessSkillSectionT ) { sub( /^[ \t]+/, "", HarnessSkillSectionT ) ; sub( /[ \t]+$/, "", HarnessSkillSectionT ) ; return HarnessSkillSectionT ; }
BEGIN {
	wantCount = split( ENVIRON["skillSections"], wantRaw, "|" )
	wantTotal = 0
	for ( HarnessSkillSectionI = 1 ; HarnessSkillSectionI <= wantCount ; HarnessSkillSectionI++ ) {
		HarnessSkillSectionW = trimText( wantRaw[HarnessSkillSectionI] )
		if ( HarnessSkillSectionW == "" || ( HarnessSkillSectionW in wantIndex ) ) continue
		wantTotal++ ; wantText[wantTotal] = HarnessSkillSectionW ; wantIndex[HarnessSkillSectionW] = wantTotal
	}
	inFence = 0 ; headCount = 0 ; HarnessSkillSectionCurrent = 0
}
{
	HarnessSkillSectionLine = $0
	if ( HarnessSkillSectionLine ~ /^( ( ( )?)?)?(```|~~~)/ ) inFence = !inFence
	if ( !inFence && HarnessSkillSectionLine ~ /^#(#(#(#(#(#)?)?)?)?)?[ \t]/ ) {
		HarnessSkillSectionLevel = match( HarnessSkillSectionLine, /^#+/ ) ? RLENGTH : 0
		HarnessSkillSectionText = substr( HarnessSkillSectionLine, HarnessSkillSectionLevel + 1 ) ; sub( /[ \t]+#+[ \t]*$/, "", HarnessSkillSectionText ) ; HarnessSkillSectionText = trimText( HarnessSkillSectionText )
		headCount++ ; headLine[headCount] = HarnessSkillSectionLine
		if ( HarnessSkillSectionCurrent && HarnessSkillSectionLevel <= currentLevel ) HarnessSkillSectionCurrent = 0
		if ( !HarnessSkillSectionCurrent && ( HarnessSkillSectionText in wantIndex ) && !( HarnessSkillSectionText in HarnessSkillSectionFound ) ) {
			HarnessSkillSectionCurrent = wantIndex[HarnessSkillSectionText] ; currentLevel = HarnessSkillSectionLevel ; HarnessSkillSectionFound[HarnessSkillSectionText] = 1
		}
	}
	if ( HarnessSkillSectionCurrent ) HarnessSkillSectionBody[HarnessSkillSectionCurrent] = HarnessSkillSectionBody[HarnessSkillSectionCurrent] HarnessSkillSectionLine "\n"
}
END {
	HarnessSkillSectionMissing = ""
	for ( HarnessSkillSectionI = 1 ; HarnessSkillSectionI <= wantTotal ; HarnessSkillSectionI++ ) if ( !( wantText[HarnessSkillSectionI] in HarnessSkillSectionFound ) ) HarnessSkillSectionMissing = HarnessSkillSectionMissing ( HarnessSkillSectionMissing == "" ? "" : " | " ) wantText[HarnessSkillSectionI]
	if ( wantTotal == 0 ) HarnessSkillSectionMissing = "<none named>"
	if ( HarnessSkillSectionMissing != "" ) {
		printf "ERROR: Skill: no such section: %s -- the headings in this file are:\n", HarnessSkillSectionMissing
		for ( HarnessSkillSectionI = 1 ; HarnessSkillSectionI <= headCount ; HarnessSkillSectionI++ ) print headLine[HarnessSkillSectionI]
		exit 0
	}
	for ( HarnessSkillSectionI = 1 ; HarnessSkillSectionI <= wantTotal ; HarnessSkillSectionI++ ) {
		if ( HarnessSkillSectionI > 1 ) printf "\n"
		printf "%s", HarnessSkillSectionBody[HarnessSkillSectionI]
	}
}
