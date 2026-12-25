## Takes the marks file, then the list (after AgentsCheckListItemText.awk and AgentsCheckListMarkLoad.awk); gives the list with the source of each item that is not `own` shown after it, ` [step]` and the like.
{ if ( $0 ~ /^- \[[ x~-]\] / ) { textValue = itemText( $0 ) ; if ( ( textValue in markOf ) && markOf[textValue] != "own" ) { print $0 " [" markOf[textValue] "]" ; next ; } ; } ; print ; }
