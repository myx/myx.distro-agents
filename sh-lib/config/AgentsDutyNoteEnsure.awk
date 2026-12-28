#!/usr/bin/env awk
# Rewrites one file (ARGV[1]) so it holds exactly one `# Magic-Team duty note` section, first in the
# file, holding the section text in STR_DUTY_NOTE, read from the environment. A section that holds that
# text ends where the text ends. Any other runs to the next heading of any level; where none follows, it takes only
# as many paragraphs as that text holds, so a file's own lines are never cut to its end. Every line outside a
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
	# the note's paragraphs, the heading line left out: what a standing section may take with it
	secCount = split( sectionText, secLine, "\n" ) ;
	noteBlocks = 0 ;
	for ( lineAt = 2 ; lineAt <= secCount ; lineAt++ ) {
		if ( secLine[lineAt] != "" && ( lineAt == 2 || secLine[lineAt - 1] == "" ) ) { noteBlocks++ ; }
	}
	itemCount = 0 ; inFence = 0 ; inSection = 0 ;
	lastHeadingAt = 0 ; lookFence = 0 ;
	for ( lineAt = frontEnd + 1 ; lineAt <= lineCount ; lineAt++ ) {
		if ( allLine[lineAt] ~ /^```/ ) { lookFence = ! lookFence ; }
		else if ( ! lookFence && allLine[lineAt] ~ /^# / ) { lastHeadingAt = lineAt ; }
	}
	for ( lineAt = frontEnd + 1 ; lineAt <= lineCount ; lineAt++ ) {
		textLine = allLine[lineAt] ;
		if ( textLine ~ /^```/ ) { inFence = ! inFence ; if ( bounded ) { inSection = 0 ; } }
		else if ( ! inFence && textLine ~ /^# / ) {
			if ( textLine == headingLine ) {
				if ( ! inSection ) { itemCount++ ; itemCut[itemCount] = 1 ; itemLine[itemCount] = "" ; }
				for ( sameAt = 1 ; sameAt <= secCount && allLine[lineAt + sameAt - 1] == secLine[sameAt] ; sameAt++ ) { }
				if ( sameAt > secCount ) { lineAt += secCount - 1 ; inSection = 0 ; continue ; }
				inSection = 1 ; bounded = ( lineAt >= lastHeadingAt ) ; blocksLeft = noteBlocks ; inBlock = 0 ;
				continue ;
			}
			inSection = 0 ;
		}
		# a sub-heading is the file's own: the note holds none
		if ( inSection && ! inFence && textLine ~ /^##+ / ) { inSection = 0 ; }
		if ( inSection && ! bounded ) { continue ; }
		if ( inSection ) {
			if ( textLine != "" ) { inBlock = 1 ; continue ; }
			if ( inBlock ) { inBlock = 0 ; blocksLeft-- ; }
			if ( blocksLeft > 0 ) { continue ; }
			inSection = 0 ;
		}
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
	for ( lineAt = 1 ; lineAt <= secCount ; lineAt++ ) { print secLine[lineAt] ; }
	if ( bodyCount > 0 ) { print "" ; }
	for ( lineAt = 1 ; lineAt <= bodyCount ; lineAt++ ) { print bodyLine[lineAt] ; }
}
