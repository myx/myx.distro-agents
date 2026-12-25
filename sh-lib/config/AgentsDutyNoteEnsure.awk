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
		for ( lineAt = 2 ; lineAt <= lineCount ; lineAt++ ) {
			if ( allLine[lineAt] == "---" ) { frontEnd = lineAt ; break ; }
		}
	}
	itemCount = 0 ; inFence = 0 ; inSection = 0 ;
	for ( lineAt = frontEnd + 1 ; lineAt <= lineCount ; lineAt++ ) {
		textLine = allLine[lineAt] ;
		if ( textLine ~ /^```/ ) { inFence = ! inFence ; }
		else if ( ! inFence && textLine ~ /^# / ) {
			if ( textLine == headingLine ) {
				if ( ! inSection ) { itemCount++ ; itemCut[itemCount] = 1 ; itemLine[itemCount] = "" ; }
				inSection = 1 ;
				continue ;
			}
			inSection = 0 ;
		}
		if ( inSection ) { continue ; }
		itemCount++ ; itemCut[itemCount] = 0 ; itemLine[itemCount] = textLine ;
	}
	bodyCount = 0 ; cutPending = 0 ;
	for ( lineAt = 1 ; lineAt <= itemCount ; lineAt++ ) {
		if ( itemCut[lineAt] ) {
			cutPending = 1 ;
			while ( bodyCount > 0 && bodyLine[bodyCount] == "" ) { bodyCount-- ; }
			continue ;
		}
		if ( itemLine[lineAt] == "" ) {
			if ( cutPending || bodyCount == 0 ) { continue ; }
			bodyCount++ ; bodyLine[bodyCount] = "" ;
			continue ;
		}
		if ( cutPending ) {
			cutPending = 0 ;
			if ( bodyCount > 0 ) { bodyCount++ ; bodyLine[bodyCount] = "" ; }
		}
		bodyCount++ ; bodyLine[bodyCount] = itemLine[lineAt] ;
	}
	for ( lineAt = 1 ; lineAt <= frontEnd ; lineAt++ ) { print allLine[lineAt] ; }
	if ( frontEnd > 0 ) { print "" ; }
	secCount = split( sectionText, secLine, "\n" ) ;
	for ( lineAt = 1 ; lineAt <= secCount ; lineAt++ ) { print secLine[lineAt] ; }
	if ( bodyCount > 0 ) { print "" ; }
	for ( lineAt = 1 ; lineAt <= bodyCount ; lineAt++ ) { print bodyLine[lineAt] ; }
}
