## Takes a list (after AgentsCheckListItemText.awk), with the marks of its items, a line each, in CHECKLIST_MARKS, the step names of the routine now in force in CHECKLIST_STEPS, and the files to write in
## CHECKLIST_LIST_OUT and CHECKLIST_MARKS_OUT; writes the list with the `step` items dropped and each step not already stated added first, and its marks, and gives `<dropped> <added> <kept>`.
{
	if ( $0 ~ /^- \[[ x~-]\] / ) { itemNo++ ; itemLine[itemNo] = $0 ; itemSay[itemNo] = itemText( $0 ) ; next ; }
	otherLine[++otherNo] = $0
}
END {
	markCount = split( ENVIRON["CHECKLIST_MARKS"], markLine, "\n" )
	for ( rowAt = 1 ; rowAt <= itemNo ; rowAt++ ) { itemMark[rowAt] = ( rowAt <= markCount && markLine[rowAt] != "" ) ? markLine[rowAt] : "own" ; }
	for ( rowAt = 1 ; rowAt <= itemNo ; rowAt++ ) { if ( itemMark[rowAt] != "step" ) { keptSet[itemSay[rowAt]] = 1 ; keptCount++ ; } ; }
	stepCount = split( ENVIRON["CHECKLIST_STEPS"], stepLine, "\n" )
	stepOut = "" ; markOut = ""
	for ( rowAt = 1 ; rowAt <= stepCount ; rowAt++ ) {
		if ( stepLine[rowAt] == "" || ( stepLine[rowAt] in keptSet ) || ( stepLine[rowAt] in addedSet ) ) { continue ; }
		addedSet[stepLine[rowAt]] = 1 ; addedCount++
		stepOut = stepOut "- [ ] " stepLine[rowAt] "\n"
		markOut = markOut "step\t" stepLine[rowAt] "\n"
	}
	for ( rowAt = 1 ; rowAt <= otherNo ; rowAt++ ) { bodyOut = bodyOut otherLine[rowAt] "\n" ; }
	for ( rowAt = 1 ; rowAt <= itemNo ; rowAt++ ) {
		if ( itemMark[rowAt] == "step" ) { droppedCount++ ; continue ; }
		bodyOut = bodyOut itemLine[rowAt] "\n"
		markOut = markOut itemMark[rowAt] "\t" itemSay[rowAt] "\n"
	}
	printf "%s", stepOut bodyOut > ENVIRON["CHECKLIST_LIST_OUT"]
	printf "%s", markOut > ENVIRON["CHECKLIST_MARKS_OUT"]
	printf "%d %d %d\n", droppedCount, addedCount, keptCount
}
