## Takes a list (after AgentsCheckListItemText.awk), with the marks of its items, a line each, in CHECKLIST_MARKS and the item lines of a whole-list write in CHECKLIST_NEW;
## gives each open item, pending or in progress, that a parent set and the write does not state again, as the list holds it.
BEGIN {
	newCount = split( ENVIRON["CHECKLIST_NEW"], newLine, "\n" )
	for ( atIndex = 1 ; atIndex <= newCount ; atIndex++ ) { if ( newLine[atIndex] != "" ) { heldSet[itemText( "- [ ] " newLine[atIndex] )] = 1 ; } ; }
	markCount = split( ENVIRON["CHECKLIST_MARKS"], markLine, "\n" )
}
/^- \[[ x~-]\] / {
	itemNo++
	textValue = itemText( $0 )
	markName = ( itemNo <= markCount && markLine[itemNo] != "" ) ? markLine[itemNo] : "own"
	if ( $0 !~ /^- \[[ ~]\] / || markName != "parent" ) { next ; }
	if ( ! ( textValue in heldSet ) ) { print $0 ; }
}
