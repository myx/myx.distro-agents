#!/usr/bin/env awk

# Upserts myx.distro-agents' own mandatory Claude Code permission grants into
# ~/.claude/settings.json's `permissions.allow`/`permissions.deny`, merge-only
# -- awk fallback for a host without jq. DistroAgentsTools.fn.sh
# --install-claude-permissions (AgentsTools.Install.decl.include) picks
# AgentsClaudeSettingsPermissionsUpsert.jq when `jq` is on PATH and this file
# otherwise; neither is a hard dependency of the op itself.
#
# Every entry already present that this script did not itself add is kept, in
# its original position -- this only ever appends the fixed grants, and drops
# the file grants earlier runs wrote (a board grant, a member Edit or Write
# grant, an entry the previous projection names): no Read, Edit or Write
# entry is written any more, the PreToolUse hooks decide. Prints the new
# document on stdout; never opens the target itself.
#
# Same structural JSON-walker core as AgentsMcpServerJsonUpsert.awk
# (skipString/skipValue/skipObject/skipArray/findKeyInObjectAt/
# objectShapeAt/jsonEscape/validJson) -- duplicated rather than shared, since
# that file's own BEGIN/END are specific to its single-entry upsert and are
# not reusable as a library without a refactor out of this task's scope.
#
# Params via ENVIRON:
#   MYX_CLAUDEPERMS_STATIC_ALLOW_JSON -- fixed allow-grant JSON string array (literal)
#   MYX_CLAUDEPERMS_DENY_ADD_JSON     -- fixed deny-grant JSON string array (literal)
#   MYX_CLAUDEPERMS_MEMBERS_FILE      -- path to a plain text file, one acting
#                                        member's real skillset directory per line,
#                                        whose earlier Edit or Write grant is dropped
#   MYX_CLAUDEPERMS_GRANTS_PREV_FILE  -- optional, one entry per line that an
#                                        earlier run projected, dropped
#   MYX_CLAUDEPERMS_MCP_SERVERS_JSON  -- optional JSON string array of project
#                                        `.mcp.json` server names to persist as
#                                        approved in root `enabledMcpjsonServers`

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

# Parses a JSON array of plain strings starting at arrStart into global elemList
# (0-based), returns the element count. Only ever called on permissions.allow
# / permissions.deny, which this whole document's own writer (this script,
# going forward) never puts anything but plain strings into.
function stringArrayAt(arrStart,   elemCount, elemStart) {
	scanAt = arrStart + 1
	skipSpace()
	elemCount = 0
	delete elemList
	if (substr(jsonText, scanAt, 1) == "]") return elemCount
	while (1) {
		skipSpace()
		elemStart = scanAt
		if (substr(jsonText, scanAt, 1) != "\"") failRun("permissions-array-element-not-a-string")
		skipString()
		elemList[elemCount++] = substr(jsonText, elemStart + 1, scanAt - elemStart - 2)
		skipSpace()
		if (substr(jsonText, scanAt, 1) == ",") { scanAt++; continue ; }
		if (substr(jsonText, scanAt, 1) == "]") { scanAt++; return elemCount ; }
		failRun("permissions-array-malformed")
	}
}

function arrayJson(itemList, itemCount,   itemAt, outText) {
	outText = "["
	for (itemAt = 0; itemAt < itemCount; itemAt++) outText = outText (itemAt ? ", " : "") "\"" jsonEscape(itemList[itemAt]) "\""
	return outText "]"
}

function inList(itemList, itemCount, wantValue,   itemAt) {
	for (itemAt = 0; itemAt < itemCount; itemAt++) if (itemList[itemAt] == wantValue) return 1
	return 0
}

function basenameOf(pathText,   charAt, slashAt) {
	slashAt = 0
	for (charAt = length(pathText); charAt >= 1; charAt--) {
		if (substr(pathText, charAt, 1) == "/") { slashAt = charAt; break ; }
	}
	if (slashAt == 0) return pathText
	return substr(pathText, slashAt + 1)
}

