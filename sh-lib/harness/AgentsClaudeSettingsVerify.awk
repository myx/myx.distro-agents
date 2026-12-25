#!/usr/bin/env awk

# Verifies the Claude Code settings this package installs are present in one
# settings.json, as written by AgentsClaudeSettingsPermissionsUpsert.awk
# (~/.claude/settings.json) and AgentsClaudeWorkspaceRestrictionsUpsert.awk
# (<workspace>/.claude/settings.json). Reads the whole file itself, under the
# default RS and LC_ALL=C.
#
# Every requested setting gets its own `<where> <entry>: OK|MISSING` line, so a
# caller learns which particular setting is absent rather than that the file
# differs. Exits 1 when any is MISSING, or on a structural failure (one-word
# reason on stderr). An absent key is every one of its entries MISSING, never a
# file-level verdict: this asserts settings, never file existence.
#
# Same structural JSON-walker core as AgentsClaudeSettingsPermissionsUpsert.awk
# / AgentsMcpServerJsonUpsert.awk, duplicated rather than shared, per this
# codebase's own established convention for these walkers.
#
# Params via ENVIRON, each optional -- an empty one asserts nothing:
#   MYX_CLAUDEVERIFY_ALLOW_JSON       -- JSON string array, each element
#                                        required in `permissions.allow`
#   MYX_CLAUDEVERIFY_DENY_JSON        -- same, against `permissions.deny`
#   MYX_CLAUDEVERIFY_MCP_SERVERS_JSON -- same, against root
#                                        `enabledMcpjsonServers`
#   MYX_CLAUDEVERIFY_HOOK_EVENT       -- the hooks event MYX_CLAUDEVERIFY_HOOK_KEYS
#                                        are looked for under; PreToolUse when unset.
#   MYX_CLAUDEVERIFY_HOOK_KEYS        -- newline-separated plain substrings,
#                                        each required within the raw text of
#                                        `hooks.PreToolUse`. Same dedupe-key
#                                        mechanism the restrictions writer uses
#                                        to decide a hook is already installed.
#   MYX_CLAUDEVERIFY_PROJECT_PATH     -- one key of the root `projects` object,
#                                        i.e. a workspace root, asserted against
#                                        together with either param below
#   MYX_CLAUDEVERIFY_PROJECT_TRUE     -- newline-separated member names required
#                                        to be literally `true` on that project
#                                        entry. This reads ~/.claude.json rather
#                                        than a settings.json, which is why the
#                                        pair names its object explicitly instead
#                                        of assuming this package wrote it.
#   MYX_CLAUDEVERIFY_PROJECT_MCP_SERVERS -- newline-separated server names each
#                                        required as a key of that project
#                                        entry's `mcpServers` object, one
#                                        `projects mcpServers <name>: OK|MISSING`
#                                        line each.
#   MYX_CLAUDEVERIFY_LIST_HOOK_SCRIPTS -- non-empty lists every command hook,
#                                        under every `hooks` event, that runs
#                                        `"$CLAUDE_PROJECT_DIR"/.claude/hooks/<script>`:
#                                        one `<entry>\t.claude/hooks/<script>`
#                                        line each, `<entry>` reading
#                                        `hooks.<Event>[<index>] matcher "<m>"`.
#                                        The caller tests each script, since
#                                        awk cannot see an executable bit.
#
# Params arrive through ENVIRON, never `-v`: `-v` backslash-decodes its value,
# which corrupts a path, and a project key IS a path.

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

# Parses a JSON array of plain strings at arrStart into elemList (0-based),
# returns the element count.
function stringArrayAt(arrStart,   elemCount, elemStart) {
	scanAt = arrStart + 1
	skipSpace()
	elemCount = 0
	delete elemList
	if (substr(jsonText, scanAt, 1) == "]") return elemCount
	while (1) {
		skipSpace()
		elemStart = scanAt
		if (substr(jsonText, scanAt, 1) != "\"") failRun("array-element-not-a-string")
		skipString()
		elemList[elemCount++] = substr(jsonText, elemStart + 1, scanAt - elemStart - 2)
		skipSpace()
		if (substr(jsonText, scanAt, 1) == ",") { scanAt++; continue ; }
		if (substr(jsonText, scanAt, 1) == "]") { scanAt++; return elemCount ; }
		failRun("array-malformed")
	}
}

