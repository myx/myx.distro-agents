#!/usr/bin/env awk

# Upserts one MCP server entry into a JSON config, by entry key. Prints the new
# document on stdout; never opens the target. Params via ENVIRON:
# MYX_MCPUPSERT_{TOPKEY,ENTRYKEY,COMMAND,ARGS,ENV}. See MAGIC.md.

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

# Sets keyFound, valueStart, valueEnd.
function findKeyInObjectAt(objStart, targetKey,   keyStart, objKey, valStart) {
	scanPos = objStart
	keyFound = 0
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
		skipSpace()
		valStart = scanPos
		if (!skipValue()) return 0
		if (objKey == targetKey) { keyFound = 1; valueStart = valStart; valueEnd = scanPos ; }
		skipSpace()
		if (substr(docText, scanPos, 1) == ",") { scanPos++; continue ; }
		if (substr(docText, scanPos, 1) == "}") { scanPos++; return 1 ; }
		return 0
	}
}

# Sets objFirst, objEmpty. Restores scanPos.
function objectShapeAt(objStart,   savedPos) {
	savedPos = scanPos
	scanPos = objStart + 1
	skipSpace()
	objFirst = scanPos
	objEmpty = (substr(docText, scanPos, 1) == "}") ? 1 : 0
	scanPos = savedPos
}

function jsonEscape(escapeText) {
	gsub(/\\/, "\\\\", escapeText)
	gsub(/"/, "\\\"", escapeText)
	return escapeText
}

# Parses jsonText on its own, restoring the document scan.
function validJson(jsonText, wantChar,   savedText, savedLen, savedPos, parseOk) {
	savedText = docText; savedLen = docLen; savedPos = scanPos
	docText = jsonText; docLen = length(docText); scanPos = 1
	skipSpace()
	parseOk = (substr(docText, scanPos, 1) == wantChar) && skipValue()
	if (parseOk) { skipSpace(); parseOk = (scanPos > docLen) ; }
	docText = savedText; docLen = savedLen; scanPos = savedPos
	return parseOk
}

function entryJson(   entryObjText) {
	entryObjText = "{\"type\": \"stdio\", \"command\": \"" jsonEscape(commandText) "\""
	if (argsJson != "") entryObjText = entryObjText ", \"args\": " argsJson
	if (envJson != "") entryObjText = entryObjText ", \"env\": " envJson
	return entryObjText "}"
}

function failRun(failReason) {
	print failReason > "/dev/stderr"
	runFailed = 1
	exit 1
}

# A text file ends with exactly one newline, whatever the input ended with: the
# records are rejoined without the last one's, so an upsert of its own output would
# otherwise differ from it by that newline and never read as unchanged.
function emitDoc(docResult) {
	if (!validJson(docResult, "{")) failRun("generated-config-would-not-parse")
	sub(/\n+$/, "", docResult)
	printf "%s\n", docResult
	runDone = 1
}

function upsertEntry(   entryBody, rootStart, topStart, headText, tailText, sepText) {
	entryBody = entryJson()

	if (docText ~ /^[ \t\r\n]*$/) {
		emitDoc("{\n  \"" jsonEscape(topKey) "\": {\n    \"" jsonEscape(entryKey) "\": " entryBody "\n  }\n}\n")
		return
	}

	docLen = length(docText)
	scanPos = 1
	skipSpace()
	if (substr(docText, scanPos, 1) != "{") failRun("not-a-json-object")
	rootStart = scanPos

	if (!findKeyInObjectAt(rootStart, topKey)) failRun("unparsable")
	if (!keyFound) {
		objectShapeAt(rootStart)
		sepText = objEmpty ? "" : ", "
		headText = substr(docText, 1, objFirst - 1)
		tailText = substr(docText, objFirst)
		emitDoc(headText "\"" jsonEscape(topKey) "\": {\"" jsonEscape(entryKey) "\": " entryBody "}" sepText tailText)
		return
	}

	topStart = valueStart
	if (substr(docText, topStart, 1) != "{") failRun(topKey "-not-an-object")

	if (!findKeyInObjectAt(topStart, entryKey)) failRun("unparsable")
	if (!keyFound) {
		objectShapeAt(topStart)
		sepText = objEmpty ? "" : ", "
		headText = substr(docText, 1, objFirst - 1)
		tailText = substr(docText, objFirst)
		emitDoc(headText "\"" jsonEscape(entryKey) "\": " entryBody sepText tailText)
		return
	}

	headText = substr(docText, 1, valueStart - 1)
	tailText = substr(docText, valueEnd)
	emitDoc(headText entryBody tailText)
}

BEGIN {
	topKey = ENVIRON["MYX_MCPUPSERT_TOPKEY"]
	entryKey = ENVIRON["MYX_MCPUPSERT_ENTRYKEY"]
	commandText = ENVIRON["MYX_MCPUPSERT_COMMAND"]
	argsJson = ENVIRON["MYX_MCPUPSERT_ARGS"]
	envJson = ENVIRON["MYX_MCPUPSERT_ENV"]
	if (topKey == "" || entryKey == "" || commandText == "") failRun("usage")
	if (argsJson != "" && !validJson(argsJson, "[")) failRun("args-not-a-json-array")
	if (envJson != "" && !validJson(envJson, "{")) failRun("env-not-a-json-object")
}

# Rejoin the records under the default RS: a NUL RS is the empty string, which
# selects paragraph mode and would split the document on any blank line.
{ docRaw = (NR == 1) ? $0 : docRaw "\n" $0; }

END {
	if (runFailed) exit 1
	docText = docRaw
	upsertEntry()
}
