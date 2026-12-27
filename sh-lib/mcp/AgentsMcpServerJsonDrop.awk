#!/usr/bin/env awk

# AgentsMcpServerJsonDrop.awk -- drops one MCP server entry from a JSON config, by entry key, and prints the document on stdout.
# Takes ENVIRON MYX_MCPDROP_TOPKEY (the servers object: mcpServers or servers) and MYX_MCPDROP_ENTRYKEY. Every other byte is
# kept: the pair goes with the comma after it, or the comma before it when it is the last. A document without the pair is
# printed as it came. Exit 1 with a reason on stderr where the document is no JSON object. The counterpart of
# AgentsMcpServerJsonUpsert.awk: same structural JSON-walker core, duplicated rather than shared, per this codebase's own
# established convention for these walkers.

function skipSpace(   curChar) {
	while (scanPos <= docLen) {
		curChar = substr(docText, scanPos, 1)
		if (curChar == " " || curChar == "\t" || curChar == "\n" || curChar == "\r") scanPos++
		else return
	}
}

function skipString(   curChar) {
	if (substr(docText, scanPos, 1) != "\"") return 0
	scanPos++
	while (scanPos <= docLen) {
		curChar = substr(docText, scanPos, 1)
		if (curChar == "\\") { scanPos += 2; continue ; }
		scanPos++
		if (curChar == "\"") return 1
	}
	return 0
}

function skipValue(   curChar) {
	skipSpace()
	curChar = substr(docText, scanPos, 1)
	if (curChar == "\"") return skipString()
	if (curChar == "{") return skipObject()
	if (curChar == "[") return skipArray()
	if (scanPos > docLen) return 0
	while (scanPos <= docLen) {
		curChar = substr(docText, scanPos, 1)
		if (curChar == "," || curChar == "}" || curChar == "]" || curChar == " " || curChar == "\t" || curChar == "\n" || curChar == "\r") break
		scanPos++
	}
	return 1
}

function skipObject(   curChar) {
	scanPos++
	skipSpace()
	if (substr(docText, scanPos, 1) == "}") { scanPos++; return 1 ; }
	while (1) {
		skipSpace()
		if (!skipString()) return 0
		skipSpace()
		if (substr(docText, scanPos, 1) != ":") return 0
		scanPos++
		if (!skipValue()) return 0
		skipSpace()
		curChar = substr(docText, scanPos, 1)
		if (curChar == ",") { scanPos++; continue ; }
		if (curChar == "}") { scanPos++; return 1 ; }
		return 0
	}
}

function skipArray(   curChar) {
	scanPos++
	skipSpace()
	if (substr(docText, scanPos, 1) == "]") { scanPos++; return 1 ; }
	while (1) {
		if (!skipValue()) return 0
		skipSpace()
		curChar = substr(docText, scanPos, 1)
		if (curChar == ",") { scanPos++; continue ; }
		if (curChar == "]") { scanPos++; return 1 ; }
		return 0
	}
}

# Sets keyFound and the span to cut: cutStart, cutEnd (the first byte kept after it).
function findPairInObjectAt(objStart, targetKey,   keyStart, objKey, commaBefore, valueEnd) {
	scanPos = objStart
	keyFound = 0
	commaBefore = 0
	scanPos++
	skipSpace()
	if (substr(docText, scanPos, 1) == "}") { scanPos++; return 1 ; }
	while (1) {
		skipSpace()
		keyStart = scanPos
		if (!skipString()) return 0
		objKey = substr(docText, keyStart + 1, scanPos - keyStart - 2)
		skipSpace()
		if (substr(docText, scanPos, 1) != ":") return 0
		scanPos++
		if (!skipValue()) return 0
		valueEnd = scanPos
		skipSpace()
		if (objKey == targetKey && !keyFound) {
			keyFound = 1
			if (substr(docText, scanPos, 1) == ",") { scanPos++; skipSpace(); cutStart = keyStart; cutEnd = scanPos; continue ; }
			cutStart = commaBefore ? commaBefore : keyStart; cutEnd = valueEnd
		}
		if (substr(docText, scanPos, 1) == ",") { commaBefore = scanPos; scanPos++; continue ; }
		if (substr(docText, scanPos, 1) == "}") { scanPos++; return 1 ; }
		return 0
	}
}

function failRun(failReason) {
	print failReason > "/dev/stderr"
	runFailed = 1
	exit 1
}

BEGIN {
	topKey = ENVIRON["MYX_MCPDROP_TOPKEY"]
	entryKey = ENVIRON["MYX_MCPDROP_ENTRYKEY"]
	if (topKey == "" || entryKey == "") failRun("usage")
}

# Rejoin the records under the default RS: a NUL RS is the empty string, which
# selects paragraph mode and would split the document on any blank line.
{ docRaw = (NR == 1) ? $0 : docRaw "\n" $0; }

END {
	if (runFailed) exit 1
	docText = docRaw
	docLen = length(docText)
	scanPos = 1
	skipSpace()
	if (substr(docText, scanPos, 1) != "{") failRun("not-a-json-object")
	# The servers object: the value of the root's own top key, found by one walk of the root's pairs.
	topStart = 0
	scanPos++
	skipSpace()
	while (substr(docText, scanPos, 1) != "}") {
		skipSpace()
		keyStart = scanPos
		if (!skipString()) failRun("unparsable")
		rootKey = substr(docText, keyStart + 1, scanPos - keyStart - 2)
		skipSpace()
		if (substr(docText, scanPos, 1) != ":") failRun("unparsable")
		scanPos++
		skipSpace()
		if (rootKey == topKey) { topStart = scanPos; break ; }
		if (!skipValue()) failRun("unparsable")
		skipSpace()
		if (substr(docText, scanPos, 1) == ",") { scanPos++; continue ; }
		break
	}
	keyFound = 0
	if (topStart && substr(docText, topStart, 1) == "{") {
		if (!findPairInObjectAt(topStart, entryKey)) failRun("unparsable")
	}
	if (keyFound) docText = substr(docText, 1, cutStart - 1) substr(docText, cutEnd)
	sub(/\n+$/, "", docText)
	printf "%s\n", docText
}
