#!/usr/bin/env awk

# Sets one boolean member to literal `true` on one entry of ~/.claude.json's
# root `projects` object -- claude's own machine-global state file, holding
# every project it knows about. Reads the whole file itself, rejoining records
# under the default RS (caller sets only LC_ALL=C), prints the new document on
# stdout, and never opens the target: the caller installs the output.
#
# The counterpart of AgentsClaudeSettingsVerify.awk's own
# MYX_CLAUDEVERIFY_PROJECT_PATH/MYX_CLAUDEVERIFY_PROJECT_TRUE pair, which
# reports whether that same member reads `true`.
#
# Splices rather than re-serialising, so every key it was not asked to write
# survives byte for byte and the file keeps the layout it already had. Creates
# `projects`, and the entry inside it, only when they are absent; an entry that
# exists keeps every member it already carries. Fails closed: any error exits 1
# with a one-word reason on stderr and zero bytes on stdout, and an empty or
# unparsable document is such an error rather than a file to replace.
#
# Same structural JSON-walker core as AgentsClaudeSettingsVerify.awk /
# AgentsMcpServerJsonUpsert.awk, duplicated rather than shared, per this
# codebase's own established convention for these walkers.
#
# Params via ENVIRON, never `-v`: `-v` backslash-decodes its value, which
# corrupts a path, and a project key IS a path.
#   MYX_CLAUDETRUST_PROJECT_PATH -- one key of the root `projects` object,
#                                   i.e. a workspace root
#   MYX_CLAUDETRUST_PROJECT_TRUE -- the member name on that entry to set to
#                                   literal `true`

function skipSpace(   charText) {
	while (scanAt <= jsonLength) {
		charText = substr(jsonText, scanAt, 1)
		if (charText == " " || charText == "\t" || charText == "\n" || charText == "\r") scanAt++
		else return
	}
}

function skipString(   charText) {
	if (substr(jsonText, scanAt, 1) != "\"") return 0
	scanAt++
	while (scanAt <= jsonLength) {
		charText = substr(jsonText, scanAt, 1)
		if (charText == "\\") { scanAt += 2; continue ; }
		scanAt++
		if (charText == "\"") return 1
	}
	return 0
}

function skipValue(   charText) {
	skipSpace()
	charText = substr(jsonText, scanAt, 1)
	if (charText == "\"") return skipString()
	if (charText == "{") return skipObject()
	if (charText == "[") return skipArray()
	if (scanAt > jsonLength) return 0
	while (scanAt <= jsonLength) {
		charText = substr(jsonText, scanAt, 1)
		if (charText == "," || charText == "}" || charText == "]" || charText == " " || charText == "\t" || charText == "\n" || charText == "\r") break
		scanAt++
	}
	return 1
}

function skipObject(   charText) {
	scanAt++
	skipSpace()
	if (substr(jsonText, scanAt, 1) == "}") { scanAt++; return 1 ; }
	while (1) {
		skipSpace()
		if (!skipString()) return 0
		skipSpace()
		if (substr(jsonText, scanAt, 1) != ":") return 0
		scanAt++
		if (!skipValue()) return 0
		skipSpace()
		charText = substr(jsonText, scanAt, 1)
		if (charText == ",") { scanAt++; continue ; }
		if (charText == "}") { scanAt++; return 1 ; }
		return 0
	}
}

function skipArray(   charText) {
	scanAt++
	skipSpace()
	if (substr(jsonText, scanAt, 1) == "]") { scanAt++; return 1 ; }
	while (1) {
		if (!skipValue()) return 0
		skipSpace()
		charText = substr(jsonText, scanAt, 1)
		if (charText == ",") { scanAt++; continue ; }
		if (charText == "]") { scanAt++; return 1 ; }
		return 0
	}
}

# Sets keyFound, VALUE_START, VALUE_END.
function findKeyInObjectAt(objStart, targetKey,   keyStart, keyText, valStart) {
	scanAt = objStart
	keyFound = 0
	scanAt++
	skipSpace()
	if (substr(jsonText, scanAt, 1) == "}") { scanAt++; return 1 ; }
	while (1) {
		skipSpace()
		keyStart = scanAt
		if (!skipString()) return 0
		keyText = substr(jsonText, keyStart + 1, scanAt - keyStart - 2)
		skipSpace()
		if (substr(jsonText, scanAt, 1) != ":") return 0
		scanAt++
		skipSpace()
		valStart = scanAt
		if (!skipValue()) return 0
		if (keyText == targetKey) { keyFound = 1; VALUE_START = valStart; VALUE_END = scanAt ; }
		skipSpace()
		if (substr(jsonText, scanAt, 1) == ",") { scanAt++; continue ; }
		if (substr(jsonText, scanAt, 1) == "}") { scanAt++; return 1 ; }
		return 0
	}
}