# Reads membersFile once into memberPathList[0..memberPathCount-1] and populates
# memberNameSet[basename] = 1 for each -- basename is this whole codebase's
# own member-identity convention (every enumeration elsewhere, e.g.
# --install-skillset-symlinks, keys a member by `basename` of its skillset
# directory too), which is what lets a moved member be recognized as the
# "same" member at a new path rather than an unrelated new grant.
function loadMembers(   memberLine) {
	memberPathCount = 0
	while ((getline memberLine < membersFile) > 0) {
		if (memberLine == "") continue
		memberPathList[memberPathCount++] = memberLine
		memberNameSet[basenameOf(memberLine)] = 1
	}
	close(membersFile)
}

# If grantText is exactly `Edit(<path>/**)` or `Write(<path>/**)`, returns basename(path);
# otherwise "" (not one of this op's own grant shapes at all -- a caller-added
# grant for something else entirely, always left alone).
function grantBasename(grantText,   prefixLen, pathText) {
	if (substr(grantText, 1, 5) == "Edit(") prefixLen = 5
	else if (substr(grantText, 1, 6) == "Write(") prefixLen = 6
	else return ""
	if (substr(grantText, length(grantText) - 3, 4) != "/**)") return ""
	pathText = substr(grantText, prefixLen + 1, length(grantText) - prefixLen - 4)
	return basenameOf(pathText)
}

# In-place insertion sort (byte/ASCII order, consistent under the caller's
# LC_ALL=C) -- both permissions arrays are written sorted, not merge-order,
# so the generated config stays reviewable/diffable across runs.
function sortList(itemList, itemCount,   sortAt, backAt, heldItem) {
	for (sortAt = 1; sortAt < itemCount; sortAt++) {
		heldItem = itemList[sortAt]
		backAt = sortAt - 1
		while (backAt >= 0 && itemList[backAt] > heldItem) {
			itemList[backAt + 1] = itemList[backAt]
			backAt--
		}
		itemList[backAt + 1] = heldItem
	}
}

# Locates targetKey inside the object at objStart within the CURRENT `jsonText`,
# replacing its value with newValueJson (creating the key, as the first
# member, if absent) -- returns the whole new document. Mirrors
# AgentsMcpServerJsonUpsert.awk's own upsert()'s insert-vs-replace split,
# generalized to an arbitrary caller-supplied replacement value.
function upsertKeyValue(objStart, targetKey, newValueJson,   headText, tailText, sepText) {
	if (!findKeyInObjectAt(objStart, targetKey)) failRun("unparsable")
	if (!keyFound) {
		objectShapeAt(objStart)
		sepText = OBJ_EMPTY ? "" : ", "
		headText = substr(jsonText, 1, OBJ_FIRST - 1)
		tailText = substr(jsonText, OBJ_FIRST)
		return headText "\"" jsonEscape(targetKey) "\": " newValueJson sepText tailText
	}
	headText = substr(jsonText, 1, VALUE_START - 1)
	tailText = substr(jsonText, VALUE_END)
	return headText newValueJson tailText
}

# Every string this op always wants present in permissions.allow: the fixed
# static tool grants, and nothing else. No file grant -- no Read, Edit or
# Write entry for the board, a member or a declared grant -- is written: the
# PreToolUse hooks decide every call. The ones earlier runs wrote are dropped
# by the keep-filter below.
function buildDesiredAllow(   buildCount) {
	buildCount = 0
	for (loopAt = 0; loopAt < staticAllowCount; loopAt++) desiredList[buildCount++] = staticAllow[loopAt]
	return buildCount
}

