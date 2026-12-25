## Reads the marks file of a list (the file named by the environment CHECKLIST_STORE, `<mark> TAB <item text>` a line) into markOf, by item text. Run it after AgentsCheckListItemText.awk and before the rule that reads the list.
FILENAME == ENVIRON["CHECKLIST_STORE"] { tabAt = index( $0, "\t" ) ; if ( tabAt > 1 ) { markOf[substr( $0, tabAt + 1 )] = substr( $0, 1, tabAt - 1 ) ; } ; next ; }