# Sets OBJ_FIRST, OBJ_EMPTY. Restores scanAt.
function objectShapeAt(objStart,   savedAt) {
	savedAt = scanAt
	scanAt = objStart + 1
	skipSpace()
	OBJ_FIRST = scanAt
	OBJ_EMPTY = (substr(jsonText, scanAt, 1) == "}") ? 1 : 0
	scanAt = savedAt
}

function jsonEscape(rawText) {
	gsub(/\\/, "\\\\", rawText)
	gsub(/"/, "\\\"", rawText)
	return rawText
}

# Parses candidateText on its own, restoring the document scan.
function validJson(candidateText, wantChar,   savedText, savedLength, savedAt, parseOk) {
	savedText = jsonText; savedLength = jsonLength; savedAt = scanAt
	jsonText = candidateText; jsonLength = length(jsonText); scanAt = 1
	skipSpace()
	parseOk = (substr(jsonText, scanAt, 1) == wantChar) && skipValue()
	if (parseOk) { skipSpace(); parseOk = (scanAt > jsonLength) ; }
	jsonText = savedText; jsonLength = savedLength; scanAt = savedAt
	return parseOk
}

function failRun(reasonText) {
	print reasonText > "/dev/stderr"
	runFailed = 1
	exit 1
}

function emitDocument(resultText) {
	if (!validJson(resultText, "{")) failRun("generated-config-would-not-parse")
	printf "%s", resultText
	exit 0
}

# Replaces memberKey's value inside the object at objStart with memberValueJson,
# creating the member as the object's first entry when it is absent.
function upsertMember(objStart, memberKey, memberValueJson,   headText, tailText, sepText) {
	if (!findKeyInObjectAt(objStart, memberKey)) failRun("unparsable")
	if (!keyFound) {
		objectShapeAt(objStart)
		sepText = OBJ_EMPTY ? "" : ", "
		headText = substr(jsonText, 1, OBJ_FIRST - 1)
		tailText = substr(jsonText, OBJ_FIRST)
		return headText "\"" jsonEscape(memberKey) "\": " memberValueJson sepText tailText
	}
	headText = substr(jsonText, 1, VALUE_START - 1)
	tailText = substr(jsonText, VALUE_END)
	return headText memberValueJson tailText
}

BEGIN {
	projectPath = ENVIRON["MYX_CLAUDETRUST_PROJECT_PATH"]
	trueMember = ENVIRON["MYX_CLAUDETRUST_PROJECT_TRUE"]
	if (projectPath == "" || trueMember == "") failRun("usage")
}

# Rejoin the records under the default RS: a NUL RS is the empty string, which
# selects paragraph mode and would split the document on any blank line.
{ docText = (NR == 1) ? $0 : docText "\n" $0; }

END {
	if (runFailed) exit 1
	## An absent or empty state file is claude's to create, never this
	## writer's: a replacement written here would stand where claude expects
	## its own record.
	if (docText ~ /^[ \t\r\n]*$/) failRun("empty-document")
	jsonText = docText; jsonLength = length(jsonText); scanAt = 1
	skipSpace()
	if (substr(jsonText, scanAt, 1) != "{") failRun("not-a-json-object")
	rootStart = scanAt

	if (!findKeyInObjectAt(rootStart, "projects")) failRun("unparsable")
	if (!keyFound) emitDocument(upsertMember(rootStart, "projects", "{\"" jsonEscape(projectPath) "\": {\"" jsonEscape(trueMember) "\": true}}"))

	projectsStart = VALUE_START
	if (substr(jsonText, projectsStart, 1) != "{") failRun("projects-not-an-object")

	if (!findKeyInObjectAt(projectsStart, projectPath)) failRun("unparsable")
	if (!keyFound) emitDocument(upsertMember(projectsStart, projectPath, "{\"" jsonEscape(trueMember) "\": true}"))

	projectStart = VALUE_START
	if (substr(jsonText, projectStart, 1) != "{") failRun("project-entry-not-an-object")

	emitDocument(upsertMember(projectStart, trueMember, "true"))
}
