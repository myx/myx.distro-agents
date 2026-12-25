#!/usr/bin/env awk
## Takes the lines a run of the terminal stub printed for the items of a menu at three steps. Prints how many items changed their text, then how many changed their look at each of the two moves.
/^m[012]\.item\./ { split($0, kvList, "=") ; split(kvList[1], keyList, ".") ; valueText = kvList[2] ; sub(/@[0-9,]*$/, "", valueText) ; looksText = kvList[2] ; sub(/^.*@/, "", looksText)
	if ( ( keyList[3] in seenMap ) && seenMap[keyList[3]] != valueText ) { movedCount++ ; } ; seenMap[keyList[3]] = valueText ; lookMap[substr(keyList[1], 2) + 0, keyList[3]] = looksText ; itemSet[keyList[3]] = 1 ; }
END { outText = movedCount + 0 ; for ( stepIndex = 1 ; stepIndex <= 2 ; stepIndex++ ) { changedCount = 0 ; for ( itemKey in itemSet ) { if ( lookMap[stepIndex, itemKey] != lookMap[stepIndex - 1, itemKey] ) { changedCount++ ; } ; } ; outText = outText " " changedCount ; } ; print outText ; }
