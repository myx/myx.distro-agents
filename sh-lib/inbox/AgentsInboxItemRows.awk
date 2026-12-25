#!/usr/bin/env awk

# Takes -v stateName, -v wantText (lower case, may be empty) and inbox item files. Gives a row an item, `<state> <item> <type> <from> <date> <title>` TAB-separated, `-` for an empty field; where wantText is set, only the items whose name or title holds it.
function emitRow() {
	if ( itemName == "" ) { return ; } ;
	rowLine = stateName "\t" itemName "\t" ( itemType != "" ? itemType : "-" ) "\t" ( fromName != "" ? fromName : "-" ) "\t" ( dateText != "" ? dateText : "-" ) "\t" ( titleText != "" ? titleText : "-" ) ;
	if ( wantText == "" || index( tolower( itemName "\t" titleText ), wantText ) ) { print rowLine ; } ;
}
FNR == 1 { emitRow() ; itemName = FILENAME ; sub( /.*\//, "", itemName ) ; itemType = "" ; fromName = "" ; dateText = "" ; titleText = "" ; headerCount = 0 ; }
/^---$/ { headerCount++ ; next ; }
headerCount == 1 && /^type: / { itemType = substr( $0, 7 ) ; }
headerCount == 1 && /^from: / { fromName = substr( $0, 7 ) ; }
headerCount == 1 && /^date: / { dateText = substr( $0, 7, 16 ) ; }
headerCount >= 2 && titleText == "" && /^# / { titleText = substr( $0, 3 ) ; }
END { emitRow() ; }
