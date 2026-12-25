## Takes one epic file, -v cmdText, and ENVIRON["EPIC_ID"], ENVIRON["EPIC_FILE"] and ENVIRON["PLACE_OP"]; gives `heading <first> <last>` where a heading bears the id, else
## `item <first> <last>` where the one numbered item of the feature in force bears it, the span of lines it owns. A heading wins where a list item carries the same
## id, and stderr names both places. Ends at 1 with a sentence on stderr where the id stands nowhere or more than once.
function headingName(textIn,   restText) { restText = textIn ; sub( /^#+ /, "", restText ) ; sub( /[ \t].*$/, "", restText ) ; return restText ; }
function idShaped(textIn) { return textIn ~ /^S[0-9]+(\.[0-9]+)?$/ ; }
function faultReport(textIn) { printf "⛔ ERROR: %s %s: %s in %s\n", cmdText, ENVIRON["PLACE_OP"], textIn, ENVIRON["EPIC_FILE"] > "/dev/stderr" ; exit 1 ; }
BEGIN {
	idText = ENVIRON["EPIC_ID"] ; dotAt = 0 ;
	for (atIndex = length( idText ) ; atIndex > 0 ; atIndex--) if ( substr( idText, atIndex, 1 ) == "." ) { dotAt = atIndex ; break ; }
	featureText = ( dotAt ? substr( idText, 1, dotAt - 1 ) : idText ) ;
	itemText = ( dotAt ? substr( idText, dotAt + 1 ) : "" ) ;
	fencedFlag = 0 ; spaceText = "" ; spaceLevel = 0 ; headCount = 0 ; headFirst = 0 ; headLast = 0 ; headLevel = 0 ;
	itemTotal = 0 ; itemFirst = 0 ; itemLast = 0 ; itemOpen = 0 ;
}
{
	if ( index( $0, "```" ) == 1 ) { fencedFlag = ! fencedFlag ; next ; }
	if ( fencedFlag ) { next ; }
	if ( itemOpen && $0 ~ /^[ \t]/ ) { itemLast = FNR ; next ; }
	itemOpen = 0
	if ( match( $0, /^#+ / ) ) {
		levelNumber = RLENGTH - 1 ; nameText = headingName( $0 ) ;
		if ( headFirst > 0 && headLast == 0 && levelNumber <= headLevel ) { headLast = FNR - 1 ; }
		if ( idShaped( nameText ) ) { spaceText = nameText ; spaceLevel = levelNumber ; }
		else if ( spaceText != "" && levelNumber <= spaceLevel ) { spaceText = "" ; }
		if ( nameText == idText ) { if ( headFirst == 0 ) { headFirst = FNR ; headLevel = levelNumber ; } ; headCount++ ; }
		next
	}
	if ( itemText != "" && spaceText == featureText && $0 ~ ( "^" itemText "[.][ \t]" ) ) { itemTotal++ ; itemFirst = FNR ; itemLast = FNR ; itemOpen = 1 ; }
}
END {
	if ( headCount > 1 ) faultReport( ( itemText == "" ? "feature " : "item " ) idText " must stand exactly once" )
	if ( headFirst > 0 ) {
		if ( headLast == 0 ) headLast = FNR
		if ( itemTotal > 0 ) printf "⚠️ WARNING: %s %s: %s stands as a heading at line %d and as item %s of %s at line %d -- the heading is the one used\n", cmdText, ENVIRON["PLACE_OP"], idText, headFirst, itemText, featureText, itemFirst > "/dev/stderr"
		printf "heading %d %d\n", headFirst, headLast ; exit 0
	}
	if ( itemTotal == 1 ) { printf "item %d %d\n", itemFirst, itemLast ; exit 0 ; }
	faultReport( ( itemText == "" ? "feature " : "item " ) idText " must stand exactly once" )
}
