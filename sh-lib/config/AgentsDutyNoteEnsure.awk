#!/usr/bin/env awk
# Rewrites one file (ARGV[1]) so it holds exactly one `# Magic-Team duty note` section, first in the
# file, holding the section text in STR_DUTY_NOTE, read from the environment. Every line outside a
# section and outside a frontmatter block is kept byte-identical; only the blank lines around the
# section are normalised. The output ends with a newline. Exit 2: STR_DUTY_NOTE is empty.

BEGIN {
	headingLine = "# Magic-Team duty note" ;
	sectionText = ENVIRON["STR_DUTY_NOTE"] ;
	lineCount = 0 ;
}
{ lineCount++ ; allLine[lineCount] = $0 ; }
END {
	if ( sectionText == "" ) { exit 2 ; }
	frontEnd = 0 ;
	if ( lineCount > 0 && allLine[1] == "---" ) {
		for ( DutyNoteEnsureI = 2 ; DutyNoteEnsureI <= lineCount ; DutyNoteEnsureI++ ) {
			if ( allLine[DutyNoteEnsureI] == "---" ) { frontEnd = DutyNoteEnsureI ; break ; }
		}
	}
	itemCount = 0 ; inFence = 0 ; inSection = 0 ;
	for ( DutyNoteEnsureI = frontEnd + 1 ; DutyNoteEnsureI <= lineCount ; DutyNoteEnsureI++ ) {
		DutyNoteEnsureLine = allLine[DutyNoteEnsureI] ;
		if ( DutyNoteEnsureLine ~ /^```/ ) { inFence = ! inFence ; }
		else if ( ! inFence && DutyNoteEnsureLine ~ /^# / ) {
			if ( DutyNoteEnsureLine == headingLine ) {
				if ( ! inSection ) { itemCount++ ; itemCut[itemCount] = 1 ; itemLine[itemCount] = "" ; }
				inSection = 1 ;
				continue ;
			}
			inSection = 0 ;
		}
		if ( inSection ) { continue ; }
		itemCount++ ; itemCut[itemCount] = 0 ; itemLine[itemCount] = DutyNoteEnsureLine ;
	}
	bodyCount = 0 ; cutPending = 0 ;
	for ( DutyNoteEnsureI = 1 ; DutyNoteEnsureI <= itemCount ; DutyNoteEnsureI++ ) {
		if ( itemCut[DutyNoteEnsureI] ) {
			cutPending = 1 ;
			while ( bodyCount > 0 && DutyNoteEnsureBody[bodyCount] == "" ) { bodyCount-- ; }
			continue ;
		}
		if ( itemLine[DutyNoteEnsureI] == "" ) {
			if ( cutPending || bodyCount == 0 ) { continue ; }
			bodyCount++ ; DutyNoteEnsureBody[bodyCount] = "" ;
			continue ;
		}
		if ( cutPending ) {
			cutPending = 0 ;
			if ( bodyCount > 0 ) { bodyCount++ ; DutyNoteEnsureBody[bodyCount] = "" ; }
		}
		bodyCount++ ; DutyNoteEnsureBody[bodyCount] = itemLine[DutyNoteEnsureI] ;
	}
	for ( DutyNoteEnsureI = 1 ; DutyNoteEnsureI <= frontEnd ; DutyNoteEnsureI++ ) { print allLine[DutyNoteEnsureI] ; }
	if ( frontEnd > 0 ) { print "" ; }
	secCount = split( sectionText, secLine, "\n" ) ;
	for ( DutyNoteEnsureI = 1 ; DutyNoteEnsureI <= secCount ; DutyNoteEnsureI++ ) { print secLine[DutyNoteEnsureI] ; }
	if ( bodyCount > 0 ) { print "" ; }
	for ( DutyNoteEnsureI = 1 ; DutyNoteEnsureI <= bodyCount ; DutyNoteEnsureI++ ) { print DutyNoteEnsureBody[DutyNoteEnsureI] ; }
}
