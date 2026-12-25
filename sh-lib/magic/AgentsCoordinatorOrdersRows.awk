#!/usr/bin/env awk

# Takes -v headingText and the coordinator's state note. Gives `<id><TAB><set><TAB><expires-at><TAB><text>` for each order line (`- <id> | set <when> | expires-at: <when> | <text>`) under the heading headingText.
$0 == headingText { onSection = 1 ; next ; }
onSection && /^# / { onSection = 0 ; }
onSection && /^- / {
	itemLine = substr( $0, 3 ) ; partCount = split( itemLine, partList, " \\| " ) ;
	if ( partCount < 4 ) { next ; }
	orderText = partList[4] ; for ( partIndex = 5 ; partIndex <= partCount ; partIndex++ ) { orderText = orderText " | " partList[partIndex] ; } ;
	setText = partList[2] ; sub( /^set /, "", setText ) ; expiresText = partList[3] ; sub( /^expires-at: /, "", expiresText ) ;
	printf "%s\t%s\t%s\t%s\n", partList[1], setText, expiresText, orderText ;
}
