#!/usr/bin/env awk

# Upserts myx.distro-agents' workspace-level Claude Code restrictions into a
# target workspace's own `.claude/settings.json`: `permissions.deny` entries
# plus `hooks.PreToolUse` entries. Merge-only, awk (no jq dependency).
# DistroAgentsTools.fn.sh --install-workspace-restrictions
# (AgentsTools.Install.decl.include) is the only caller.
#
# Every entry already present that this script did not itself add is kept, in
# its original position. The removals are a hooks.PreToolUse entry running a
# retired hook script (MYX_WSRESTRICT_RETIRED_HOOKS), a permissions.deny entry
# equal to a retired one (MYX_WSRESTRICT_RETIRED_DENY), and the permissions.allow
# file grants earlier installs wrote (MYX_WSRESTRICT_RETIRED_ALLOW, and a Read on a
# workspace source/ or .agents root, by its shape): this script writes no
# permissions.allow entry at all, the PreToolUse hooks decide. Everything else only
# appends missing entries. Prints the new document on stdout; never opens the
# target itself.
#
# Same structural JSON-walker core as AgentsClaudeSettingsPermissionsUpsert.awk
# / AgentsMcpServerJsonUpsert.awk (skipString/skipValue/skipObject/skipArray/
# findKeyInObjectAt/objectShapeAt/jsonEscape/validJson/upsertKeyValue) --
# duplicated rather than shared, per this codebase's own established
# convention for these walkers (see AgentsClaudeSettingsPermissionsUpsert.awk's
# own header comment).
#
# Params via ENVIRON:
#   MYX_WSRESTRICT_DENY_ADD_JSON      -- fixed permissions.deny addition, JSON
#                                        string array (literal)
#   MYX_WSRESTRICT_HOOKS_FILE         -- path to a plain text file, one hook
#                                        descriptor per line: `<dedupe-key>\t<PreToolUse-array-element-json>`,
#                                        or `...\t<event>` to add the element under
#                                        that hooks event instead of PreToolUse.
#                                        <dedupe-key> is a plain substring (not
#                                        JSON) searched for within the current
#                                        hooks.PreToolUse array's raw text --
#                                        present means "already installed, skip";
#                                        absent means "append this element".
#   MYX_WSRESTRICT_RETIRED_ALLOW      -- the permissions.allow entries earlier
#                                        installs wrote, one per line, each the
#                                        exact entry text. An entry equal to one
#                                        is removed; nothing else is, so a rule
#                                        the user added stays. Beside these, a
#                                        `Read|Edit|Write(//<path>/source/**)` and
#                                        a `Read(//<path>/.agents/**)` go by their
#                                        shape, as a moved workspace's always
#                                        did. Optional -- unset removes only
#                                        those two shapes.
#   MYX_WSRESTRICT_RETIRED_HOOKS      -- retired hook script names, one per
#                                        line. A hooks.PreToolUse entry whose
#                                        raw text runs `.claude/hooks/<name>`
#                                        is removed, and the entries around it
#                                        keep their text. Optional -- unset
#                                        removes nothing.
#   MYX_WSRESTRICT_SETTINGS           -- top-level settings the restrictions set
#                                        fixes, one per line: `<key>\t<value>`,
#                                        the value a JSON scalar (true, false,
#                                        null, an integer or a plain string).
#                                        Each key is set to exactly that value,
#                                        added if absent; no other key is touched.
#                                        Optional -- unset sets nothing.
#   MYX_WSRESTRICT_RETIRED_DENY       -- retired permissions.deny entries, one
#                                        per line, each the exact entry text an
#                                        earlier install wrote. An entry equal
#                                        to one is removed; nothing else is.
#                                        Optional -- unset removes nothing.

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

