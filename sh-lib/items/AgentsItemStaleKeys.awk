#!/usr/bin/env awk

# Takes an item or note. Gives `<state><TAB><recheck-date><TAB><session-id>`, each from the first line of that key in the file, empty where it has none.
/^state: / && ! seenState { itemState = substr( $0, 8 ) ; seenState = 1 ; }
/^recheck-date: / && ! seenRecheck { itemRecheck = substr( $0, 15 ) ; seenRecheck = 1 ; }
/^session-id: / && ! seenSession { itemSession = substr( $0, 13 ) ; seenSession = 1 ; }
END { printf "%s\t%s\t%s\n", itemState, itemRecheck, itemSession ; }
