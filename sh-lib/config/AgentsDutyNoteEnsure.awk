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
		for ( i = 2 ; i <= lineCount ; i++ ) {
			if ( allLine[i] == "---" ) { frontEnd = i ; break ; }
		}
	}
	itemCount = 0 ; inFence = 0 ; inSection = 0 ;
	for ( i = frontEnd + 1 ; i <= lineCount ; i++ ) {
		line = allLine[i] ;
		if ( line ~ /^```/ ) { inFence = ! inFence ; }
		else if ( ! inFence && line ~ /^# / ) {
			if ( line == headingLine ) {
				if ( ! inSection ) { itemCount++ ; itemCut[itemCount] = 1 ; itemLine[itemCount] = "" ; }
				inSection = 1 ;
				continue ;
			}
			inSection = 0 ;
		}
		if ( inSection ) { continue ; }
		itemCount++ ; itemCut[itemCount] = 0 ; itemLine[itemCount] = line ;
	}
	bodyCount = 0 ; cutPending = 0 ;
	for ( i = 1 ; i <= itemCount ; i++ ) {
		if ( itemCut[i] ) {
			cutPending = 1 ;
			while ( bodyCount > 0 && body[bodyCount] == "" ) { bodyCount-- ; }
			continue ;
		}
		if ( itemLine[i] == "" ) {
			if ( cutPending || bodyCount == 0 ) { continue ; }
			bodyCount++ ; body[bodyCount] = "" ;
			continue ;
		}
		if ( cutPending ) {
			cutPending = 0 ;
			if ( bodyCount > 0 ) { bodyCount++ ; body[bodyCount] = "" ; }
		}
		bodyCount++ ; body[bodyCount] = itemLine[i] ;
	}
	for ( i = 1 ; i <= frontEnd ; i++ ) { print allLine[i] ; }
	if ( frontEnd > 0 ) { print "" ; }
	secCount = split( sectionText, secLine, "\n" ) ;
	for ( i = 1 ; i <= secCount ; i++ ) { print secLine[i] ; }
	if ( bodyCount > 0 ) { print "" ; }
	for ( i = 1 ; i <= bodyCount ; i++ ) { print body[i] ; }
}
