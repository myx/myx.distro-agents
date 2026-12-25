#!/usr/bin/env awk
## Takes the lines a run of the terminal stub printed for every dialog and every Tab. Prints one line that counts the dialogs, the steps with the keys on a button, the looks of the keys, the other buttons in that look, the buttons that moved, the defaults unmarked and the other buttons marked.
/^d[0-9]+\.[0-9]+\.button\./ { split($0, kvList, "=") ; split(kvList[1], keyList, ".") ; tagName = keyList[1] "." keyList[2] ; valueText = kvList[2] ; sub(/@[0-9,]*$/, "", valueText) ; looksValue = kvList[2] ; sub(/^.*@/, "", looksValue)
	buttonMap[tagName, keyList[4]] = looksValue ; buttonList[tagName] = buttonList[tagName] " " keyList[4] ; dialogSet[keyList[1]] = 1
	if ( ( keyList[1], keyList[4] ) in textMap && textMap[keyList[1], keyList[4]] != valueText ) { movedCount++ ; } ; textMap[keyList[1], keyList[4]] = valueText
	if ( valueText ~ /»/ ) { markMap[tagName]++ ; } ; taggedSet[tagName] = 1 ; }
/^d[0-9]+\.[0-9]+\.focus=/ { split($0, kvList, "=") ; split(kvList[1], keyList, ".") ; focusMap[keyList[1] "." keyList[2]] = kvList[2] ; }
END {
	for ( tagName in taggedSet ) { if ( markMap[tagName] + 0 == 0 ) { unmarkedCount++ ; } ; if ( markMap[tagName] + 0 > 1 ) { markedCount++ ; } ; }
	for ( tagName in buttonList ) { if ( focusMap[tagName] != "None" ) { focusedSet[buttonMap[tagName, focusMap[tagName]]] = 1 ; split(tagName, partList, ".") ; reachedSet[partList[1]] = 1 ; } ; }
	for ( tagName in buttonList ) { listCount = split(buttonList[tagName], itemList, " ") ; for ( listIndex = 1 ; listIndex <= listCount ; listIndex++ ) { if ( itemList[listIndex] != focusMap[tagName] && ( buttonMap[tagName, itemList[listIndex]] in focusedSet ) ) { lookalikeCount++ ; } ; } ; }
	looksValue = 0 ; for ( oneKey in focusedSet ) { looksValue++ ; }
	dialogCount = 0 ; for ( oneKey in dialogSet ) { dialogCount++ ; } ; stepCount = 0 ; for ( oneKey in reachedSet ) { stepCount++ ; }
	print dialogCount " dialogs, " stepCount " with the keys on a button at a step, " looksValue " look of the keys, " ( lookalikeCount + 0 ) " other buttons in it, " ( movedCount + 0 ) " moved, " ( unmarkedCount + 0 ) " defaults unmarked, " ( markedCount + 0 ) " others marked" ; }
