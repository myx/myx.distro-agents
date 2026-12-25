## Takes one MAGIC.md and ENVIRON["MDAT_MAGIC_HEADING"] (the section's name) and ENVIRON["MDAT_MAGIC_BODY"] (its new body); gives the file with the body of that section
## (from its heading line to the next `## ` or `# ` line, or the end) replaced by the text given, with one blank line before the next heading and none after the body
## where the section ends the file; a file with no such section gets it at its end. The word on stderr says which: UPDATED, REPAIRED, ADDED or TITLE-HEADING.
BEGIN { headingLine = "## " ENVIRON["MDAT_MAGIC_HEADING"] ; titleLine = "# " ENVIRON["MDAT_MAGIC_HEADING"] ; bodyText = ENVIRON["MDAT_MAGIC_BODY"] ; sub( /[ \t\n]+$/, "", bodyText ) ; inSection = 0 ; foundFlag = 0 ; titleSeen = 0 ; levelOneCount = 0 ; repairedFlag = 0 ; }
function emitBody() { print "" ; print bodyText ; }
{
	if ( inSection ) {
		if ( $0 ~ /^## / || $0 ~ /^# / ) { inSection = 0 ; print "" ; print ; }
		next ;
	}
	## A level-1 heading below the first is a stray: the one named is written as the section it should be.
	if ( $0 == titleLine && levelOneCount > 0 ) { print headingLine ; foundFlag = 1 ; repairedFlag = 1 ; inSection = 1 ; emitBody() ; next ; }
	print ;
	lastBlank = ( $0 == "" ) ? 1 : 0 ;
	if ( $0 == headingLine ) { foundFlag = 1 ; inSection = 1 ; emitBody() ; }
	if ( $0 == titleLine ) { titleSeen = 1 ; }
	if ( $0 ~ /^# / ) { levelOneCount++ ; }
}
END {
	if ( ! foundFlag && titleSeen ) {
		print "TITLE-HEADING" > "/dev/stderr" ;
	} else if ( ! foundFlag ) {
		## An added section ends the file: one blank before its heading where the file does not end on one, then the heading, a blank, the body.
		if ( NR > 0 && lastBlank != 1 ) print "" ;
		print headingLine ; print "" ; print bodyText ;
		print "ADDED" > "/dev/stderr" ;
	} else {
		print ( repairedFlag ? "REPAIRED" : "UPDATED" ) > "/dev/stderr" ;
	}
}
