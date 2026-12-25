#!/usr/bin/env awk

# Verifies the "myx.common" MCP server registration in one config file, as
# written by AgentsMcpServerJsonUpsert.awk. Reads the whole file itself, under
# the default RS and LC_ALL=C. Prints "OK" and exits 0, or prints a one-word
# reason and exits 1.
#
# Params, via ENVIRON rather than -v: awk's -v assignment performs its own
# backslash-escape decoding, which corrupts values containing '\' or '"'.
#   MYX_MCPVERIFY_TOPKEY  - "servers" or "mcpServers".
#   MYX_MCPVERIFY_COMMAND - the server script the entry must launch.
#
# Asserts: the entry exists, launches exactly MYX_MCPVERIFY_COMMAND with args
# ["--run"], and that no OTHER key in the same object launches a command from
# inside this product's tree -- a duplicate the host would launch twice.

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
	while (scanPos <= docLen) {
		curChar = substr(docText, scanPos, 1)
		if (curChar == "," || curChar == "}" || curChar == "]" || curChar == " " || curChar == "\t" || curChar == "\n" || curChar == "\r") break
		scanPos++
	}
	return 1
}

function skipObject(   curChar) {
	scanPos++ # {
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
	scanPos++ # [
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

# Finds targetKey among the direct pairs of the object whose "{" is at
# objStart. Sets keyFound, valueStart, valueEnd.
function findKeyInObjectAt(objStart, targetKey,   keyStart, objKey, valStart) {
	scanPos = objStart
	keyFound = 0
	scanPos++ # {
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

# Reads the "command" of the entry object at objStart, as its raw JSON token.
# Saves/restores scanPos so the caller's own walk is unaffected.
function commandTokenAt(objStart,   savedPos, rawToken) {
	savedPos = scanPos
	rawToken = ""
	if (substr(docText, objStart, 1) == "{" && findKeyInObjectAt(objStart, "command") && keyFound)
		rawToken = substr(docText, valueStart, valueEnd - valueStart)
	scanPos = savedPos
	return rawToken
}

# True when the command lives inside this product's tree, i.e. "myx.common" is
# one of its path components. An exact component, never a substring: a
# directory merely named "not-myx.common-really" is a stranger's.
function isOurCommand(commandToken,   textValue) {
	if (commandToken == "" || substr(commandToken, 1, 1) != "\"") return 0
	textValue = substr(commandToken, 2, length(commandToken) - 2)
	gsub(/\\\//, "/", textValue)
	return textValue ~ /(^|\/)myx\.common(\/|$)/
}

# Counts direct pairs, other than "myx.common", launching a command from
# inside this product's tree. Sets dupeCount.
function countDupeEntriesAt(objStart,   keyStart, objKey, valStart) {
	scanPos = objStart
	dupeCount = 0
	scanPos++ # {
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
		if (objKey != "myx.common" && isOurCommand(commandTokenAt(valStart))) dupeCount++
		skipSpace()
		if (substr(docText, scanPos, 1) == ",") { scanPos++; continue ; }
		if (substr(docText, scanPos, 1) == "}") { scanPos++; return 1 ; }
		return 0
	}
}

# The only escapes a filesystem path can force. Mirrors what json.dump wrote.
function jsonEscape(textValue) {
	gsub(/\\/, "\\\\", textValue)
	gsub(/"/, "\\\"", textValue)
	return textValue
}

# Whitespace outside string literals; the values compared here hold none.
function squeezeSpace(textValue) {
	gsub(/[ \t\r\n]/, "", textValue)
	return textValue
}

BEGIN {
	topKey = ENVIRON["MYX_MCPVERIFY_TOPKEY"]
	wantCommand = ENVIRON["MYX_MCPVERIFY_COMMAND"]
	if (topKey == "" || wantCommand == "") { print "usage"; bailedFlag = 1; exit 1; }
}

# Rejoin the records under the default RS: a NUL RS is the empty string, which
# selects paragraph mode and would split the document on any blank line.
{ docRaw = (NR == 1) ? $0 : docRaw "\n" $0; }

END {
	if (bailedFlag) exit 1
	docText = docRaw
	docLen = length(docText)
	scanPos = 1

	skipSpace()
	if (substr(docText, scanPos, 1) != "{") { print "not-a-json-object"; exit 1 ; }
	if (!findKeyInObjectAt(scanPos, topKey)) { print "unparsable"; exit 1 ; }
	if (!keyFound) { print "no-" topKey "-key"; exit 1 ; }
	serversStart = valueStart
	if (substr(docText, serversStart, 1) != "{") { print topKey "-not-an-object"; exit 1 ; }

	if (!findKeyInObjectAt(serversStart, "myx.common")) { print "unparsable"; exit 1 ; }
	if (!keyFound) { print "no-myx.common-entry"; exit 1 ; }
	entryStart = valueStart
	if (substr(docText, entryStart, 1) != "{") { print "entry-not-an-object"; exit 1 ; }

	if (!findKeyInObjectAt(entryStart, "command")) { print "unparsable"; exit 1 ; }
	if (!keyFound) { print "entry-has-no-command"; exit 1 ; }
	if (substr(docText, valueStart, valueEnd - valueStart) != "\"" jsonEscape(wantCommand) "\"") { print "wrong-command"; exit 1 ; }

	if (!findKeyInObjectAt(entryStart, "args")) { print "unparsable"; exit 1 ; }
	if (!keyFound) { print "entry-has-no-args"; exit 1 ; }
	if (squeezeSpace(substr(docText, valueStart, valueEnd - valueStart)) != "[\"--run\"]") { print "wrong-args"; exit 1 ; }

	if (!countDupeEntriesAt(serversStart)) { print "unparsable"; exit 1 ; }
	if (dupeCount > 0) { print "duplicate-entry-for-this-server"; exit 1 ; }

	print "OK"
}
