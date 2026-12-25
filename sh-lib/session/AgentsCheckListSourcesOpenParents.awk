## Takes the marks file, then the list (after AgentsCheckListItemText.awk and AgentsCheckListMarkLoad.awk); gives each open item, pending or in progress, that a parent set, as the list holds it.
/^- \[[ ~]\] / { textValue = itemText( $0 ) ; if ( ( textValue in markOf ) && markOf[textValue] == "parent" ) { print $0 ; } ; }
