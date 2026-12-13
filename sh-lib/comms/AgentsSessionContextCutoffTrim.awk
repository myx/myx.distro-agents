#!/usr/bin/env awk
## Keeps the item blocks newer than the cut-off `cutTs`, oldest first, with `contextBlocks` dated blocks of context before the first.
## Needs AgentsSessionContextTsKey.awk loaded before it, with -f.
function flushBlock(   lineAt, blockText) {
	if (blockLineCount == 0) return
	blockText = ""
	for (lineAt = 1; lineAt <= blockLineCount; lineAt++) blockText = blockText blockLines[lineAt] "\n"
	blockBody[++blockCount] = blockText
	blockKey[blockCount] = curKey
	blockLineCount = 0 ; curKey = "" ;
}
BEGIN {
	cutKey = tsKey(cutTs)
	## An unparseable cut-off must never widen the scan to everything:
	## an empty key makes every real key compare greater.
	if (cutKey == "") {
		printf("⛔ ERROR: AgentsTools.InternOpSessionContextScan.exec.include: cut-off is not a parseable timestamp: %s -- treat as NOT SCANNED, never as empty\n", cutTs) > "/dev/stderr"
		badCut = 1
		exit 1
	}
}
## Must precede the buffering rule, so a heading closes the PREVIOUS
## block and then lands in the new one. Never `next` here.
/^## / { flushBlock() ; }
{ if ($0 != "") blockLines[++blockLineCount] = $0 ; }
## Offset derived from the colon, never a second hardcoded count
## that has to keep agreeing with the pattern.
/^ts:/ { if (curKey == "") curKey = tsKey(substr($0, index($0, ":") + 1)) ; }
END {
	if (badCut) exit 1
	flushBlock()
	## Oldest-first over a plain index array -- POSIX awk has no asort.
	## Collected back-to-front: Slack pages back newest-first.
	orderCount = 0
	for (lineAt = blockCount; lineAt >= 1; lineAt--) blockOrder[++orderCount] = lineAt
	for (outerAt = 2; outerAt <= orderCount; outerAt++) {
		movingAt = blockOrder[outerAt] ; innerAt = outerAt - 1
		while (innerAt >= 1 && blockKey[blockOrder[innerAt]] > blockKey[movingAt]) { blockOrder[innerAt + 1] = blockOrder[innerAt] ; innerAt-- ; }
		blockOrder[innerAt + 1] = movingAt
	}
	## Dated and undatable separated, so the context window counts real
	## messages rather than blocks with no position in the ordering.
	datedCount = 0 ; undatedCount = 0
	for (outerAt = 1; outerAt <= orderCount; outerAt++) {
		if (blockKey[blockOrder[outerAt]] == "") { undatedOrder[++undatedCount] = blockOrder[outerAt] ; }
		else { datedOrder[++datedCount] = blockOrder[outerAt] ; }
	}
	firstNewer = 0
	for (outerAt = 1; outerAt <= datedCount; outerAt++) {
		if (blockKey[datedOrder[outerAt]] > cutKey) { firstNewer = outerAt ; break ; }
	}
	## Nothing newer than the cut-off emits NOTHING, undatable blocks
	## included: a conversation with no new content is not new.
	if (firstNewer == 0) exit 0
	for (outerAt = 1; outerAt <= undatedCount; outerAt++) printf("%s\n", blockBody[undatedOrder[outerAt]])
	startAt = firstNewer - contextBlocks
	if (startAt < 1) startAt = 1
	for (outerAt = startAt; outerAt <= datedCount; outerAt++) printf("%s\n", blockBody[datedOrder[outerAt]])
}
