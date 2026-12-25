#!/usr/bin/env awk
## Takes `dirName`, a folder, and `fileCount`, how many documents.
## Writes there gen.<n>.json, a seeded nested document of which every third is mutated, and gen.<n>.paths, four paths to read from it.
function randomBelow(limitCount) { seedValue = (seedValue * 16807) % 2147483647 ; return seedValue % limitCount ; }
function genKey(   pickValue) {
	pickValue = randomBelow(8)
	if (pickValue == 0) return "a"
	if (pickValue == 1) return "b"
	if (pickValue == 2) return "c"
	if (pickValue == 3) return ""
	if (pickValue == 4) return "__count"
	if (pickValue == 5) return "a.b"
	if (pickValue == 6) return "k\\u0041"
	return "s"
}
function genStr(   itemCount, itemIndex, outText, pickValue) {
	itemCount = randomBelow(4) == 0 ? randomBelow(400) : randomBelow(12)
	outText = ""
	for (itemIndex = 0 ; itemIndex < itemCount ; itemIndex++) {
		pickValue = randomBelow(26)
		if (pickValue == 0) outText = outText "\\n"
		else if (pickValue == 1) outText = outText "\\\""
		else if (pickValue == 2) outText = outText "\\\\"
		else if (pickValue == 3) outText = outText "\\u00e9"
		else if (pickValue == 4) outText = outText "\\ud83d\\ude00"
		else if (pickValue == 5) outText = outText "\\ud800"
		else if (pickValue == 6) outText = outText "\\t\\r\\b\\f\\/"
		else if (pickValue == 7) outText = outText "\\q"
		else if (pickValue == 8) outText = outText "\\u20AC"
		else if (pickValue == 9) outText = outText " "
		else outText = outText substr("abcdefghijklmnop", pickValue - 9, 1)
	}
	return "\"" outText "\""
}
function padText() { pickValue = randomBelow(6) ; return pickValue == 0 ? " " : (pickValue == 1 ? "\n  " : "") ; }
function genVal(depthLevel,   pickValue, itemCount, itemIndex, outText) {
	pickValue = randomBelow(depthLevel > 3 ? 5 : 8)
	if (pickValue == 0) return genStr()
	if (pickValue == 1) return randomBelow(2) ? "true" : "false"
	if (pickValue == 2) return "null"
	if (pickValue == 3) return (randomBelow(2) ? "-" : "") randomBelow(100000) (randomBelow(3) == 0 ? ".5e" randomBelow(9) : "")
	if (pickValue == 4) return genStr()
	if (pickValue == 5 || pickValue == 6) {
		itemCount = randomBelow(5) ; outText = "{" padText()
		for (itemIndex = 0 ; itemIndex < itemCount ; itemIndex++) outText = outText (itemIndex ? "," padText() : "") "\"" genKey() "\"" padText() ":" padText() genVal(depthLevel + 1)
		return outText padText() "}"
	}
	itemCount = randomBelow(5) ; outText = "[" padText()
	for (itemIndex = 0 ; itemIndex < itemCount ; itemIndex++) outText = outText (itemIndex ? "," padText() : "") genVal(depthLevel + 1)
	return outText padText() "]"
}
function genPath(depthLevel,   pickValue, pathText) {
	pathText = genKey()
	while (randomBelow(2) && depthLevel < 5) { depthLevel++ ; pickValue = randomBelow(3) ; pathText = pathText "." (pickValue == 0 ? randomBelow(4) : (pickValue == 1 ? "__count" : genKey())) ; }
	return pathText
}
BEGIN {
	seedValue = 20261006
	for (docIndex = 1 ; docIndex <= fileCount ; docIndex++) {
		docText = "{" padText()
		itemCount = 1 + randomBelow(4)
		for (itemIndex = 0 ; itemIndex < itemCount ; itemIndex++) docText = docText (itemIndex ? "," : "") "\"" genKey() "\":" padText() genVal(1)
		docText = docText "}"
		if (docIndex % 3 == 0) {
			pickValue = randomBelow(3) ; cutAt = 1 + randomBelow(length(docText))
			if (pickValue == 0) docText = substr(docText, 1, cutAt)
			else if (pickValue == 1) docText = substr(docText, 1, cutAt - 1) substr(docText, cutAt + 1)
			else docText = substr(docText, 1, cutAt) substr("\"\\{}[],: tx0u", 1 + randomBelow(13), 1) substr(docText, cutAt + 1)
		}
		printf("%s\n", docText) > (dirName "/gen." docIndex ".json")
		close(dirName "/gen." docIndex ".json")
		for (itemIndex = 0 ; itemIndex < 4 ; itemIndex++) print genPath(1) > (dirName "/gen." docIndex ".paths")
		close(dirName "/gen." docIndex ".paths")
	}
}