# Sets ARR_FIRST, ARR_EMPTY. Restores scanAt.
function arrayShapeAt(arrStart,   savedAt) {
	savedAt = scanAt
	scanAt = arrStart + 1
	skipSpace()
	ARR_FIRST = scanAt
	ARR_EMPTY = (substr(jsonText, scanAt, 1) == "]") ? 1 : 0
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
# (0-based), returns the element count. Only ever called on permissions.deny,
# which this whole document's own writer (this script, going forward) never
# puts anything but plain strings into.
function stringArrayAt(arrStart,   stringCount, elemStart) {
	scanAt = arrStart + 1
	skipSpace()
	stringCount = 0
	delete elemList
	if (substr(jsonText, scanAt, 1) == "]") return stringCount
	while (1) {
		skipSpace()
		elemStart = scanAt
		if (substr(jsonText, scanAt, 1) != "\"") failRun("permissions-deny-element-not-a-string")
		skipString()
		elemList[stringCount++] = substr(jsonText, elemStart + 1, scanAt - elemStart - 2)
		skipSpace()
		if (substr(jsonText, scanAt, 1) == ",") { scanAt++; continue ; }
		if (substr(jsonText, scanAt, 1) == "]") { scanAt++; return stringCount ; }
		failRun("permissions-deny-malformed")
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

# In-place insertion sort (byte/ASCII order, consistent under the caller's
# LC_ALL=C) -- permissions.deny is written sorted, not merge-order, so the
# generated config stays reviewable/diffable across runs. Same convention as
# AgentsClaudeSettingsPermissionsUpsert.awk.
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
# member, if absent) -- returns the whole new document.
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

# Ensures targetKey exists inside the object at objStart, creating it with
# emptyValueJson ("{}" or "[]") as the first member if absent. Returns the
# whole new document unchanged (a no-op copy) if the key was already present.
function ensureKey(objStart, targetKey, emptyValueJson,   sepText, headText, tailText) {
	if (!findKeyInObjectAt(objStart, targetKey)) failRun("unparsable")
	if (keyFound) return jsonText
	objectShapeAt(objStart)
	sepText = OBJ_EMPTY ? "" : ", "
	headText = substr(jsonText, 1, OBJ_FIRST - 1)
	tailText = substr(jsonText, OBJ_FIRST)
	return headText "\"" jsonEscape(targetKey) "\": " emptyValueJson sepText tailText
}

# Appends elementJson as the new last element of the array at arrStart.
# Returns the whole new document.
function appendArrayElement(arrStart, elementJson,   savedAt, closeAt, headText, tailText, sepText) {
	savedAt = scanAt
	scanAt = arrStart
	if (!skipArray()) failRun("array-malformed")
	closeAt = scanAt - 1
	arrayShapeAt(arrStart)
	sepText = ARR_EMPTY ? "" : ", "
	headText = substr(jsonText, 1, closeAt - 1)
	tailText = substr(jsonText, closeAt)
	scanAt = savedAt
	return headText sepText elementJson tailText
}

# Raw text of the array literal at arrStart, `[` through matching `]`
# inclusive -- used only for a plain substring dedupe check, never reparsed.
function arraySliceAt(arrStart,   savedAt, closeAt, sliceText) {
	savedAt = scanAt
	scanAt = arrStart
	if (!skipArray()) failRun("array-malformed")
	closeAt = scanAt - 1
	sliceText = substr(jsonText, arrStart, closeAt - arrStart + 1)
	scanAt = savedAt
	return sliceText
}

BEGIN {
	denyAddRaw = ENVIRON["MYX_WSRESTRICT_DENY_ADD_JSON"]
	hooksFile = ENVIRON["MYX_WSRESTRICT_HOOKS_FILE"]
	if (denyAddRaw == "" || hooksFile == "") failRun("usage")
	if (!validJson(denyAddRaw, "[")) failRun("deny-add-not-a-json-array")
	retiredCount = split(ENVIRON["MYX_WSRESTRICT_RETIRED_HOOKS"], retiredHook, "\n")
	retiredDenyCount = split(ENVIRON["MYX_WSRESTRICT_RETIRED_DENY"], retiredDeny, "\n")
	retiredAllowLines = split(ENVIRON["MYX_WSRESTRICT_RETIRED_ALLOW"], retiredAllowLine, "\n")
	for (loopAt = 1; loopAt <= retiredAllowLines; loopAt++) if (retiredAllowLine[loopAt] != "") retiredAllow[retiredAllowLine[loopAt]] = 1
	settingsCount = 0
	settingsLines = split(ENVIRON["MYX_WSRESTRICT_SETTINGS"], settingsLine, "\n")
	for (loopAt = 1; loopAt <= settingsLines; loopAt++) {
		if (settingsLine[loopAt] == "") continue
		tabAt = index(settingsLine[loopAt], "\t")
		if (tabAt < 2) failRun("settings-descriptor-malformed")
		settingKey[settingsCount] = substr(settingsLine[loopAt], 1, tabAt - 1)
		settingValue[settingsCount] = substr(settingsLine[loopAt], tabAt + 1)
		if (settingKey[settingsCount] !~ /^[A-Za-z][A-Za-z0-9_]*$/) failRun("settings-descriptor-malformed")
		if (settingValue[settingsCount] !~ /^(true|false|null|-?[0-9]+|"[^"\\]*")$/) failRun("settings-descriptor-malformed")
		settingsCount++
	}

	jsonText = denyAddRaw; jsonLength = length(jsonText); scanAt = 1; skipSpace()
	denyAddCount = stringArrayAt(scanAt)
	for (loopAt = 0; loopAt < denyAddCount; loopAt++) denyAdd[loopAt] = elemList[loopAt]

	hooksCount = 0
	while ((getline hooksLine < hooksFile) > 0) {
		if (hooksLine == "") continue
		tabAt = index(hooksLine, "\t")
		if (tabAt == 0) failRun("hooks-descriptor-malformed")
		hookKey[hooksCount] = substr(hooksLine, 1, tabAt - 1)
		hookJson[hooksCount] = substr(hooksLine, tabAt + 1)
		## An optional third field names the hooks event; without it the entry is PreToolUse.
		hookEvent[hooksCount] = "PreToolUse"
		tabAt = index(hookJson[hooksCount], "\t")
		if (tabAt > 0) {
			hookEvent[hooksCount] = substr(hookJson[hooksCount], tabAt + 1)
			hookJson[hooksCount] = substr(hookJson[hooksCount], 1, tabAt - 1)
			if (hookEvent[hooksCount] !~ /^[A-Za-z]+$/) failRun("hooks-descriptor-malformed")
		}
		hooksCount++
	}
	close(hooksFile)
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
	## No file grant is written here: the PreToolUse hooks decide every call. The
	## ones earlier installs wrote go -- the retired entries on an exact match, and
	## a Read on a workspace source/ or .agents root by its shape, as a moved
	## workspace's always did -- and every other entry stays where it is. An array
	## with nothing to drop, or none at all, is left exactly as it stands.
	if (!findKeyInObjectAt(rootStart, "permissions")) failRun("unparsable")
	if (keyFound && substr(jsonText, VALUE_START, 1) == "{") {
		permStart = VALUE_START
		if (!findKeyInObjectAt(permStart, "allow")) failRun("unparsable")
		if (keyFound) {
			if (substr(jsonText, VALUE_START, 1) != "[") failRun("allow-not-an-array")
			oldAllowCount = stringArrayAt(VALUE_START)
			for (loopAt = 0; loopAt < oldAllowCount; loopAt++) oldAllow[loopAt] = elemList[loopAt]
			newAllowCount = 0
			for (loopAt = 0; loopAt < oldAllowCount; loopAt++) {
				entryText = oldAllow[loopAt]
				if (entryText ~ /^(Read|Edit|Write)\(\/\/.*\/source\/\*\*\)$/) continue
				if (entryText ~ /^Read\(\/\/.*\/\.agents\/\*\*\)$/) continue
				if (entryText in retiredAllow) continue
				newAllow[newAllowCount++] = entryText
			}
			if (newAllowCount < oldAllowCount) jsonText = upsertKeyValue(permStart, "allow", arrayJson(newAllow, newAllowCount))
		}
	}

	## --- permissions.deny ---
	jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
	jsonText = ensureKey(rootStart, "permissions", "{}")
	jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
	if (!findKeyInObjectAt(rootStart, "permissions")) failRun("unparsable")
	permStart = VALUE_START
	if (substr(jsonText, permStart, 1) != "{") failRun("permissions-not-an-object")

	jsonText = ensureKey(permStart, "deny", "[]")
	jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
	if (!findKeyInObjectAt(rootStart, "permissions")) failRun("unparsable")
	permStart = VALUE_START
	if (!findKeyInObjectAt(permStart, "deny") || !keyFound) failRun("unparsable")
	if (substr(jsonText, VALUE_START, 1) != "[") failRun("deny-not-an-array")

	oldDenyCount = stringArrayAt(VALUE_START)
	for (loopAt = 0; loopAt < oldDenyCount; loopAt++) oldDeny[loopAt] = elemList[loopAt]
	## A retired entry goes on an exact match only, so a user's own rule stays.
	newDenyCount = 0
	for (loopAt = 0; loopAt < oldDenyCount; loopAt++) {
		denyRetired = 0
		for (retiredAt = 1; retiredAt <= retiredDenyCount; retiredAt++) if (retiredDeny[retiredAt] != "" && oldDeny[loopAt] == retiredDeny[retiredAt]) denyRetired = 1
		if (!denyRetired) newDeny[newDenyCount++] = oldDeny[loopAt]
	}
	for (loopAt = 0; loopAt < denyAddCount; loopAt++) {
		if (!inList(newDeny, newDenyCount, denyAdd[loopAt])) newDeny[newDenyCount++] = denyAdd[loopAt]
	}
	sortList(newDeny, newDenyCount)
	jsonText = upsertKeyValue(permStart, "deny", arrayJson(newDeny, newDenyCount))

	## --- fixed top-level settings ---
	for (loopAt = 0; loopAt < settingsCount; loopAt++) {
		jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
		jsonText = upsertKeyValue(rootStart, settingKey[loopAt], settingValue[loopAt])
	}

	## --- hooks.PreToolUse ---
	jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
	jsonText = ensureKey(rootStart, "hooks", "{}")
	jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
	if (!findKeyInObjectAt(rootStart, "hooks")) failRun("unparsable")
	hooksStart = VALUE_START
	if (substr(jsonText, hooksStart, 1) != "{") failRun("hooks-not-an-object")

	jsonText = ensureKey(hooksStart, "PreToolUse", "[]")
	jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
	if (!findKeyInObjectAt(rootStart, "hooks")) failRun("unparsable")
	hooksStart = VALUE_START
	if (!findKeyInObjectAt(hooksStart, "PreToolUse") || !keyFound) failRun("unparsable")
	if (substr(jsonText, VALUE_START, 1) != "[") failRun("pretooluse-not-an-array")

	## Entries running a retired hook script go before anything is appended.
	## A kept entry carries the gap before it, comma included, except the
	## first kept one, which takes the gap after `[`.
	preToolUseStart = VALUE_START
	scanAt = preToolUseStart + 1
	skipSpace()
	elemCount = 0
	while (substr(jsonText, scanAt, 1) != "]") {
		elemStart[elemCount] = scanAt
		if (!skipValue()) failRun("pretooluse-malformed")
		elemEnd[elemCount++] = scanAt
		skipSpace()
		if (substr(jsonText, scanAt, 1) == ",") { scanAt++; skipSpace() ; }
	}
	keptText = ""
	keptCount = 0
	for (loopAt = 0; loopAt < elemCount; loopAt++) {
		elemText = substr(jsonText, elemStart[loopAt], elemEnd[loopAt] - elemStart[loopAt])
		elemRetired = 0
		for (retiredAt = 1; retiredAt <= retiredCount; retiredAt++) {
			if (retiredHook[retiredAt] == "") continue
			## The name ends where the JSON string does, or where an argument starts.
			if (index(elemText, ".claude/hooks/" retiredHook[retiredAt] "\"") > 0 || index(elemText, ".claude/hooks/" retiredHook[retiredAt] "\\\"") > 0 || index(elemText, ".claude/hooks/" retiredHook[retiredAt] " ") > 0) elemRetired = 1
		}
		if (elemRetired) continue
		if (keptCount > 0) keptText = keptText substr(jsonText, elemEnd[loopAt - 1], elemStart[loopAt] - elemEnd[loopAt - 1])
		keptText = keptText elemText
		keptCount++
	}
	if (keptCount == 0 && elemCount > 0) jsonText = substr(jsonText, 1, preToolUseStart) substr(jsonText, scanAt)
	else if (keptCount < elemCount) jsonText = substr(jsonText, 1, elemStart[0] - 1) keptText substr(jsonText, elemEnd[elemCount - 1])

	for (loopAt = 0; loopAt < hooksCount; loopAt++) {
		## re-locate fresh every iteration: an earlier append shifts every
		## later offset in the document.
		jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
		if (!findKeyInObjectAt(rootStart, "hooks")) failRun("unparsable")
		hooksStart = VALUE_START
		jsonText = ensureKey(hooksStart, hookEvent[loopAt], "[]")
		jsonLength = length(jsonText); scanAt = 1; skipSpace(); rootStart = scanAt
		if (!findKeyInObjectAt(rootStart, "hooks")) failRun("unparsable")
		hooksStart = VALUE_START
		if (!findKeyInObjectAt(hooksStart, hookEvent[loopAt]) || !keyFound) failRun("unparsable")
		preToolUseStart = VALUE_START
		if (substr(jsonText, preToolUseStart, 1) != "[") failRun("pretooluse-not-an-array")

		sliceText = arraySliceAt(preToolUseStart)
		if (index(sliceText, hookKey[loopAt]) > 0) continue
		jsonText = appendArrayElement(preToolUseStart, hookJson[loopAt])
	}

	if (!validJson(jsonText, "{")) failRun("generated-config-would-not-parse")
	## the docText/record join above drops the source file's own trailing
	## newline (awk's per-line read strips each record's terminator, and a
	## file ending in "\n" produces no further empty record to rejoin) --
	## restored once here rather than left off the whole document.
	printf "%s\n", jsonText
}
