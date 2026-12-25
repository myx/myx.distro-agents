## Takes the marks file, then the list (after AgentsCheckListItemText.awk and AgentsCheckListMarkLoad.awk); gives the mark of each item, a line each, `own` for an item no mark names.
/^- \[[ x~-]\] / { textValue = itemText( $0 ) ; print ( textValue in markOf ? markOf[textValue] : "own" ) ; }
