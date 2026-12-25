## Takes the marks file (the environment CHECKLIST_STORE), then the list (after AgentsCheckListItemText.awk), with the step names in CHECKLIST_STEPS, the lines a parent just added in CHECKLIST_ADDED and
## the return instruction in CHECKLIST_RETURN; gives the marks as the list now stands: the held mark of each item still present, then for each other item `return`, `handback`, `step`, `parent` or `own`.
FILENAME == ENVIRON["CHECKLIST_STORE"] { tabAt = index( $0, "\t" ) ; if ( tabAt > 1 ) { heldLine[++heldCount] = $0 ; heldText[heldCount] = substr( $0, tabAt + 1 ) ; } ; next ; }
/^- \[[ x~-]\] / { itemNo++ ; itemLine[itemNo] = itemText( $0 ) ; }
END {
	for ( rowAt = 1 ; rowAt <= itemNo ; rowAt++ ) { presentSet[itemLine[rowAt]] = 1 ; }
	for ( rowAt = 1 ; rowAt <= heldCount ; rowAt++ ) { if ( heldText[rowAt] in presentSet ) { print heldLine[rowAt] ; markedSet[heldText[rowAt]] = 1 ; } ; }
	for ( rowAt = 1 ; rowAt <= itemNo ; rowAt++ ) {
		if ( itemLine[rowAt] in markedSet ) { continue ; }
		if ( ENVIRON["CHECKLIST_RETURN"] != "" && itemLine[rowAt] == ENVIRON["CHECKLIST_RETURN"] ) { print "return\t" itemLine[rowAt] ; continue ; }
		if ( tolower( itemLine[rowAt] ) ~ /hand ?back/ ) { print "handback\t" itemLine[rowAt] ; continue ; }
		if ( index( "\n" ENVIRON["CHECKLIST_STEPS"] "\n", "\n" itemLine[rowAt] "\n" ) ) { print "step\t" itemLine[rowAt] ; continue ; }
		if ( index( "\n" ENVIRON["CHECKLIST_ADDED"] "\n", "\n" itemLine[rowAt] "\n" ) ) { print "parent\t" itemLine[rowAt] ; continue ; }
		print "own\t" itemLine[rowAt] ;
	}
}
