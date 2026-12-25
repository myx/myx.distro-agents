# AgentsTeamDataMergeSettle.awk -- the text of `git merge-file -p -L ours -L base -L theirs` on stdin, its conflict blocks resolved in place, no marker left.
# ours is the local side, theirs is origin. A block whose every non-blank line starts with a timestamp is a block of line records (logs, registries): the
# file is then a file of line records, and its timestamped lines are each kept once, in time order, between the lines before the first of them (a header)
# and the lines after the last. A block in the header of a document (between its first two --- lines) is settled by key: a key both sides changed ends
# with ONE line, the value of the side whose own change stamp (-v oursStamp, -v theirsStamp) is later, origin's where neither has one or they are equal;
# a key only one side holds is kept. Any other block is a document's body: origin's lines, then the lines of the local side that origin's do not hold, so
# both versions stand in the one file and none is lost.
function isStampedLine(lineText) { return lineText ~ /^(- )?[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][T ][0-9][0-9]:[0-9][0-9]/ ; }
function putLine(lineText) { outLine[++outCount] = lineText ; }
function isKey(lineText) { return lineText ~ /^[A-Za-z0-9_.-]+:/ ; }
function keyOf(lineText,   keyName) { keyName = lineText; sub(/:.*/, "", keyName); return keyName ; }
function parseSide(sideLines, lineCount, keyText, keyOrder,   lineAt, keyName, keyCount) {
	keyCount = 0; keyName = ""
	for (lineAt = 1; lineAt <= lineCount; lineAt++) {
		if (isKey(sideLines[lineAt])) { keyName = keyOf(sideLines[lineAt]); if (!(keyName in keyText)) { keyOrder[++keyCount] = keyName; keyText[keyName] = sideLines[lineAt] ; } else keyText[keyName] = keyText[keyName] "\n" sideLines[lineAt] ; }
		else if (keyName != "") keyText[keyName] = keyText[keyName] "\n" sideLines[lineAt]
		else { keyOrder[++keyCount] = "#" lineAt; keyText["#" lineAt] = sideLines[lineAt] ; }
	}
	return keyCount
}
function settleHeader(   lineAt, theirsKeyCount, oursKeyCount, keyName, pickOurs) {
	delete theirsText; delete oursText; delete theirsOrder; delete oursOrder
	theirsKeyCount = parseSide(theirsLine, theirsCount, theirsText, theirsOrder)
	oursKeyCount = parseSide(oursLine, oursCount, oursText, oursOrder)
	pickOurs = (oursStamp != "" && oursStamp > theirsStamp)
	for (lineAt = 1; lineAt <= theirsKeyCount; lineAt++) {
		keyName = theirsOrder[lineAt]
		if ((keyName in oursText) && oursText[keyName] != theirsText[keyName] && pickOurs) putLine(oursText[keyName]); else putLine(theirsText[keyName])
	}
	for (lineAt = 1; lineAt <= oursKeyCount; lineAt++) { keyName = oursOrder[lineAt]; if (!(keyName in theirsText)) putLine(oursText[keyName]) ; }
}
function flushBlock(   lineAt, allStamped, hasRule) {
	hasRule = 0
	for (lineAt = 1; lineAt <= oursCount; lineAt++) if (oursLine[lineAt] == "---") hasRule = 1
	for (lineAt = 1; lineAt <= theirsCount; lineAt++) if (theirsLine[lineAt] == "---") hasRule = 1
	if (blockFm && !hasRule && (oursCount + theirsCount) > 0) { settleHeader(); oursCount = 0; theirsCount = 0; return ; }
	if (blockFm && hasRule) fmOpen = 0
	allStamped = 1
	for (lineAt = 1; lineAt <= oursCount; lineAt++) if (oursLine[lineAt] != "" && !isStampedLine(oursLine[lineAt])) allStamped = 0
	for (lineAt = 1; lineAt <= theirsCount; lineAt++) if (theirsLine[lineAt] != "" && !isStampedLine(theirsLine[lineAt])) allStamped = 0
	if (allStamped && (oursCount + theirsCount) > 0) {
		recordFile = 1
		for (lineAt = 1; lineAt <= theirsCount; lineAt++) putLine(theirsLine[lineAt])
		for (lineAt = 1; lineAt <= oursCount; lineAt++) putLine(oursLine[lineAt])
	} else {
		for (lineAt = 1; lineAt <= theirsCount; lineAt++) { putLine(theirsLine[lineAt]); heldLine[theirsLine[lineAt]] = 1 ; }
		for (lineAt = 1; lineAt <= oursCount; lineAt++) if (!(oursLine[lineAt] in heldLine) || oursLine[lineAt] == "") putLine(oursLine[lineAt])
		delete heldLine
	}
	oursCount = 0; theirsCount = 0
}
function finishOutput(   lineAt, firstAt, lastAt, recordTotal, passAt, swapText) {
	if (!recordFile) { for (lineAt = 1; lineAt <= outCount; lineAt++) print outLine[lineAt]; return ; }
	firstAt = 0; lastAt = 0
	for (lineAt = 1; lineAt <= outCount; lineAt++) if (isStampedLine(outLine[lineAt])) { if (!firstAt) firstAt = lineAt; lastAt = lineAt ; }
	for (lineAt = 1; lineAt < firstAt; lineAt++) print outLine[lineAt]
	recordTotal = 0
	for (lineAt = firstAt; lineAt <= lastAt; lineAt++) if (isStampedLine(outLine[lineAt]) && !(outLine[lineAt] in seenLine)) { seenLine[outLine[lineAt]] = 1; recordList[++recordTotal] = outLine[lineAt] ; }
	for (passAt = 1; passAt < recordTotal; passAt++) for (lineAt = 1; lineAt <= recordTotal - passAt; lineAt++) if (recordList[lineAt] > recordList[lineAt + 1]) { swapText = recordList[lineAt]; recordList[lineAt] = recordList[lineAt + 1]; recordList[lineAt + 1] = swapText ; }
	for (lineAt = 1; lineAt <= recordTotal; lineAt++) print recordList[lineAt]
	for (lineAt = firstAt; lineAt <= lastAt; lineAt++) if (!isStampedLine(outLine[lineAt]) && outLine[lineAt] != "") print outLine[lineAt]
	for (lineAt = lastAt + 1; lineAt <= outCount; lineAt++) print outLine[lineAt]
}
/^<<<<<<< ours$/ && blockState == 0 { blockState = 1; oursCount = 0; theirsCount = 0; blockFm = (fmOpen == 1); next ; }
/^\|\|\|\|\|\|\| / && blockState == 1 { blockState = 3; next ; }
/^=======$/ && (blockState == 1 || blockState == 3) { blockState = 2; next ; }
/^>>>>>>> theirs$/ && blockState == 2 { flushBlock(); blockState = 0; next ; }
blockState == 1 { oursLine[++oursCount] = $0; next ; }
blockState == 3 { next ; }
blockState == 2 { theirsLine[++theirsCount] = $0; next ; }
{ if ($0 == "---" && blockState == 0) { if (NR == 1 || (!fmSeen && outCount == 0)) { fmOpen = 1; fmSeen = 1 ; } else if (fmOpen == 1) { fmOpen = 0 ; } ; }
  putLine($0) ; }
END { if (blockState != 0) exit 1; finishOutput() ; }