BEGIN {
	membersFile = ENVIRON["MYX_CLAUDEPERMS_MEMBERS_FILE"]
	staticAllowRaw = ENVIRON["MYX_CLAUDEPERMS_STATIC_ALLOW_JSON"]
	denyAddRaw = ENVIRON["MYX_CLAUDEPERMS_DENY_ADD_JSON"]
	if (membersFile == "" || staticAllowRaw == "" || denyAddRaw == "") failRun("usage")
	if (!validJson(staticAllowRaw, "[")) failRun("static-allow-not-a-json-array")
	if (!validJson(denyAddRaw, "[")) failRun("deny-add-not-a-json-array")

	## stringArrayAt expects arrStart to point at the '[' itself, and reads/
	## writes the scan globals (jsonText/jsonLength/scanAt) -- switch the scan onto each literal
	## as its own statements first (awk has no comma-expression sequencing
	## to do this inline inside the call).
	jsonText = staticAllowRaw; jsonLength = length(jsonText); scanAt = 1; skipSpace()
	staticAllowCount = stringArrayAt(scanAt)
	for (loopAt = 0; loopAt < staticAllowCount; loopAt++) staticAllow[loopAt] = elemList[loopAt]

	jsonText = denyAddRaw; jsonLength = length(jsonText); scanAt = 1; skipSpace()
	denyAddCount = stringArrayAt(scanAt)
	for (loopAt = 0; loopAt < denyAddCount; loopAt++) denyAdd[loopAt] = elemList[loopAt]

	## Declared grants an earlier run projected from the permissions registry. An
	## entry in that set is one this tooling wrote, and is dropped; anything else
	## present belongs to somebody else and is kept untouched. Nothing is
	## recognised by shape here -- the record is the only authority.
	grantsPrevFile = ENVIRON["MYX_CLAUDEPERMS_GRANTS_PREV_FILE"]
	if (grantsPrevFile != "") {
		while ((getline grantLine < grantsPrevFile) > 0) if (grantLine != "") priorClaimed[grantLine] = 1
		close(grantsPrevFile)
	}
}

# Rejoin the records under the default RS: a NUL RS is the empty string, which
# selects paragraph mode and would split the document on any blank line.
{ docText = (NR == 1) ? $0 : docText "\n" $0; }

