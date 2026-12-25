## Takes the board's items (board/<state>/<item>.md) and -v activeStates (the open states, spaces apart); gives the rows of AgentsToolsBoardDependenciesFindings:
## FIX, CYCLE, FIRST, WAITING, OUTSIDE, UNLINKED, INDEPENDENT and PRIORITY, each TAB-separated. The edges are the `blocks:` and `blocked-by:` frontmatter keys.
function trimText(textValue) { sub(/^[ \t]+/, "", textValue) ; sub(/[ \t]+$/, "", textValue) ; return textValue ; }
function bareName(textValue) { textValue = trimText(textValue) ; sub(/\.md$/, "", textValue) ; return textValue ; }
function hasItem(listText, oneName,   partCount, partList, partAt) { partCount = split(listText, partList, ",") ; for (partAt = 1 ; partAt <= partCount ; partAt++) if (bareName(partList[partAt]) == oneName) return 1 ; return 0 ; }
function addTo(listText, oneName) { return (listText == "" ? oneName : listText "," oneName) ; }
## An item’s own score, by the grooming formula: Profit / (Cost + Time + Dependencies); 0 where it has none.
function ownScore(scoreItem,   scoreBase) { if (!(scoreItem in riceProfit)) return 0 ; scoreBase = riceCost[scoreItem] + riceTime[scoreItem] + riceDeps[scoreItem] ; return scoreBase > 0 ? riceProfit[scoreItem] / scoreBase : 0 ; }
function visitNode(nodeName, pathText,   partCount, partList, partAt, nextName, cycleText, pathCount, pathParts, pathAt) {
	visitColor[nodeName] = 1
	partCount = split(blocksList[nodeName], partList, ",")
	for (partAt = 1 ; partAt <= partCount ; partAt++) {
		nextName = bareName(partList[partAt])
		if (nextName == "" || !(nextName in itemState)) continue
		if (visitColor[nextName] == 1) {
			pathCount = split(pathText, pathParts, " ")
			cycleText = ""
			for (pathAt = 1 ; pathAt <= pathCount ; pathAt++) if (pathParts[pathAt] == nextName || cycleText != "") cycleText = (cycleText == "" ? pathParts[pathAt] : cycleText " -> " pathParts[pathAt])
			cycleText = cycleText " -> " nextName
			if (!(cycleText in seenCycle)) { seenCycle[cycleText] = 1 ; print "CYCLE\t" cycleText ; }
		} else if (visitColor[nextName] == 0) visitNode(nextName, pathText " " nextName)
	}
	visitColor[nodeName] = 2
}
BEGIN { activeCount = split(activeStates, activeList, " ") ; for (partAt = 1 ; partAt <= activeCount ; partAt++) isActive[activeList[partAt]] = 1 ; }
FNR == 1 {
	inFront = ($0 == "---")
	partCount = split(FILENAME, fileParts, "/") ; fileItem = fileParts[partCount] ; sub(/\.md$/, "", fileItem) ; fileState = fileParts[partCount - 1]
	itemState[fileItem] = fileState ; blocksList[fileItem] = "" ; blockedByList[fileItem] = ""
	next
}
inFront && $0 == "---" { inFront = 0 ; next ; }
inFront && index($0, "blocks: ") == 1 { blocksList[fileItem] = trimText(substr($0, 9)) ; }
inFront && index($0, "blocked-by: ") == 1 { blockedByList[fileItem] = trimText(substr($0, 13)) ; }
inFront && index($0, "rice-profit: ") == 1 { riceProfit[fileItem] = substr($0, 14) + 0 ; }
inFront && index($0, "rice-cost: ") == 1 { riceCost[fileItem] = substr($0, 12) + 0 ; }
inFront && index($0, "rice-time: ") == 1 { riceTime[fileItem] = substr($0, 12) + 0 ; }
inFront && index($0, "rice-dependencies: ") == 1 { riceDeps[fileItem] = substr($0, 20) + 0 ; }
END {
	for (itemA in itemState) {
		if (!(itemState[itemA] in isActive)) continue
		partCount = split(blocksList[itemA], partList, ",")
		for (partAt = 1 ; partAt <= partCount ; partAt++) {
			itemB = bareName(partList[partAt]) ; if (itemB == "" || !(itemB in itemState) || itemB == itemA) continue
			if (!hasItem(blockedByList[itemB], itemA)) { blockedByList[itemB] = addTo(blockedByList[itemB], itemA) ; touchedSet[itemB SUBSEP "blocked-by"] = 1 ; }
		}
	}
	for (itemB in itemState) {
		if (!(itemState[itemB] in isActive)) continue
		partCount = split(blockedByList[itemB], partList, ",")
		for (partAt = 1 ; partAt <= partCount ; partAt++) {
			itemA = bareName(partList[partAt]) ; if (itemA == "" || !(itemA in itemState) || itemA == itemB) continue
			if (!hasItem(blocksList[itemA], itemB)) blocksList[itemA] = addTo(blocksList[itemA], itemB)
		}
	}
	for (touchedKey in touchedSet) {
		split(touchedKey, keyParts, SUBSEP) ; touchedItem = keyParts[1] ; touchedField = keyParts[2]
		if (!(itemState[touchedItem] in isActive)) continue
		print "FIX\t" itemState[touchedItem] "\t" touchedItem "\t" touchedField "\t" blockedByList[touchedItem]
	}
	for (itemA in itemState) if (visitColor[itemA] == 0 && (itemState[itemA] in isActive)) visitNode(itemA, itemA)
	independentCount = 0
	for (itemA in itemState) {
		if (!(itemState[itemA] in isActive)) continue
		if (blocksList[itemA] == "" && blockedByList[itemA] == "") { if (itemState[itemA] == "blocked") print "UNLINKED\t" itemA ; else independentCount++ ; continue ; }
		liveBlockers = ""
		partCount = split(blockedByList[itemA], partList, ",")
		for (partAt = 1 ; partAt <= partCount ; partAt++) { blockerName = bareName(partList[partAt]) ; if (blockerName != "" && (blockerName in itemState) && (itemState[blockerName] in isActive)) liveBlockers = addTo(liveBlockers, blockerName) ; }
		if (liveBlockers != "") print "WAITING\t" itemA "\t" liveBlockers
		else {
			if (blocksList[itemA] != "") print "FIRST\t" itemA
			if (itemState[itemA] == "blocked") print "OUTSIDE\t" itemA
		}
	}
	print "INDEPENDENT\t" independentCount
	## One walk for each gating item over what it gates; the seen set keeps an item reached twice, or a cycle, to one count.
	for (itemA in itemState) {
		if (!(itemState[itemA] in isActive) || blocksList[itemA] == "") continue
		split("", gateSeen) ; gateSeen[itemA] = 1 ; gateSum = 0 ; gateCount = 0 ; stackTop = 0 ; gateStack[++stackTop] = itemA
		while (stackTop > 0) {
			gateNode = gateStack[stackTop--]
			partCount = split(blocksList[gateNode], partList, ",")
			for (partAt = 1 ; partAt <= partCount ; partAt++) {
				itemB = bareName(partList[partAt]) ; if (itemB == "" || !(itemB in itemState) || !(itemState[itemB] in isActive) || (itemB in gateSeen)) continue
				gateSeen[itemB] = 1 ; gateCount++ ; gateSum += ownScore(itemB) ; gateStack[++stackTop] = itemB
			}
		}
		if (gateCount > 0 && ownScore(itemA) + gateSum > 0) printf "PRIORITY\t%s\t%.2f\t%s\t%d\n", itemA, ownScore(itemA) + gateSum, ((itemA in riceProfit) ? sprintf("%.2f", ownScore(itemA)) : "none"), gateCount
	}
}