# Raw text of the array literal at arrStart, `[` through matching `]`
# inclusive -- used only for a plain substring test, never reparsed.
function arraySliceAt(arrStart,   closeAt) {
	scanAt = arrStart
	if (!skipArray()) failRun("array-malformed")
	closeAt = scanAt - 1
	return substr(jsonText, arrStart, closeAt - arrStart + 1)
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

# Switches the scan onto one wanted-entry literal, parses it, and copies the
# elements into wantList. Returns the element count.
function loadWanted(rawJson, wantList,   savedText, savedLength, savedAt, wantCount, wantAt) {
	if (rawJson == "") return 0
	if (!validJson(rawJson, "[")) failRun("wanted-not-a-json-array")
	savedText = jsonText; savedLength = jsonLength; savedAt = scanAt
	jsonText = rawJson; jsonLength = length(jsonText); scanAt = 1
	skipSpace()
	wantCount = stringArrayAt(scanAt)
	for (wantAt = 0; wantAt < wantCount; wantAt++) wantList[wantAt] = elemList[wantAt]
	jsonText = savedText; jsonLength = savedLength; scanAt = savedAt
	return wantCount
}

# Reports every wanted entry against the string array at arrStart, one line
# each. arrFound 0 means the key is absent, which is every entry MISSING.
# Returns how many were missing.
function checkGroup(whereLabel, wantList, wantCount, arrStart, arrFound,   haveCount, wantAt, haveAt, seenFlag, missingCount) {
	haveCount = 0
	if (arrFound) {
		if (substr(jsonText, arrStart, 1) != "[") failRun(whereLabel "-not-an-array")
		haveCount = stringArrayAt(arrStart)
	}
	missingCount = 0
	for (wantAt = 0; wantAt < wantCount; wantAt++) {
		seenFlag = 0
		for (haveAt = 0; haveAt < haveCount; haveAt++) if (elemList[haveAt] == wantList[wantAt]) seenFlag = 1
		printf "%s %s: %s\n", whereLabel, wantList[wantAt], (seenFlag ? "OK" : "MISSING")
		if (!seenFlag) missingCount++
	}
	return missingCount
}

BEGIN {
	wantAllowCount = loadWanted(ENVIRON["MYX_CLAUDEVERIFY_ALLOW_JSON"], wantAllow)
	wantDenyCount = loadWanted(ENVIRON["MYX_CLAUDEVERIFY_DENY_JSON"], wantDeny)
	wantMcpCount = loadWanted(ENVIRON["MYX_CLAUDEVERIFY_MCP_SERVERS_JSON"], wantMcp)
	wantHookCount = split(ENVIRON["MYX_CLAUDEVERIFY_HOOK_KEYS"], wantHook, "\n")
	## The hooks event the keys are looked for under; PreToolUse unless named.
	wantHookEvent = ENVIRON["MYX_CLAUDEVERIFY_HOOK_EVENT"]
	if (wantHookEvent == "") wantHookEvent = "PreToolUse"
}

# Rejoin the records under the default RS: a NUL RS is the empty string, which
# selects paragraph mode and would split the document on any blank line.
{ docText = (NR == 1) ? $0 : docText "\n" $0; }

END {
	if (runFailed) exit 1
	## No document at all is no settings at all -- every requested entry is
	## reported MISSING, which is the answer, not a parse failure.
	jsonText = (docText == "") ? "{}" : docText
	jsonLength = length(jsonText); scanAt = 1
	skipSpace()
	if (substr(jsonText, scanAt, 1) != "{") failRun("not-a-json-object")
	rootStart = scanAt

	missingTotal = 0

	if (wantAllowCount > 0 || wantDenyCount > 0) {
		if (!findKeyInObjectAt(rootStart, "permissions")) failRun("unparsable")
		permFound = keyFound
		permStart = VALUE_START
		if (permFound && substr(jsonText, permStart, 1) != "{") failRun("permissions-not-an-object")

		allowFound = 0
		if (permFound) {
			if (!findKeyInObjectAt(permStart, "allow")) failRun("unparsable")
			allowFound = keyFound
			allowStart = VALUE_START
		}
		missingTotal += checkGroup("permissions.allow", wantAllow, wantAllowCount, allowStart, allowFound)

		denyFound = 0
		if (permFound) {
			if (!findKeyInObjectAt(permStart, "deny")) failRun("unparsable")
			denyFound = keyFound
			denyStart = VALUE_START
		}
		missingTotal += checkGroup("permissions.deny", wantDeny, wantDenyCount, denyStart, denyFound)
	}

	if (wantMcpCount > 0) {
		if (!findKeyInObjectAt(rootStart, "enabledMcpjsonServers")) failRun("unparsable")
		missingTotal += checkGroup("enabledMcpjsonServers", wantMcp, wantMcpCount, VALUE_START, keyFound)
	}

	## split() on an empty string yields 0 fields, so an unset hook-keys param
	## asserts nothing rather than testing one empty key.
	if (wantHookCount > 0) {
		hooksSlice = ""
		if (!findKeyInObjectAt(rootStart, "hooks")) failRun("unparsable")
		if (keyFound) {
			hooksStart = VALUE_START
			if (substr(jsonText, hooksStart, 1) != "{") failRun("hooks-not-an-object")
			if (!findKeyInObjectAt(hooksStart, wantHookEvent)) failRun("unparsable")
			if (keyFound) {
				if (substr(jsonText, VALUE_START, 1) != "[") failRun(wantHookEvent "-not-an-array")
				hooksSlice = arraySliceAt(VALUE_START)
			}
		}
		for (hookAt = 1; hookAt <= wantHookCount; hookAt++) {
			seenHook = (hooksSlice != "" && index(hooksSlice, wantHook[hookAt]) > 0)
			printf "%s %s: %s\n", "hooks." wantHookEvent, wantHook[hookAt], (seenHook ? "OK" : "MISSING")
			if (!seenHook) missingTotal++
		}
	}

	projectPath = ENVIRON["MYX_CLAUDEVERIFY_PROJECT_PATH"]
	wantTrueCount = split(ENVIRON["MYX_CLAUDEVERIFY_PROJECT_TRUE"], wantTrue, "\n")
	wantProjectMcpCount = split(ENVIRON["MYX_CLAUDEVERIFY_PROJECT_MCP_SERVERS"], wantProjectMcp, "\n")
	if (projectPath != "" && (wantTrueCount > 0 || wantProjectMcpCount > 0)) {
		projectFound = 0
		if (!findKeyInObjectAt(rootStart, "projects")) failRun("unparsable")
		if (keyFound) {
			projectsStart = VALUE_START
			if (substr(jsonText, projectsStart, 1) != "{") failRun("projects-not-an-object")
			if (!findKeyInObjectAt(projectsStart, projectPath)) failRun("unparsable")
			if (keyFound) {
				projectStart = VALUE_START
				if (substr(jsonText, projectStart, 1) != "{") failRun("project-entry-not-an-object")
				projectFound = 1
			}
		}
		for (trueAt = 1; trueAt <= wantTrueCount; trueAt++) {
			seenTrue = 0
			if (projectFound) {
				if (!findKeyInObjectAt(projectStart, wantTrue[trueAt])) failRun("unparsable")
				## Only the literal `true` counts: absent, false, and any other
				## value are one answer here, and it is not "asserted".
				if (keyFound) seenTrue = (substr(jsonText, VALUE_START, VALUE_END - VALUE_START) == "true")
			}
			printf "projects %s: %s\n", wantTrue[trueAt], (seenTrue ? "OK" : "MISSING")
			if (!seenTrue) missingTotal++
		}
		mcpServersFound = 0
		if (projectFound && wantProjectMcpCount > 0) {
			if (!findKeyInObjectAt(projectStart, "mcpServers")) failRun("unparsable")
			if (keyFound) {
				mcpServersStart = VALUE_START
				if (substr(jsonText, mcpServersStart, 1) != "{") failRun("project-mcpServers-not-an-object")
				mcpServersFound = 1
			}
		}
		for (mcpAt = 1; mcpAt <= wantProjectMcpCount; mcpAt++) {
			seenMcp = 0
			if (mcpServersFound) {
				if (!findKeyInObjectAt(mcpServersStart, wantProjectMcp[mcpAt])) failRun("unparsable")
				seenMcp = keyFound
			}
			printf "projects mcpServers %s: %s\n", wantProjectMcp[mcpAt], (seenMcp ? "OK" : "MISSING")
			if (!seenMcp) missingTotal++
		}
	}

	## The walk leans on findKeyInObjectAt(rootStart, ...) above having parsed
	## the whole root, so every array below ends in `]` and every object in `}`.
	if (ENVIRON["MYX_CLAUDEVERIFY_LIST_HOOK_SCRIPTS"] != "") {
		if (!findKeyInObjectAt(rootStart, "hooks")) failRun("unparsable")
		eventAt = keyFound ? VALUE_START : 0
		if (eventAt && substr(jsonText, eventAt, 1) != "{") failRun("hooks-not-an-object")
		scanAt = eventAt + 1
		skipSpace()
		while (eventAt && substr(jsonText, scanAt, 1) != "}") {
			eventNameAt = scanAt
			skipString()
			eventName = substr(jsonText, eventNameAt + 1, scanAt - eventNameAt - 2)
			skipSpace()
			scanAt++
			skipSpace()
			if (substr(jsonText, scanAt, 1) != "[") failRun("hooks-event-not-an-array")
			scanAt++
			skipSpace()
			entryIndex = 0
			while (substr(jsonText, scanAt, 1) != "]") {
				entryAt = scanAt
				if (substr(jsonText, entryAt, 1) != "{") failRun("hooks-entry-not-an-object")
				if (!findKeyInObjectAt(entryAt, "matcher")) failRun("unparsable")
				entryEnd = scanAt
				entryMatcher = (keyFound && substr(jsonText, VALUE_START, 1) == "\"") ? substr(jsonText, VALUE_START + 1, VALUE_END - VALUE_START - 2) : ""
				if (!findKeyInObjectAt(entryAt, "hooks")) failRun("unparsable")
				if (keyFound) {
					if (substr(jsonText, VALUE_START, 1) != "[") failRun("hooks-entry-hooks-not-an-array")
					scanAt = VALUE_START + 1
					skipSpace()
					while (substr(jsonText, scanAt, 1) != "]") {
						commandAt = scanAt
						if (substr(jsonText, commandAt, 1) != "{") failRun("hooks-hook-not-an-object")
						if (!findKeyInObjectAt(commandAt, "type")) failRun("unparsable")
						commandEnd = scanAt
						commandType = keyFound ? substr(jsonText, VALUE_START, VALUE_END - VALUE_START) : ""
						if (!findKeyInObjectAt(commandAt, "command")) failRun("unparsable")
						if (commandType == "\"command\"" && keyFound && substr(jsonText, VALUE_START, 1) == "\"") {
							hookCommand = substr(jsonText, VALUE_START + 1, VALUE_END - VALUE_START - 2)
							gsub(/\\"/, "\"", hookCommand)
							scriptAt = index(hookCommand, "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/")
							if (scriptAt > 0) {
								hookScript = substr(hookCommand, scriptAt + length("\"$CLAUDE_PROJECT_DIR\"/"))
								sub(/[ \t"].*$/, "", hookScript)
								printf "hooks.%s[%d] matcher \"%s\"\t%s\n", eventName, entryIndex, entryMatcher, hookScript
							}
						}
						scanAt = commandEnd
						skipSpace()
						if (substr(jsonText, scanAt, 1) == ",") { scanAt++; skipSpace() ; }
					}
				}
				scanAt = entryEnd
				entryIndex++
				skipSpace()
				if (substr(jsonText, scanAt, 1) == ",") { scanAt++; skipSpace() ; }
			}
			scanAt++
			skipSpace()
			if (substr(jsonText, scanAt, 1) == ",") { scanAt++; skipSpace() ; }
		}
	}

	if (missingTotal > 0) exit 1
}