END {
	if (runFailed) exit 1
	jsonText = docText; jsonLength = length(jsonText); scanAt = 1
	skipSpace()
	if (substr(jsonText, scanAt, 1) != "{") failRun("not-a-json-object")
	rootStart = scanAt

	## --- permissions.allow ---
	if (!findKeyInObjectAt(rootStart, "permissions")) failRun("unparsable")
	if (!keyFound) {
		objectShapeAt(rootStart)
		sepText = OBJ_EMPTY ? "" : ", "
		headText = substr(jsonText, 1, OBJ_FIRST - 1)
		tailText = substr(jsonText, OBJ_FIRST)
		jsonText = headText "\"permissions\": {}" sepText tailText
	}
	jsonLength = length(jsonText); scanAt = 1; skipSpace()
	rootStart = scanAt
	if (!findKeyInObjectAt(rootStart, "permissions")) failRun("unparsable")
	permStart = VALUE_START
	if (substr(jsonText, permStart, 1) != "{") failRun("permissions-not-an-object")

	loadMembers()

	oldAllowCount = 0
	if (findKeyInObjectAt(permStart, "allow") && keyFound) {
		if (substr(jsonText, VALUE_START, 1) != "[") failRun("allow-not-an-array")
		oldAllowCount = stringArrayAt(VALUE_START)
	}
	for (loopAt = 0; loopAt < oldAllowCount; loopAt++) oldAllow[loopAt] = elemList[loopAt]

	keptAllowCount = 0
	for (loopAt = 0; loopAt < oldAllowCount; loopAt++) {
		entryText = oldAllow[loopAt]
		if ((entryText ~ /^Edit\(.*\/board\/\*\*\)$/) || (entryText ~ /^Write\(.*\/board\/\*\*\)$/)) continue
		## a prior Edit/Write grant for a member still acting today, at
		## whatever path it used to resolve to -- an earlier run wrote it,
		## keyed by member name (this codebase's own identity convention), and
		## none is written any more, so it goes.
		baseName = grantBasename(entryText)
		if (baseName != "" && (baseName in memberNameSet)) continue
		## Written by a previous run of this op, per its record of what it
		## projected from the permissions registry -- dropped, never re-added.
		## An entry no record ever claimed is never touched.
		if (entryText in priorClaimed) continue
		keptAllow[keptAllowCount++] = entryText
	}
	desiredCount = buildDesiredAllow()
	newAllowCount = keptAllowCount
	for (loopAt = 0; loopAt < keptAllowCount; loopAt++) newAllow[loopAt] = keptAllow[loopAt]
	for (loopAt = 0; loopAt < desiredCount; loopAt++) {
		if (!inList(newAllow, newAllowCount, desiredList[loopAt])) newAllow[newAllowCount++] = desiredList[loopAt]
	}

	sortList(newAllow, newAllowCount)

	## re-locate "permissions" fresh (splicing "allow" in shifts every later
	## offset) before touching "deny" in the same object
	jsonText = upsertKeyValue(permStart, "allow", arrayJson(newAllow, newAllowCount))
	jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
	if (!findKeyInObjectAt(rootStart, "permissions")) failRun("unparsable")
	permStart = VALUE_START

	## --- permissions.deny ---
	oldDenyCount = 0
	if (findKeyInObjectAt(permStart, "deny") && keyFound) {
		if (substr(jsonText, VALUE_START, 1) != "[") failRun("deny-not-an-array")
		oldDenyCount = stringArrayAt(VALUE_START)
	}
	for (loopAt = 0; loopAt < oldDenyCount; loopAt++) oldDeny[loopAt] = elemList[loopAt]
	newDenyCount = oldDenyCount
	for (loopAt = 0; loopAt < oldDenyCount; loopAt++) newDeny[loopAt] = oldDeny[loopAt]
	for (loopAt = 0; loopAt < denyAddCount; loopAt++) {
		if (!inList(newDeny, newDenyCount, denyAdd[loopAt])) newDeny[newDenyCount++] = denyAdd[loopAt]
	}
	sortList(newDeny, newDenyCount)
	jsonText = upsertKeyValue(permStart, "deny", arrayJson(newDeny, newDenyCount))

	## --- enabledMcpjsonServers ---
	## Claude Code gates a project `.mcp.json` server behind approval, and this
	## root key in this file is where an approval persists -- without it a
	## headless session starts with none of those servers' tools.
	mcpServersRaw = ENVIRON["MYX_CLAUDEPERMS_MCP_SERVERS_JSON"]
	if (mcpServersRaw != "") {
		if (!validJson(mcpServersRaw, "[")) failRun("mcp-servers-not-a-json-array")
		savedDoc = jsonText
		jsonText = mcpServersRaw; jsonLength = length(jsonText); scanAt = 1; skipSpace()
		mcpServersCount = stringArrayAt(scanAt)
		for (loopAt = 0; loopAt < mcpServersCount; loopAt++) mcpServers[loopAt] = elemList[loopAt]
		jsonText = savedDoc; jsonLength = length(jsonText); scanAt = 1; skipSpace()
		rootStart = scanAt
		oldMcpCount = 0
		if (findKeyInObjectAt(rootStart, "enabledMcpjsonServers") && keyFound) {
			if (substr(jsonText, VALUE_START, 1) != "[") failRun("enabled-mcp-servers-not-an-array")
			oldMcpCount = stringArrayAt(VALUE_START)
		}
		newMcpCount = oldMcpCount
		for (loopAt = 0; loopAt < oldMcpCount; loopAt++) newMcp[loopAt] = elemList[loopAt]
		for (loopAt = 0; loopAt < mcpServersCount; loopAt++) {
			if (!inList(newMcp, newMcpCount, mcpServers[loopAt])) newMcp[newMcpCount++] = mcpServers[loopAt]
		}
		sortList(newMcp, newMcpCount)
		jsonText = upsertKeyValue(rootStart, "enabledMcpjsonServers", arrayJson(newMcp, newMcpCount))
	}

	if (!validJson(jsonText, "{")) failRun("generated-config-would-not-parse")
	## the docText/record join above drops the source file's own trailing
	## newline (awk's per-line read strips each record's terminator, and a
	## file ending in "\n" produces no further empty record to rejoin) --
	## restored once here rather than left off the whole document.
	printf "%s\n", jsonText
}
